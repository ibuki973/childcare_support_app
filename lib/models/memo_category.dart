// lib/models/memo_category.dart
import 'package:flutter/material.dart';

// メモの種類（色・アイコンを変えたいときはここだけ直せばOK）
// DBには category.name（wake, sleep, hospital など）が保存される
enum MemoCategory {
  wake('起きる', Color(0xFFFFB74D), Icons.wb_sunny, isTime: true),
  sleep('寝る', Color(0xFF7E57C2), Icons.bedtime, isTime: true),
  hospital('病院', Color(0xFF8FD1BD), Icons.local_hospital),
  medicine('服薬', Color(0xFF7CB342), Icons.medication), // 濃い黄緑
  snack('おやつ', Color(0xFFFFC48C), Icons.cookie), // 薄いオレンジ
  vaccine('予防接種', Color(0xFF6FA8DC), Icons.vaccines),
  bath('お風呂', Color(0xFFB3E1B8), Icons.bathtub_outlined); // 青

  const MemoCategory(
    this.label,
    this.color,
    this.icon, {
    this.isTime = false,
  });

  final String label;
  final Color color;
  final IconData icon;
  final bool isTime;

  /// true なら、書いた内容を records テーブルに「1回の記録」として保存し、
  /// 記録画面のタイムラインに出す（病院・服薬・おやつ・予防接種・お風呂）。
  /// records の type には category.name（hospital など）が入る。
  bool get isRecord => !isTime;

  /// records の type（hospital など）から種類を探す。見つからなければ null
  static MemoCategory? fromRecordType(String type) {
    for (final c in MemoCategory.values) {
      if (c.isRecord && c.name == type) return c;
    }
    return null;
  }
}