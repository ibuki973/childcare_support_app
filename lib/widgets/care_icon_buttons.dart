// lib/widgets/care_icon_buttons.dart
// 記録画面の下のバーに並べる「ミルク」「おむつ」のアイコンボタン
import 'package:flutter/material.dart';

import 'child_required.dart';
import 'diaper_dialog.dart';
import 'milk_dialog.dart';

class CareIconButtonRow extends StatelessWidget {
  const CareIconButtonRow({super.key, required this.date});

  final DateTime date; // 記録画面で表示している日付

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _IconImageButton(
          asset: 'assets/images/milk_icon.png',
          label: 'ミルク',
          onTap: () => _open(
            context,
            label: 'ミルク',
            open: (childId) =>
                showMilkDialog(context, childId: childId, day: date),
          ),
        ),
        _IconImageButton(
          asset: 'assets/images/diaper_icon.png',
          label: 'おむつ',
          onTap: () => _open(
            context,
            label: 'おむつ',
            open: (childId) =>
                showDiaperDialog(context, childId: childId, day: date),
          ),
        ),
      ],
    );
  }

  // 子どもが登録されているか確かめてからポップアップを開く
  Future<void> _open(
      BuildContext context, {
        required String label,
        required Future<bool> Function(int childId) open,
      }) async {
    final childId = await requireSelectedChildId(context);
    if (childId == null || !context.mounted) return;

    final saved = await open(childId);
    if (saved && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$labelを記録しました')),
      );
    }
  }
}

// Figmaのアイコン画像（90×90）をそのままボタンにする
class _IconImageButton extends StatelessWidget {
  const _IconImageButton({
    required this.asset,
    required this.label,
    required this.onTap,
  });

  final String asset;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: SizedBox(
        width: 90,
        height: 90,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Image.asset(asset, width: 90, height: 90, fit: BoxFit.cover),
        ),
      ),
    );
  }
}