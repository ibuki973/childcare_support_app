// lib/widgets/record_timeline.dart
// 記録画面の上に出す「その日の記録」のタイムライン。
// 記録した時刻を縦線（数直線）の左に古い順に上から並べ、線の右に記録の名前のカードを出す。
// 新しい記録ほど下に増えていくので、下へ縦スクロールして1日分を見る。
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../helpers/database_helper.dart';
import '../models/care_record.dart';
import '../models/memo_category.dart';
import '../records/simple_record_types.dart';
import 'memo_dialog.dart';

/// タイムラインに並べる1件分（時刻・名前・色）
class TimelineEntry {
  const TimelineEntry({
    required this.time,
    required this.label,
    required this.color,
    this.record,
  });

  final DateTime time;
  final String label;
  final Color color;
  final CareRecord? record; // records テーブルの記録（起きる・寝るは null）
}

// records テーブルの type から、表示する名前と色を決める
const _milkColor = Color(0xFFF7C4F1);
const _diaperColor = Color(0xFFF3D696);
const _otherColor = Color(0xFFBDBDBD);

String _labelForType(String type) {
  switch (type) {
    case 'milk':
      return 'ミルク';
    case 'diaper':
      return 'おむつ';
  }
  // 病院・服薬・おやつ・予防接種・お風呂
  final memo = MemoCategory.fromRecordType(type);
  if (memo != null) return memo.label;
  return findSimpleRecordType(type)?.label ?? type;
}

Color _colorForType(String type) {
  switch (type) {
    case 'milk':
      return _milkColor;
    case 'diaper':
      return _diaperColor;
  }
  final memo = MemoCategory.fromRecordType(type);
  if (memo != null) return memo.color;
  return findSimpleRecordType(type)?.color ?? _otherColor;
}

// ===== タイムラインの中身の大きさ（箱に対する割合。ここの数字を変えて調整） =====
// 「箱」は、タイムラインのカードのうち日付の行を除いた、線とカードが描かれる部分のこと
const double _slotHeightRatio = 0.1; // 1件分の高さ：箱の高さの何割か（0.1 → 1画面に約10件）
const double _verticalPaddingRatio = 0.03; // 上下の余白：箱の高さの何割か
const double _sidePaddingRatio = 0.05; // 左右の余白：箱の幅の何割か
const double _timeColumnRatio = 0.15; // 時刻を書く列の幅：箱の幅の何割か
const double _timeFontRatio = 0.03; // 記録の時刻（「05分」）の文字の大きさ：箱の幅の何割か
const double _markerRatio = 0.037; // 線の上の丸の大きさ：箱の幅の何割か
const double _cardWidthRatio = 0.6; // カードの幅：箱の幅の何割か
const double _cardHeightRatio = 0.7; // カードの高さ：1件分の高さの何割か
const double _labelFontRatio = 0.4; // カードの文字の大きさ：カードの高さの何割か
const double _dividerHeightRatio = 0.6; // 「10:00 ───」の区切りの行の高さ：1件分の高さの何割か
const double _hourFontScale = 1.3; // 区切りの時刻（「10:00」）の文字の大きさ：記録の時刻の何倍か

/// 箱の幅・高さから計算した、タイムラインの中身の大きさ
class _TimelineMetrics {
  const _TimelineMetrics({
    required this.slotHeight,
    required this.verticalPadding,
    required this.sidePadding,
    required this.timeColumnWidth,
    required this.timeFontSize,
    required this.hourFontSize,
    required this.markerSize,
    required this.gap,
    required this.cardWidth,
    required this.cardHeight,
    required this.labelFontSize,
    required this.dividerHeight,
  });

  factory _TimelineMetrics.fromBox(double boxWidth, double boxHeight) {
    final slotHeight = boxHeight * _slotHeightRatio;
    final sidePadding = boxWidth * _sidePaddingRatio;
    final timeColumnWidth = boxWidth * _timeColumnRatio;
    final markerSize = boxWidth * _markerRatio;
    final gap = markerSize; // 丸とカードのすき間
    final cardHeight = slotHeight * _cardHeightRatio;
    final timeFontSize = boxWidth * _timeFontRatio;

    // カードが箱の右からはみ出さないよう、使える幅を上限にする
    final usableWidth =
        boxWidth - sidePadding * 2 - timeColumnWidth - markerSize - gap;
    final cardWidth =
        math.max(0.0, math.min(boxWidth * _cardWidthRatio, usableWidth));

    return _TimelineMetrics(
      slotHeight: slotHeight,
      verticalPadding: boxHeight * _verticalPaddingRatio,
      sidePadding: sidePadding,
      timeColumnWidth: timeColumnWidth,
      timeFontSize: timeFontSize,
      hourFontSize: timeFontSize * _hourFontScale,
      markerSize: markerSize,
      gap: gap,
      cardWidth: cardWidth,
      cardHeight: cardHeight,
      labelFontSize: cardHeight * _labelFontRatio,
      dividerHeight: slotHeight * _dividerHeightRatio,
    );
  }

  final double slotHeight;
  final double verticalPadding;
  final double sidePadding;
  final double timeColumnWidth;
  final double timeFontSize;
  final double hourFontSize;
  final double markerSize;
  final double gap;
  final double cardWidth;
  final double cardHeight;
  final double labelFontSize;
  final double dividerHeight;

  /// 縦線の横の位置（時刻の列の右、丸の真ん中）
  double get lineX => sidePadding + timeColumnWidth + markerSize / 2;
}

class RecordTimeline extends StatefulWidget {
  const RecordTimeline({super.key});

  @override
  State<RecordTimeline> createState() => _RecordTimelineState();
}

class _RecordTimelineState extends State<RecordTimeline> {
  final ScrollController _scroll = ScrollController();
  DateTime _day = _today();
  List<TimelineEntry> _entries = [];
  bool _loading = true;
  bool _noChild = false;
  int _loadCount = 0; // 古い読み込み結果で上書きしないための番号

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  bool get _isToday => _day == _today();

  @override
  void initState() {
    super.initState();
    final db = DatabaseHelper.instance;
    // 子どもを切り替えたとき・記録を保存したときに読み込み直す
    db.selectedChildIdNotifier.addListener(_reload);
    db.dataVersionNotifier.addListener(_reload);
    _load();
  }

  @override
  void dispose() {
    final db = DatabaseHelper.instance;
    db.selectedChildIdNotifier.removeListener(_reload);
    db.dataVersionNotifier.removeListener(_reload);
    _scroll.dispose();
    super.dispose();
  }

  void _reload() => _load();

  // 選んでいる日の記録（records）と、起きる・寝るの時刻（memos）を読み込む
  Future<void> _load() async {
    final loadId = ++_loadCount;
    final db = DatabaseHelper.instance;
    var entries = <TimelineEntry>[];
    var noChild = false;

    try {
      final child = await db.getSelectedChild();
      if (child == null) {
        noChild = true;
      } else {
        final childId = child['id'] as int;

        final records = await db.getRecordsForDay(childId, _day);
        for (final r in records) {
          entries.add(TimelineEntry(
            time: r.recordedAt,
            label: _labelForType(r.type),
            color: _colorForType(r.type),
            record: r,
          ));
        }

        // 起きる・寝るはメモに「07:30」の形で時刻が入っているので、それも並べる
        final timeCategories =
            MemoCategory.values.where((c) => c.isTime).toList();
        final memos = await db.getMemosInRange(
          childId,
          _day,
          _day,
          categories: [for (final c in timeCategories) c.name],
        );
        for (final m in memos) {
          final category = timeCategories
              .where((c) => c.name == m['category'])
              .firstOrNull;
          final time = _parseTime(m['note'] as String?);
          if (category == null || time == null) continue;
          entries.add(TimelineEntry(
            time: DateTime(_day.year, _day.month, _day.day, time.$1, time.$2),
            label: category.label,
            color: category.color,
          ));
        }

        entries.sort((a, b) => a.time.compareTo(b.time));
      }
    } catch (e) {
      debugPrint('タイムラインの読み込みに失敗: $e');
      entries = [];
    }

    if (!mounted || loadId != _loadCount) return;
    setState(() {
      _entries = entries;
      _noChild = noChild;
      _loading = false;
    });

    // いちばん新しい記録（下端）が見えるようにスクロールする
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  // 「07:30」→ (7, 30)
  (int, int)? _parseTime(String? text) {
    if (text == null) return null;
    final parts = text.trim().split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return (h, m);
  }

  // タイムラインの記録をタップしたとき。
  // 病院・服薬・おやつ・予防接種・お風呂なら、記録ボタンと同じメモ欄で内容を開く
  void _openEntry(TimelineEntry entry) {
    final record = entry.record;
    if (record == null) return;
    final category = MemoCategory.fromRecordType(record.type);
    if (category == null) return; // ミルク・トイレなどは今は何もしない
    showMemoDialog(
      context,
      category: category,
      date: record.recordedAt,
      childId: record.childId,
      record: record,
    );
  }

  /// タップでメモ欄を開ける記録かどうか
  static bool _canOpen(TimelineEntry entry) =>
      entry.record != null &&
      MemoCategory.fromRecordType(entry.record!.type) != null;

  void _changeDay(int days) {
    final next = _day.add(Duration(days: days));
    if (next.isAfter(_today())) return; // 未来の日には進めない
    setState(() => _day = DateTime(next.year, next.month, next.day));
    _load();
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2000),
      lastDate: _today(),
    );
    if (picked == null || !mounted) return;
    setState(() => _day = DateTime(picked.year, picked.month, picked.day));
    _load();
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 10,
            spreadRadius: 2,
            offset: Offset(2, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  // 「< 2026/09/26 >」の行
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            tooltip: '前の日',
            onPressed: () => _changeDay(-1),
          ),
          InkWell(
            onTap: _pickDay,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                '${_day.year}/${_two(_day.month)}/${_two(_day.day)}',
                style: const TextStyle(fontSize: 22),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            tooltip: '次の日',
            onPressed: _isToday ? null : () => _changeDay(1),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_noChild) {
      return const _Message('子どもを登録すると、\nここに記録が表示されます');
    }
    if (_entries.isEmpty) {
      return const _Message('この日の記録はまだありません');
    }
    return _buildTimeline();
  }

  Widget _buildTimeline() {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 箱の大きさから、中身の大きさを計算する
        final m = _TimelineMetrics.fromBox(
          constraints.maxWidth,
          constraints.maxHeight,
        );
        // 記録を並べる。各時間（00分〜59分）の最初の記録の上には
        // 「10:00 ───」の区切り線を入れる（記録のない時間には出さない）
        final rows = <Widget>[];
        var contentRowsHeight = 0.0;
        int? lastHour;
        for (final e in _entries) {
          if (e.time.hour != lastHour) {
            rows.add(_HourDivider(hour: e.time.hour, metrics: m));
            contentRowsHeight += m.dividerHeight;
            lastHour = e.time.hour;
          }
          rows.add(_TimelineRow(
            entry: e,
            metrics: m,
            onTap: _canOpen(e) ? () => _openEntry(e) : null,
          ));
          contentRowsHeight += m.slotHeight;
        }

        // 記録が少なくても縦線は下まで引く
        final contentHeight = math.max(
          constraints.maxHeight,
          m.verticalPadding * 2 + contentRowsHeight,
        );

        return SingleChildScrollView(
          controller: _scroll, // 縦スクロール
          child: SizedBox(
            width: constraints.maxWidth,
            height: contentHeight,
            child: Stack(
              children: [
                // 数直線の縦線
                Positioned(
                  top: 0,
                  bottom: 0,
                  left: m.lineX - 0.5,
                  child: Container(width: 1, color: Colors.black),
                ),
                // 右は余白を取らない（区切りの横線を箱の右端まで引くため）
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    m.sidePadding,
                    m.verticalPadding,
                    0,
                    m.verticalPadding,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: rows,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// 1時間ごとの区切り：左に「10:00」、縦線から右端まで横線
class _HourDivider extends StatelessWidget {
  const _HourDivider({required this.hour, required this.metrics});

  final int hour;
  final _TimelineMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    final label = '${hour.toString().padLeft(2, '0')}:00';
    return Semantics(
      label: '$label台',
      child: SizedBox(
        height: m.dividerHeight,
        child: Row(
          children: [
            SizedBox(
              width: m.timeColumnWidth,
              child: Padding(
                padding: EdgeInsets.only(right: m.gap),
                child: Text(
                  label,
                  textAlign: TextAlign.right,
                  // 記録の「05分」より少し大きくする
                  style: TextStyle(
                    fontSize: m.hourFontSize,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            Expanded(child: Container(height: 1, color: Colors.black)),
          ],
        ),
      ),
    );
  }
}

// 1件分：左に時刻、線の上に丸、右に色付きの横長カード
class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.entry,
    required this.metrics,
    this.onTap,
  });

  final TimelineEntry entry;
  final _TimelineMetrics metrics;
  final VoidCallback? onTap; // null ならタップしても何もしない

  static String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    // 時は上の区切り（10:00）に出すので、ここは分だけ（例: 05分）
    final minute = '${_two(entry.time.minute)}分';
    final note = entry.record?.note;
    final hasNote = note != null && note.trim().isNotEmpty;
    return Semantics(
      label: '${entry.time.hour}時$minute ${entry.label}',
      button: onTap != null,
      child: SizedBox(
        height: m.slotHeight,
        child: Row(
          children: [
            // 分（線の左に右寄せ）
            SizedBox(
              width: m.timeColumnWidth,
              child: Padding(
                padding: EdgeInsets.only(right: m.gap),
                child: Text(
                  minute,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: m.timeFontSize),
                ),
              ),
            ),
            // 線の上の丸
            Container(
              width: m.markerSize,
              height: m.markerSize,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.black87),
              ),
            ),
            SizedBox(width: m.gap),
            // 記録の名前のカード（病院・服薬などはタップでメモ欄が開く）
            GestureDetector(
              onTap: onTap,
              child: Container(
                width: m.cardWidth,
                height: m.cardHeight,
                padding: EdgeInsets.symmetric(horizontal: m.cardHeight * 0.35),
                decoration: BoxDecoration(
                  color: entry.color,
                  borderRadius: BorderRadius.circular(m.cardHeight * 0.3),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          entry.label,
                          style: TextStyle(
                            fontSize: m.labelFontSize,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    // メモが書いてある記録には、右端に小さなメモの印を出す
                    if (onTap != null && hasNote)
                      Icon(
                        Icons.sticky_note_2_outlined,
                        color: Colors.white,
                        size: m.labelFontSize,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16, color: Colors.black54),
      ),
    );
  }
}