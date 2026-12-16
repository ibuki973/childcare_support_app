// lib/services/ai_tools.dart
// AIが自分で呼び出せる「ツール」（データベースの読み取り専用関数）の定義と実行。
// AIはここに書いた説明を読んで、必要なときに必要な期間・種類を指定して呼び出す。
import 'dart:convert';

import 'package:intl/intl.dart';

import '../helpers/database_helper.dart';
import '../models/memo_category.dart';
import '../records/simple_record_types.dart';

class AiTools {
  /// 1回で取得できる最大日数（長すぎる期間で料金がかさむのを防ぐ）
  static const int maxDays = 92;

  /// 1回で返す記録の最大件数
  static const int maxRecords = 300;

  /// メモの種類（DBの category → 表示名）
  static final Map<String, String> memoCategories = {
    for (final c in MemoCategory.values) c.name: c.label,
    'diary': '日記',
  };

  /// OpenAI（Responses API）に渡すツール定義
  static List<Map<String, dynamic>> get definitions {
    final recordTypes = [
      'milk(ミルク)',
      'diaper(おむつ)',
      for (final t in simpleRecordTypes) '${t.type}(${t.label})',
      // 病院・服薬・おやつ・予防接種・お風呂は、内容を note に入れて records に保存している
      for (final c in MemoCategory.values)
        // お風呂（bath）は簡易記録にも同じ type があるので二重に書かない
        if (c.isRecord && findSimpleRecordType(c.name) == null)
          '${c.name}(${c.label}・内容は note)',
    ].join(', ');
    final memoTypes =
        memoCategories.entries.map((e) => '${e.key}(${e.value})').join(', ');

    return [
      {
        'type': 'function',
        'name': 'get_records',
        'description': '選択中の子どもの育児記録を、期間を指定して時刻順に取得する。'
            '体調の経過、回数、前回からの間隔などを答えるときに使う。'
            '既知の種類: $recordTypes。一度に取得できるのは最大$maxDays日分。',
        'strict': true,
        'parameters': {
          'type': 'object',
          'properties': {
            'start_date': {
              'type': 'string',
              'description': '開始日 YYYY-MM-DD（この日を含む）',
            },
            'end_date': {
              'type': 'string',
              'description': '終了日 YYYY-MM-DD（この日を含む）',
            },
            'types': {
              'type': ['array', 'null'],
              'items': {'type': 'string'},
              'description': '絞り込む記録の種類（例: ["cough"]）。全種類なら null。',
            },
          },
          'required': ['start_date', 'end_date', 'types'],
          'additionalProperties': false,
        },
      },
      {
        'type': 'function',
        'name': 'get_memos',
        'description': '選択中の子どものメモ・日記を、期間を指定して日付順に取得する。'
            'その日の様子（日記）や、起きた・寝た時刻を知りたいときに使う。'
            '病院・服薬・おやつ・予防接種・お風呂は get_records にも記録がある（新しい記録はそちら）。'
            '種類: $memoTypes。一度に取得できるのは最大$maxDays日分。',
        'strict': true,
        'parameters': {
          'type': 'object',
          'properties': {
            'start_date': {
              'type': 'string',
              'description': '開始日 YYYY-MM-DD（この日を含む）',
            },
            'end_date': {
              'type': 'string',
              'description': '終了日 YYYY-MM-DD（この日を含む）',
            },
            'categories': {
              'type': ['array', 'null'],
              'items': {
                'type': 'string',
                'enum': memoCategories.keys.toList(),
              },
              'description': '絞り込むメモの種類。全種類なら null。',
            },
          },
          'required': ['start_date', 'end_date', 'categories'],
          'additionalProperties': false,
        },
      },
    ];
  }

  /// 画面に出す「いま何をしているか」の文言
  static String statusLabel(String toolName) => switch (toolName) {
        'get_records' => '育児記録を確認しています…',
        'get_memos' => 'メモ・日記を確認しています…',
        _ => 'データを確認しています…',
      };

  /// AIから呼ばれたツールを実行し、結果をJSON文字列で返す。
  /// エラーもJSONで返す（AIがエラー内容を読んで、条件を変えて呼び直せるように）。
  static Future<String> execute(
      String name, String argumentsJson, int childId) async {
    try {
      final args = jsonDecode(argumentsJson) as Map<String, dynamic>;
      final Map<String, dynamic> result = switch (name) {
        'get_records' => await _getRecords(args, childId),
        'get_memos' => await _getMemos(args, childId),
        _ => {'error': '不明なツールです: $name'},
      };
      return jsonEncode(result);
    } catch (e) {
      return jsonEncode({'error': '$e'});
    }
  }

  static Future<Map<String, dynamic>> _getRecords(
      Map<String, dynamic> args, int childId) async {
    final (start, end) = _parseRange(args);
    final types = (args['types'] as List?)?.cast<String>();

    final records = await DatabaseHelper.instance.getRecordsInRange(
      childId,
      start,
      end.add(const Duration(days: 1)), // 終了日の翌日0時まで（終了日を含む）
      types: types,
      limit: maxRecords + 1,
    );
    final truncated = records.length > maxRecords;
    final fmt = DateFormat('yyyy-MM-dd HH:mm');

    return {
      'start_date': DatabaseHelper.dateKey(start),
      'end_date': DatabaseHelper.dateKey(end),
      'count': truncated ? maxRecords : records.length,
      'truncated': truncated, // true なら期間を短くして呼び直すべき
      'records': [
        for (final r in records.take(maxRecords))
          {
            'at': fmt.format(r.recordedAt),
            if (r.endedAt != null) 'ended_at': fmt.format(r.endedAt!),
            'type': r.type,
            'summary': summarizeSimpleRecord(r),
            if (r.amount != null) 'amount': r.amount,
            if (r.note != null && r.note!.trim().isNotEmpty) 'note': r.note,
            if (r.extra.isNotEmpty) 'details': r.extra,
          },
      ],
    };
  }

  static Future<Map<String, dynamic>> _getMemos(
      Map<String, dynamic> args, int childId) async {
    final (start, end) = _parseRange(args);
    final categories = (args['categories'] as List?)?.cast<String>();

    final rows = await DatabaseHelper.instance.getMemosInRange(
      childId,
      start,
      end,
      categories: categories,
    );

    return {
      'start_date': DatabaseHelper.dateKey(start),
      'end_date': DatabaseHelper.dateKey(end),
      'count': rows.length,
      'memos': [
        for (final m in rows)
          {
            'date': m['date'],
            'category': m['category'],
            'category_label': memoCategories[m['category']] ?? m['category'],
            'note': m['note'],
          },
      ],
    };
  }

  /// start_date / end_date を検証して (開始日, 終了日) を返す
  static (DateTime, DateTime) _parseRange(Map<String, dynamic> args) {
    final start = DateTime.tryParse('${args['start_date']}');
    final end = DateTime.tryParse('${args['end_date']}');
    if (start == null || end == null) {
      throw const FormatException('start_date と end_date は YYYY-MM-DD 形式で指定してください。');
    }
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    if (e.isBefore(s)) {
      throw const FormatException('end_date は start_date 以降にしてください。');
    }
    if (e.difference(s).inDays + 1 > maxDays) {
      throw FormatException('期間が長すぎます。$maxDays日以内に分けて取得してください。');
    }
    return (s, e);
  }
}