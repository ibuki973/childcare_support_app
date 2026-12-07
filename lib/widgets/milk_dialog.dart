// lib/widgets/milk_dialog.dart
// ミルクの記録ポップアップ（記録時間・何ml・授乳タイマー）
// 保存先: records テーブル（type: 'milk'、amount: ml、ended_at: タイマー終了時刻）
import 'dart:async';

import 'package:flutter/material.dart';

import '../helpers/database_helper.dart';
import '../models/care_record.dart';
import 'record_card.dart';

const milkColor = Color(0xFFFAC4F2); // ピンク（Figmaと同じ）

/// 保存したら true を返す
Future<bool> showMilkDialog(
  BuildContext context, {
  required int childId,
  DateTime? day,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0x80333333),
    builder: (_) => MilkDialog(childId: childId, day: day),
  );
  return saved ?? false;
}

class MilkDialog extends StatefulWidget {
  const MilkDialog({super.key, required this.childId, this.day});

  final int childId;
  final DateTime? day; // 記録する日。省略すると今日

  @override
  State<MilkDialog> createState() => _MilkDialogState();
}

class _MilkDialogState extends State<MilkDialog> {
  static const double _rowHeight = 37; // Figmaの線の間隔
  static final List<int> _amounts = [for (var ml = 10; ml <= 300; ml += 10) ml];

  late DateTime _recordedAt;
  int? _amount; // 選んだml
  late final ScrollController _scroll;

  // タイマー
  DateTime? _timerStart;
  DateTime? _timerEnd;
  Timer? _ticker;

  bool _saving = false;

  bool get _timerRunning => _ticker != null;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final base = widget.day ?? now;
    _recordedAt = DateTime(base.year, base.month, base.day, now.hour, now.minute);
    // 最初は160ml付近が見えるようにする
    _scroll = ScrollController(
      initialScrollOffset: _amounts.indexOf(160) * _rowHeight,
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Duration get _elapsed {
    if (_timerStart == null) return Duration.zero;
    return (_timerEnd ?? DateTime.now()).difference(_timerStart!);
  }

  String _format(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // 「授乳時間を計る」ボタン：開始 → 停止 →（もう一度押すと計り直し）
  void _toggleTimer() {
    if (_timerRunning) {
      _ticker?.cancel();
      setState(() {
        _ticker = null;
        _timerEnd = DateTime.now();
      });
      return;
    }
    final now = DateTime.now();
    setState(() {
      _timerStart = now;
      _timerEnd = null;
      // 計り始めた時刻を記録時間にする
      _recordedAt = DateTime(
        _recordedAt.year,
        _recordedAt.month,
        _recordedAt.day,
        now.hour,
        now.minute,
      );
      _ticker = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    });
  }

  String get _timerLabel {
    if (_timerRunning) return '${_format(_elapsed)} ストップ';
    if (_timerStart != null) return '授乳 ${_format(_elapsed)}';
    return '授乳時間を計る';
  }

  Future<void> _save() async {
    if (_timerRunning) _toggleTimer(); // 計測中ならここで止める

    if (_amount == null && _timerStart == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('mlを選ぶか、授乳時間を計ってください')),
      );
      return;
    }

    setState(() => _saving = true);
    final duration = _elapsed;
    final record = CareRecord(
      childId: widget.childId,
      type: 'milk',
      recordedAt: _recordedAt,
      endedAt: _timerStart == null ? null : _recordedAt.add(duration),
      amount: _amount?.toDouble(),
      extra: {
        if (_timerStart != null) 'duration_sec': duration.inSeconds,
      },
    );

    try {
      await DatabaseHelper.instance.insertRecord(record);
    } catch (e) {
      debugPrint('ミルクの保存に失敗: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('保存できませんでした')),
      );
      return;
    }
    if (mounted) Navigator.pop(context, true);
  }

  Widget _amountRow(int ml) {
    final selected = ml == _amount;
    return InkWell(
      onTap: () => setState(() => _amount = selected ? null : ml),
      child: Container(
        color: selected ? const Color(0x55FAC4F2) : null,
        padding: const EdgeInsets.fromLTRB(21, 0, 25, 0),
        child: Container(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Colors.black, width: 1)),
          ),
          child: Row(
            children: [
              Text(
                '${ml}ml',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w300,
                ),
              ),
              const Spacer(),
              if (selected)
                const Icon(Icons.check_circle, color: Color(0xFFE48AD8)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RecordCardDialog(
      color: milkColor,
      title: 'ミルク',
      bodyHeight: 290,
      body: Column(
        children: [
          RecordTimeRow(
            time: _recordedAt,
            enabled: !_timerRunning,
            onChanged: (t) => setState(() => _recordedAt = t),
          ),
          const RecordDivider(),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              itemExtent: _rowHeight,
              padding: const EdgeInsets.only(bottom: 12),
              itemCount: _amounts.length,
              itemBuilder: (_, i) => _amountRow(_amounts[i]),
            ),
          ),
        ],
      ),
      bottom: Row(
        children: [
          Expanded(
            child: PillButton(
              icon: _timerRunning ? Icons.stop_circle_outlined : Icons.schedule,
              label: _timerLabel,
              onPressed: _saving ? null : _toggleTimer,
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 67,
            child: PillButton(
              label: 'OK',
              onPressed: _saving ? null : _save,
            ),
          ),
        ],
      ),
    );
  }
}
