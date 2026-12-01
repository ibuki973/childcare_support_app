// lib/screens/ai_screen.dart
// AI相談チャット画面。送信のたびに最新の育児記録をAIに渡す。
import 'package:flutter/material.dart';

import '../services/ai_context_builder.dart';
import '../services/ai_service.dart';
import '../services/ai_tools.dart';

class AiScreen extends StatefulWidget {
  const AiScreen({super.key});

  @override
  State<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends State<AiScreen> {
  final _ai = AiService();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatMessage> _messages = [];
  bool _sending = false;
  String _status = '考えています…'; // ツール実行中は「記録を確認しています…」に変わる

  static const _suggestions = [
    '最近の記録を見て、気になることはある？',
    'せきが続いているときに家でできることは？',
    'この月齢の睡眠時間の目安は？',
    '離乳食の進め方を教えて',
  ];

  @override
  void dispose() {
    _ai.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _sending) return;

    setState(() {
      _messages.add(ChatMessage(role: 'user', content: text));
      _sending = true;
      _status = '考えています…';
    });
    _input.clear();
    _scrollToBottom();

    try {
            final ctx = await AiContextBuilder.build(); // 月齢・今日の日付など
      final reply = await _ai.ask(
        history: _messages,
        childProfile: ctx?.profile,
        // 子どもが登録されていればツールを渡す（AIが必要なときにDBを読みに行く）
        tools: ctx == null ? const [] : AiTools.definitions,
        executeTool: ctx == null
            ? null
            : (name, args) => AiTools.execute(name, args, ctx.childId),
        onToolCall: (name) {
          if (mounted) setState(() => _status = AiTools.statusLabel(name));
        },
      );
      if (!mounted) return;
      setState(() => _messages.add(ChatMessage(role: 'assistant', content: reply)));
    } catch (e) {
      if (!mounted) return;
      // 失敗した質問は履歴から外し、入力欄に戻して再送できるようにする
      setState(() => _messages.removeLast());
      _input.text = text;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e is AiServiceException ? e.message : 'エラーが発生しました：$e')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('AI 相談'),
        actions: [
          if (_messages.isNotEmpty)
            IconButton(
              tooltip: '会話をリセット',
              icon: const Icon(Icons.refresh),
              onPressed: _sending ? null : () => setState(_messages.clear),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildNotice(),
            Expanded(
              child: _messages.isEmpty ? _buildEmpty() : _buildMessages(),
            ),
            if (_sending)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 8),
                    Text(_status, style: const TextStyle(color: Colors.black54)),
                  ],
                ),
              ),
            _buildInput(),
          ],
        ),
      ),
    );
  }

  Widget _buildNotice() {
    final configured = AiService.isConfigured;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: configured ? const Color(0xFFFFF8E1) : const Color(0xFFFFEBEE),
      child: Text(
        configured
            ? 'AIの回答は医療的な診断ではありません。心配なときは受診や #8000（子ども医療電話相談）へ。'
            : 'APIキーが未設定です。.env に OPENAI_API_KEY を書いてアプリを再ビルドしてください。',
        style: const TextStyle(fontSize: 12, color: Colors.black87),
      ),
    );
  }

  Widget _buildEmpty() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 24),
        const Icon(Icons.chat_bubble_outline, size: 48, color: Colors.black26),
        const SizedBox(height: 12),
        const Text(
          '記録をもとに、育児の相談にのります。',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final s in _suggestions)
              ActionChip(label: Text(s), onPressed: () => _send(s)),
          ],
        ),
      ],
    );
  }

  Widget _buildMessages() {
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      itemCount: _messages.length,
      itemBuilder: (context, i) {
        final m = _messages[i];
        final isUser = m.role == 'user';
        return Align(
          alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.8,
            ),
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isUser ? const Color(0xFFEDE7F6) : const Color(0xFFF5F5F5),
              borderRadius: BorderRadius.circular(16),
            ),
            child: SelectableText(m.content, style: const TextStyle(fontSize: 15, height: 1.5)),
          ),
        );
      },
    );
  }

  Widget _buildInput() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _input,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: const InputDecoration(
                hintText: '気になることを入力…',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(24)),
                ),
                contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.send),
            color: Colors.deepPurple,
            onPressed: _sending ? null : _send,
          ),
        ],
      ),
    );
  }
}