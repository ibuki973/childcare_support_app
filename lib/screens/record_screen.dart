// lib/screens/record_screen.dart
import 'package:flutter/material.dart';
import '../widgets/care_icon_buttons.dart';
import '../widgets/memo_buttons.dart';
import '../widgets/record_timeline.dart';
import '../widgets/simple_record_buttons.dart';

class RecordScreen extends StatelessWidget {
  const RecordScreen({super.key});

  // ===== 位置と大きさ（ここの数字を変えて調整） =====
  static const double contentWidthRatio = 0.9; // まとめ欄・タイムライン・ボタン欄の幅：画面の何割か
  static const double topSpaceRatio = 0.02; // 上の余白：画面の高さの何割か
  static const double summaryHeight = 56; // まとめ欄の高さ（固定）
  static const double summaryGap = 12; // まとめ欄とタイムラインのすき間
  static const double timelineBarGap = 16; // タイムラインと記録ボタン欄のすき間
  static const double barHeight = 110; // 記録ボタン欄の高さ
  static const double buttonSize = barHeight; // 記録ボタン1つの大きさ（縦横）。今はバーの高さと同じ

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context); // 端末の画面サイズ
    final contentWidth = size.width * contentWidthRatio;

    return Column(
      children: [
        // 簡易記録（トイレ・せき・吐く…）のボタン
        Expanded(
          child: Center(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                for (final t in simpleRecordTypes)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: t.color,
                      foregroundColor: t.color.computeLuminance() < 0.45
                          ? Colors.white
                          : Colors.black87,
                      side: const BorderSide(color: Colors.black26), // 白でも見えるように
                    ),
                    icon: Icon(t.icon),
                    label: Text(t.label),
                    onPressed: () async {
                      // 子どもが未登録なら案内を出して記録させない
                      final childId = await requireSelectedChildId(context);
                      if (childId == null || !context.mounted) return;

        // 1日の回数のまとめ欄（今は仮の箱。あとで中身を作る）
        SizedBox(
          width: contentWidth,
          height: summaryHeight,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 10,
                  spreadRadius: 2,
                  offset: Offset(2, 2),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: summaryGap),

        // その日の記録を時刻順に並べたタイムライン（残りの高さを使う）
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: contentWidth,
              child: const RecordTimeline(),
            ),
          ),
        ),

        const SizedBox(height: timelineBarGap), // 下のバーとのすき間

        // 下のアイコン列（Figmaの白い角丸バー）。幅はタイムラインと同じ
        // ミルク・おむつ → トイレ・せき・吐く・怪我 → 起きる・寝る・病院・服薬・おやつ・予防接種・お風呂 の順に並べる
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Container(
            width: contentWidth, // タイムラインと同じ幅
            height: barHeight,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(40),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 10,
                  spreadRadius: 2,
                  offset: Offset(2, 2),
                ),
              ],
            ),
            // 押したときに光る（波紋）が白いバーに隠れないようにする
            child: Material(
              type: MaterialType.transparency,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                // ボタンがバーの上下の真ん中に来るよう、上下に余白を入れる
                // （ボタンとバーが同じ高さのときは 0 になる）
                padding: const EdgeInsets.symmetric(
                  horizontal: 33,
                  vertical: (barHeight - buttonSize) / 2,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CareIconButtonRow(
                      date: DateTime.now(),
                      size: buttonSize,
                    ), // ミルク・おむつ
                    const SimpleRecordButtonRow(
                      size: buttonSize,
                    ), // トイレ・せき・吐く・怪我
                    MemoButtonRow(
                      date: DateTime.now(),
                      size: buttonSize,
                    ), // 起きる〜お風呂
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}