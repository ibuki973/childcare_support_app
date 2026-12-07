// lib/widgets/child_required.dart
// 記録の前に「子どもが登録されているか」を確かめる共通処理。
// 未登録なら案内を出して null を返すので、持ち主のない記録ができない。
import 'dart:async';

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
    final notifier = DatabaseHelper.instance.selectedChildIdNotifier;
    messenger.clearSnackBars();
    final controller = messenger.showSnackBar(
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

    // 「登録する」ボタン付きの案内は自動で消えないので、
    // 4秒たったとき・子どもが登録されたときに自分で閉じる
    var closed = false;
    void close() {
      if (closed) return;
      closed = true;
      controller.close();
    }

    void onChildChanged() {
      if (notifier.value != null) close();
    }

    notifier.addListener(onChildChanged);
    final timer = Timer(const Duration(seconds: 4), close);
    controller.closed.whenComplete(() {
      closed = true;
      timer.cancel();
      notifier.removeListener(onChildChanged);
    });
  }
  return null;
}