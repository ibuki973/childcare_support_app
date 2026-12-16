// lib/widgets/simple_record_buttons.dart
// 記録画面の下のバーに並べる「トイレ」「せき」「吐く」「怪我」のボタン
import 'package:flutter/material.dart';

import '../records/simple_record_types.dart';
import 'child_required.dart';
import 'simple_record_sheet.dart';

class SimpleRecordButtonRow extends StatelessWidget {
  const SimpleRecordButtonRow({super.key, this.size = 90});

  final double size; // ボタン1つの大きさ（縦横）

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final t in simpleRecordButtonTypes)
          _SimpleRecordButton(
            recordType: t,
            size: size,
            onTap: () => _open(context, t),
          ),
      ],
    );
  }

  // 子どもが登録されているか確かめてから入力ダイアログを開く
  Future<void> _open(BuildContext context, SimpleRecordType t) async {
    final childId = await requireSelectedChildId(context);
    if (childId == null || !context.mounted) return;

    final saved = await showSimpleRecordSheet(
      context,
      recordType: t,
      childId: childId, // 選択中の子ども
    );
    if (saved && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${t.label}を記録しました')),
      );
    }
  }
}

// 1つ分のボタン（起きる・寝るなどと同じ大きさ、色付きの丸＋ラベル）
class _SimpleRecordButton extends StatelessWidget {
  const _SimpleRecordButton({
    required this.recordType,
    required this.onTap,
    required this.size,
  });

  final SimpleRecordType recordType;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    // 90×90 のときの大きさ（丸50・アイコン28・文字15）を基準に、size に合わせて拡大する
    final scale = size / 90;
    return SizedBox(
      width: size,
      height: size,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 50 * scale,
              height: 50 * scale,
              decoration: BoxDecoration(
                color: recordType.color,
                shape: BoxShape.circle,
              ),
              child: Icon(recordType.icon, color: Colors.white, size: 28 * scale),
            ),
            SizedBox(height: 6 * scale),
            Text(
              recordType.label,
              style: TextStyle(
                fontSize: 15 * scale,
                fontWeight: FontWeight.w800,
                color: recordType.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}