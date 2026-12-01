// lib/widgets/child_required.dart
// 記録の前に「子どもが登録されているか」を確かめる共通処理。
// 未登録なら案内を出して null を返すので、持ち主のない記録ができない。
import 'package:flutter/material.dart';

import '../helpers/database_helper.dart';
import '../screens/add_child_screen.dart';

/// 選択中の子どもの id を返す。子どもが未登録なら案内を表示して null を返す。
Future<int?> requireSelectedChildId(BuildContext context) async {
  final child = await DatabaseHelper.instance.getSelectedChild();
  final id = child?['id'] as int?;
  if (id != null) return id;

  if (context.mounted) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: const Text('記録する前に、子どもを登録してください'),
          action: SnackBarAction(
            label: '登録する',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddChildScreen()),
              );
            },
          ),
        ),
      );
  }
  return null;
}