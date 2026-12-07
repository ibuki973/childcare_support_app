// lib/widgets/diaper_dialog.dart
// おむつの記録ポップアップ（うんち・おしっこ・両方の選択、うんちの状態メモ）
// 保存先: records テーブル（type: 'diaper'、extra: 種類、note: うんちの状態）
import 'package:flutter/material.dart';

import '../helpers/database_helper.dart';
import '../models/care_record.dart';
import 'memo_dialog.dart'; // 横線入りのメモ欄（LinedMemoField）を使い回す
import 'record_card.dart';

const diaperColor = Color(0xFFF4D99B); // 黄色（Figmaと同じ）
const _diaperDark = Color(0xFFB8892A); // 黄色の上の文字・枠用（読みやすい濃さ）

// 種類の名前（poo など）と項目名（hasPoo など）は別の名前にする
// （同じ名前にするとDartのコンパイラが止まってしまう）
enum DiaperKind {
  poo('うんち', hasPoo: true),
  pee('おしっこ', hasPee: true),
  both('両方', hasPoo: true, hasPee: true);

  const DiaperKind(this.label, {this.hasPoo = false, this.hasPee = false});

  final String label;
  final bool hasPoo;
  final bool hasPee;
}

/// 保存したら true を返す
Future<bool> showDiaperDialog(
  BuildContext context, {
  required int childId,
  DateTime? day,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0x80333333),
    builder: (_) => DiaperDialog(childId: childId, day: day),
  );
  return saved ?? false;
}

class DiaperDialog extends StatefulWidget {
  const DiaperDialog({super.key, required this.childId, this.day});

  final int childId;
  final DateTime? day;

  @override
  State<DiaperDialog> createState() => _DiaperDialogState();
}

class _DiaperDialogState extends State<DiaperDialog> {
  late DateTime _recordedAt;
  DiaperKind? _kind;
  final TextEditingController _memo = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final base = widget.day ?? now;
    _recordedAt = DateTime(base.year, base.month, base.day, now.hour, now.minute);
  }

  @override
  void dispose() {
    _memo.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final kind = _kind;
    if (kind == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('うんち・おしっこ・両方のどれかを選んでください')),
      );
      return;
    }

    setState(() => _saving = true);
    final memo = _memo.text.trim();
    final record = CareRecord(
      childId: widget.childId,
      type: 'diaper',
      recordedAt: _recordedAt,
      // うんちの状態はうんちがあるときだけ保存する
      note: (kind.hasPoo && memo.isNotEmpty) ? memo : null,
      extra: {
        'kind': kind.label,
        'poo': kind.hasPoo,
        'pee': kind.hasPee,
      },
    );

    try {
      await DatabaseHelper.instance.insertRecord(record);
    } catch (e) {
      debugPrint('おむつの保存に失敗: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('保存できませんでした')),
      );
      return;
    }
    if (mounted) Navigator.pop(context, true);
  }

  Widget _kindButton(DiaperKind kind) {
    final selected = kind == _kind;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: SizedBox(
          height: 40,
          child: TextButton(
            onPressed: () => setState(() => _kind = kind),
            style: TextButton.styleFrom(
              backgroundColor: selected ? diaperColor : Colors.white,
              foregroundColor: selected ? Colors.white : _diaperDark,
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: diaperColor, width: 2),
              ),
            ),
            child: Text(
              kind.label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showsStool = _kind?.hasPoo ?? false;

    return RecordCardDialog(
      color: diaperColor,
      title: 'おむつ',
      bodyHeight: 330,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RecordTimeRow(
            time: _recordedAt,
            onChanged: (t) => setState(() => _recordedAt = t),
          ),
          const RecordDivider(),

          // うんち / おしっこ / 両方
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 14, 15, 6),
            child: Row(
              children: [for (final k in DiaperKind.values) _kindButton(k)],
            ),
          ),

          // うんちの状態（うんち・両方のときだけ書ける）
          const Padding(
            padding: EdgeInsets.fromLTRB(21, 6, 21, 0),
            child: Text(
              'うんちの状態（色・かたさ・量など）',
              style: TextStyle(fontSize: 13, color: Colors.black54),
            ),
          ),
          Expanded(
            child: showsStool
                ? LinedMemoField(controller: _memo)
                : const Center(
                    child: Text(
                      'うんち・両方を選ぶと書けます',
                      style: TextStyle(fontSize: 14, color: Colors.black38),
                    ),
                  ),
          ),
        ],
      ),
      bottom: Align(
        alignment: Alignment.centerRight,
        child: SizedBox(
          width: 67,
          child: PillButton(label: 'OK', onPressed: _saving ? null : _save),
        ),
      ),
    );
  }
}
