// lib/screens/record_screen.dart
import 'package:flutter/material.dart';
import '../records/simple_record_types.dart';
import '../widgets/care_icon_buttons.dart';
import '../widgets/child_required.dart';
import '../widgets/memo_buttons.dart';
import '../widgets/simple_record_sheet.dart';

class RecordScreen extends StatelessWidget {
  const RecordScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
                    },
                  ),
              ],
            ),
          ),
        ),

        // 下のアイコン列（Figmaの白い角丸バー）
        // ミルク・おむつ → 病院・服薬・おやつ・予防接種 の順に並べる
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          child: Container(
            height: 90,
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
                padding: const EdgeInsets.symmetric(horizontal: 33),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CareIconButtonRow(date: DateTime.now()), // ミルク・おむつ
                    MemoButtonRow(date: DateTime.now()), // 病院・服薬・おやつ・予防接種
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