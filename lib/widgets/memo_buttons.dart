// lib/widgets/memo_buttons.dart
import 'package:flutter/material.dart';
import '../models/memo_category.dart';
import 'memo_dialog.dart';
import 'child_required.dart';

// 起きる・寝る・病院・服薬・おやつ・予防接種・お風呂などのボタンを横に並べる
// 記録画面の下のアイコン列（ミルク・おむつ…）の後ろに置く想定
class MemoButtonRow extends StatelessWidget {
  const MemoButtonRow({
    super.key,
    required this.date,
    this.childId,
    this.size = 90,
  });

  final DateTime date; // 記録画面で表示している日付
  final int? childId;
  final double size; // ボタン1つの大きさ（縦横）

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final category in MemoCategory.values)
            MemoCategoryButton(
              category: category,
              size: size,
              onTap: () async {
                // childId が渡されていなければ選択中の子どもを使う（未登録なら案内を出す）
                final id = childId ?? await requireSelectedChildId(context);
                if (id == null || !context.mounted) return;
                showMemoDialog(
                  context,
                  category: category,
                  date: date,
                  childId: id,
                );
              },
            ),
        ],
      ),
    );
  }
}

// 1つ分のボタン（ミルクアイコンと同じ大きさ。丸や文字は size に合わせて大きくなる）
class MemoCategoryButton extends StatelessWidget {
  const MemoCategoryButton({
    super.key,
    required this.category,
    required this.onTap,
    this.size = 90,
  });

  final MemoCategory category;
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
                color: category.color,
                shape: BoxShape.circle,
              ),
              child: Icon(category.icon, color: Colors.white, size: 28 * scale),
            ),
            SizedBox(height: 6 * scale),
            Text(
              category.label,
              style: TextStyle(
                fontSize: 15 * scale,
                fontWeight: FontWeight.w800,
                color: category.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}