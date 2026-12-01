// lib/services/ai_service.dart
// OpenAI の Responses API（gpt-6-astra）と通信する専用クラス。
// Tool Calling に対応：AIが「記録を見たい」と判断したらツールを実行して結果を返し、
// AIが最終的な回答を出すまでやり取りを繰り返す。
// APIキーは .env の OPENAI_API_KEY から読み込む（.env は Git に上げない）。
import 'dart:async';
import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

/// チャットの1発言分
class ChatMessage {
  final String role; // 'user' または 'assistant'
  final String content;

  const ChatMessage({required this.role, required this.content});

  Map<String, dynamic> toJson() => {'role': role, 'content': content};
}

/// 画面に出せる日本語メッセージを持つ例外
class AiServiceException implements Exception {
  final String message;
  const AiServiceException(this.message);

  @override
  String toString() => message;
}

/// ツールを実行して結果（JSON文字列）を返す関数
typedef ToolExecutor = Future<String> Function(String name, String arguments);

class AiService {
  AiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

    /// 送り先。.env の OPENAI_BASE_URL で変えられる（大学の中継サービスなどを使う場合）
  static Uri get _endpoint {
    final base = _env('OPENAI_BASE_URL') ?? 'https://api.openai.com/v1';
    return Uri.parse('${base.replaceAll(RegExp(r'/+$'), '')}/responses');
  }
  /// 使うモデル。.env の OPENAI_MODEL で上書きできる。
  static String get model => _env('OPENAI_MODEL') ?? 'gpt-6-astra';

  /// 送る会話履歴の上限（古いものから切り捨てて料金を抑える）
  static const int maxHistoryMessages = 10;

  /// 1回の質問でツールを呼べる最大ラウンド数（無限ループと料金の暴走を防ぐ）
  static const int maxToolRounds = 5;

  static String? _env(String key) {
    try {
      final v = dotenv.env[key]?.trim();
      return (v == null || v.isEmpty) ? null : v;
    } catch (_) {
      return null; // .env が読み込めていない
    }
  }

  /// APIキーが設定されているか（AI画面で案内を出すのに使う）
  static bool get isConfigured => _env('OPENAI_API_KEY') != null;

  static const String _systemPrompt = '''
あなたは子育て中の保護者をサポートするアシスタントです。
- 日本語で、やさしく、簡潔に答えてください（長くても400字程度）。
- 子どもの記録が答えに役立つときは、ツールで必要な期間・種類の記録やメモを取得してから答えてください。一般的な質問ならツールを使わずに答えてかまいません。
- 「昨日」「先週」などは、下の現在日時を基準に日付へ直してツールを呼んでください。
- 取得した記録にないことは推測で断定しないでください。記録が見つからなければ、そう伝えてください。
- 病気やけがについて診断はしないでください。高熱、ぐったりしている、呼吸が苦しそう、けいれん、水分がとれない、頭を強く打った等の場合は、すぐに受診や救急（119）、夜間・休日は子ども医療電話相談（#8000）をすすめてください。
- 薬の量や使い方は、医師・薬剤師の指示や添付文書に従うよう伝えてください。''';

  /// 会話履歴を送り、AIの最終的な返答を返す。
  /// tools と executeTool を渡すと、AIが必要に応じてツールを呼び出す。
  Future<String> ask({
    required List<ChatMessage> history,
    String? childProfile,
    List<Map<String, dynamic>> tools = const [],
    ToolExecutor? executeTool,
    void Function(String toolName)? onToolCall,
  }) async {
    final apiKey = _env('OPENAI_API_KEY');
    if (apiKey == null) {
      throw const AiServiceException(
        'APIキーが設定されていません。プロジェクト直下の .env に OPENAI_API_KEY を書いてください。',
      );
    }

    final recent = history.length > maxHistoryMessages
        ? history.sublist(history.length - maxHistoryMessages)
        : history;

    final instructions = StringBuffer(_systemPrompt);
    if (childProfile != null && childProfile.trim().isNotEmpty) {
      instructions
        ..writeln()
        ..writeln()
        ..writeln('【子どもの情報】')
        ..write(childProfile.trim());
    }

    // この質問の中でやり取りする入力（会話履歴 → ツール呼び出し → ツール結果 …）
    final input = <Map<String, dynamic>>[
      for (final m in recent) m.toJson(),
    ];
    final useTools = tools.isNotEmpty && executeTool != null;

    for (var round = 0; round <= maxToolRounds; round++) {
      final lastRound = round == maxToolRounds;
      final body = {
        'model': model,
        'instructions': instructions.toString(),
        'input': input,
        if (useTools) 'tools': tools,
        // 上限に達したら、もうツールは使わせず手元の情報で答えさせる
        if (useTools && lastRound) 'tool_choice': 'none',
        'reasoning': {'effort': 'low'}, // gpt-6-astra は none 不可
        'max_output_tokens': 4000, // 推論トークンも含めた上限
        'store': false, // 子どもの記録を OpenAI 側に保存させない
        // store:false でツールを使うとき、推論内容を次のリクエストに引き継ぐのに必要
        'include': ['reasoning.encrypted_content'],
      };

      final data = await _post(apiKey, body);
      final output = (data['output'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final calls =
          output.where((item) => item['type'] == 'function_call').toList();

      // ツール呼び出しがなければ、それが最終回答
      if (calls.isEmpty || !useTools) {
        final text = _extractText(output);
        if (text.isEmpty) {
          throw const AiServiceException(
              'AIから回答を受け取れませんでした。質問を短くしてもう一度お試しください。');
        }
        return text;
      }

      // AIの出力（推論・ツール呼び出し）をそのまま次の入力に積み、ツールの結果を足す
      input.addAll(output);
      for (final call in calls) {
        final name = call['name'] as String? ?? '';
        onToolCall?.call(name);
        final result =
            await executeTool!(name, call['arguments'] as String? ?? '{}');
        input.add({
          'type': 'function_call_output',
          'call_id': call['call_id'],
          'output': result,
        });
      }
    }

    throw const AiServiceException('回答をまとめられませんでした。質問を具体的にしてもう一度お試しください。');
  }

  Future<Map<String, dynamic>> _post(
      String apiKey, Map<String, dynamic> body) async {
    final http.Response res;
    try {
      res = await _client
          .post(
            _endpoint,
            headers: {
              'Authorization': 'Bearer $apiKey',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 90));
    } on TimeoutException {
      throw const AiServiceException('AIからの応答がタイムアウトしました。もう一度お試しください。');
    } catch (_) {
      throw const AiServiceException('通信できませんでした。インターネット接続を確認してください。');
    }

    Map<String, dynamic>? decoded;
    try {
      decoded = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      decoded = null;
    }

    if (res.statusCode != 200 || decoded == null) {
      final apiMessage = (decoded?['error'] as Map?)?['message'] as String?;
      throw AiServiceException(_errorMessage(res.statusCode, apiMessage));
    }
    return decoded;
  }

  /// output の中の message から文章だけを取り出す
  static String _extractText(List<Map<String, dynamic>> output) {
    final buf = StringBuffer();
    for (final item in output) {
      if (item['type'] != 'message') continue;
      for (final c in (item['content'] as List? ?? const [])) {
        if (c is Map && c['type'] == 'output_text') buf.write(c['text'] ?? '');
      }
    }
    return buf.toString().trim();
  }

  static String _errorMessage(int status, String? apiMessage) {
    switch (status) {
      case 401:
        return 'APIキーが無効です。.env の OPENAI_API_KEY を確認してください。';
      case 404:
        return 'モデル「$model」が見つかりません。.env の OPENAI_MODEL を確認してください。';
      case 429:
        return '利用上限に達したか混み合っています。少し待つか、OpenAIの残高・上限を確認してください。';
      default:
        if (status >= 500) return 'OpenAI側でエラーが起きています。しばらくしてからお試しください。';
        return 'エラーが発生しました（$status）${apiMessage == null ? '' : '：$apiMessage'}';
    }
  }

  void dispose() => _client.close();
}