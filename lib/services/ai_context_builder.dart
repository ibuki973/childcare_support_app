// lib/services/ai_context_builder.dart
// AIに毎回渡す「最低限の前提情報」（月齢・性別・今日の日付）を作る。
// 記録そのものは渡さず、AIが必要に応じてツール（ai_tools.dart）で取りに行く。
// 個人情報を減らすため、子どもの名前は送らない。
import 'package:intl/intl.dart';

import '../helpers/database_helper.dart';

class AiContextBuilder {
  /// 選択中の子どもの id と前提情報の文章。子ども未登録なら null。
  static Future<({int childId, String profile})?> build() async {
    final child = await DatabaseHelper.instance.getSelectedChild();
    if (child == null) return null;

    final birthday = _parseBirthday((child['birthday'] as String?) ?? '');
    final gender = switch (child['gender']) {
      '男' => '男の子',
      '女' => '女の子',
      _ => null,
    };
    final now = DateTime.now();
    const weekdays = ['月', '火', '水', '木', '金', '土', '日'];

    final profile = [
      if (birthday != null) '月齢: ${_formatAge(birthday)}',
      if (gender != null) '性別: $gender',
      '現在日時: ${DateFormat('yyyy-MM-dd HH:mm').format(now)}'
          '（${weekdays[now.weekday - 1]}曜日）',
    ].join('\n');

    return (childId: child['id'] as int, profile: profile);
  }

  /// 「2026年11月18日生」や「2026-11-18」を DateTime に変換する
  static DateTime? _parseBirthday(String raw) {
    final direct = DateTime.tryParse(raw.trim());
    if (direct != null) return direct;
    final n = RegExp(r'\d+')
        .allMatches(raw)
        .map((m) => int.parse(m.group(0)!))
        .toList();
    return n.length >= 3 ? DateTime(n[0], n[1], n[2]) : null;
  }

  /// 「1歳2カ月（生後425日）」の形にする
  static String _formatAge(DateTime birth) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final b = DateTime(birth.year, birth.month, birth.day);
    final days = today.difference(b).inDays.clamp(0, 1 << 30);

    var years = today.year - b.year;
    var months = today.month - b.month;
    if (today.day < b.day) months -= 1;
    if (months < 0) {
      years -= 1;
      months += 12;
    }
    if (years < 0) {
      years = 0;
      months = 0;
    }
    return '$years歳$monthsカ月（生後$days日）';
  }
}