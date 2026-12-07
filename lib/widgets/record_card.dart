// lib/widgets/record_card.dart
// ミルク・おむつのポップアップで共通に使う部品。
// Figmaの「色付きの角丸カード＋白い中身＋下のボタン」の形。
import 'package:flutter/material.dart';

/// 色付きの角丸カード（タイトル・白い中身・下のボタン列）
class RecordCardDialog extends StatelessWidget {
  const RecordCardDialog({
    super.key,
    required this.color,
    required this.title,
    required this.body,
    required this.bottom,
    this.bodyHeight = 239,
  });

  final Color color;
  final String title;
  final Widget body; // 白い中身
  final Widget bottom; // 下のボタン列
  final double bodyHeight;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: color,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      child: SizedBox(
        width: 297,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(17, 22, 17, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 9),
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                height: bodyHeight,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: body,
              ),
              const SizedBox(height: 15),
              bottom,
            ],
          ),
        ),
      ),
    );
  }
}

/// 白い丸ボタン（「授乳時間を計る」「OK」など）
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 22),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w300,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 「記録時間 10:30 >」の行。タップで時刻を変えられる。
class RecordTimeRow extends StatelessWidget {
  const RecordTimeRow({
    super.key,
    required this.time,
    required this.onChanged,
    this.enabled = true,
  });

  final DateTime time;
  final ValueChanged<DateTime> onChanged;
  final bool enabled;

  String _two(int n) => n.toString().padLeft(2, '0');

  Future<void> _pick(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(time),
    );
    if (picked == null) return;
    onChanged(
      DateTime(time.year, time.month, time.day, picked.hour, picked.minute),
    );
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? () => _pick(context) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(21, 14, 17, 10),
        child: Row(
          children: [
            const Text(
              '記録時間',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w300),
            ),
            const Spacer(),
            Text(
              '${_two(time.hour)}:${_two(time.minute)}',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
            ),
            Icon(
              Icons.chevron_right,
              color: enabled ? Colors.black54 : Colors.transparent,
            ),
          ],
        ),
      ),
    );
  }
}

/// 白い中身の中の横線（Figmaと同じ左右の余白）
class RecordDivider extends StatelessWidget {
  const RecordDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: 1,
      thickness: 1,
      indent: 21,
      endIndent: 25,
      color: Colors.black,
    );
  }
}
