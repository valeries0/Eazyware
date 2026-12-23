import 'package:material_ui/material_ui.dart';

import 'repository.dart';
import 'style.dart';

enum DemandPeriod { week, month, year }

class DemandWindow {
  final DemandPeriod period;
  final DateTime start, end;
  DemandWindow._(this.period, this.start, this.end);
  factory DemandWindow(DemandPeriod period, DateTime anchor, [int shift = 0]) {
    final d = anchor.toLocal();
    DateTime boundary(int delta) => switch (period) {
      DemandPeriod.week => DateTime(
        d.year,
        d.month,
        d.day - d.weekday + 1 + delta * 7,
      ),
      DemandPeriod.month => DateTime(d.year, d.month + delta),
      DemandPeriod.year => DateTime(d.year + delta),
    };
    return DemandWindow._(period, boundary(shift), boundary(shift + 1));
  }
  List<int> get args => [
    start.millisecondsSinceEpoch,
    end.millisecondsSinceEpoch,
  ];
  String get label => switch (period) {
    DemandPeriod.week =>
      '${_day(start)} – ${_day(DateTime(end.year, end.month, end.day - 1))}',
    DemandPeriod.month => '${_two(start.month)}/${start.year}',
    DemandPeriod.year => start.year.toString(),
  };
  Future<List<RecordMap>> ranking(Repository repo, {bool frequency = false}) =>
      repo.db.rawQuery('''
 SELECT l.code,p.name,p.shelf,p.stock,COUNT(*) frequency,SUM(l.need) requested,
 SUM(l.got) picked,SUM(l.need-l.got) missing
 FROM orders o JOIN lines l ON o.id=l.oid JOIN products p ON p.code=l.code
 WHERE o.done=1 AND o.completedAt>=? AND o.completedAt<?
 GROUP BY l.code ORDER BY ${frequency ? 'frequency DESC,requested' : 'requested DESC,frequency'} DESC,l.code
 ''', args);
  Future<List<RecordMap>> history(Repository repo, String code) =>
      repo.db.rawQuery(
        '''
 SELECT o.id,o.completedAt,l.shelf,l.need,l.got,l.reason
 FROM orders o JOIN lines l ON o.id=l.oid
 WHERE o.done=1 AND o.completedAt>=? AND o.completedAt<? AND l.code=?
 ORDER BY o.completedAt DESC,o.id DESC
 ''',
        [...args, code],
      );
  Future<List<RecordMap>> events(Repository repo) => repo.db.rawQuery('''
 SELECT e.*,o.done FROM pick_events e JOIN orders o ON o.id=e.oid
 WHERE e.at>=? AND e.at<? ORDER BY e.at DESC,e.id DESC
 ''', args);
}

String _two(int v) => v.toString().padLeft(2, '0');
String _day(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';
String _stamp(int time) {
  final d = DateTime.fromMillisecondsSinceEpoch(time);
  return '${_day(d)} · ${_two(d.hour)}:${_two(d.minute)}';
}

String _ref(int id) => 'ORD-${id.toString().padLeft(4, '0')}';

class DemandPage extends StatefulWidget {
  const DemandPage({
    super.key,
    required this.repo,
    required this.english,
    required this.threshold,
    required this.demo,
  });
  final Repository repo;
  final bool english, demo;
  final int threshold;
  @override
  State<DemandPage> createState() => _DemandPageState();
}

class _DemandPageState extends State<DemandPage> {
  DemandPeriod period = DemandPeriod.week;
  DateTime? anchor;
  bool frequency = false, log = false, urgentOnly = false;
  String t(String vi, String en) => widget.english ? en : vi;
  late DemandWindow window;
  late Future<List<RecordMap>> source;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    window = DemandWindow(period, anchor ?? DateTime.now());
    source = log
        ? window.events(widget.repo)
        : window.ranking(widget.repo, frequency: frequency);
  }

  void change(VoidCallback update) => setState(() {
    update();
    load();
  });
  bool get current => window.end.isAfter(DateTime.now());

  void move(int steps) => change(() {
    anchor = DemandWindow(period, window.start, steps).start;
  });

  Future<void> selectPeriod() async {
    final now = DateTime.now();
    final first = DateTime(1900);
    var year = window.start.year;
    var day = anchor ?? now;
    final selected = await showDialog<DateTime>(
      context: context,
      builder: (dialog) {
        void pick(DateTime date) => Navigator.pop(dialog, date);
        return Dialog(
          insetPadding: const EdgeInsets.all(12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          child: SizedBox(
            width: 340,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: heading(switch (period) {
                      DemandPeriod.week => t(
                        'Chọn ngày trong tuần',
                        'Choose a day in the week',
                      ),
                      DemandPeriod.month => t('Chọn tháng', 'Choose month'),
                      DemandPeriod.year => t('Chọn năm', 'Choose year'),
                    }, size: 17),
                  ),
                  switch (period) {
                    DemandPeriod.week => StatefulBuilder(
                      builder: (_, update) => Column(
                        children: [
                          CalendarDatePicker(
                            firstDate: first,
                            lastDate: now,
                            initialDate: day,
                            onDateChanged: (date) => update(() => day = date),
                          ),
                          Text(DemandWindow(period, day).label),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: () => pick(day),
                            child: Text(t('Chọn tuần', 'Select week')),
                          ),
                        ],
                      ),
                    ),
                    DemandPeriod.year => SizedBox(
                      height: 240,
                      child: YearPicker(
                        firstDate: first,
                        lastDate: now,
                        selectedDate: window.start,
                        onChanged: pick,
                      ),
                    ),
                    DemandPeriod.month => StatefulBuilder(
                      builder: (_, update) => Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                tooltip: t('Năm trước', 'Previous year'),
                                onPressed: year > first.year
                                    ? () => update(() => year--)
                                    : null,
                                icon: const Icon(Icons.chevron_left),
                              ),
                              heading('$year', size: 16),
                              IconButton(
                                tooltip: t('Năm sau', 'Next year'),
                                onPressed: year < now.year
                                    ? () => update(() => year++)
                                    : null,
                                icon: const Icon(Icons.chevron_right),
                              ),
                            ],
                          ),
                          for (var i = 1; i <= 12; i += 3)
                            Row(
                              children: [
                                for (var m = i; m < i + 3; m++)
                                  Expanded(
                                    child: TextButton(
                                      key: ValueKey('month-$m'),
                                      style: TextButton.styleFrom(
                                        minimumSize: const Size(0, 48),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                        backgroundColor:
                                            year == window.start.year &&
                                                m == window.start.month
                                            ? Theme.of(dialog)
                                                  .colorScheme
                                                  .primaryContainer
                                            : null,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                      onPressed:
                                          year == now.year && m > now.month
                                          ? null
                                          : () => pick(DateTime(year, m)),
                                      child: Text(
                                        t(
                                          'Th ${_two(m)}',
                                          const [
                                            'Jan',
                                            'Feb',
                                            'Mar',
                                            'Apr',
                                            'May',
                                            'Jun',
                                            'Jul',
                                            'Aug',
                                            'Sep',
                                            'Oct',
                                            'Nov',
                                            'Dec',
                                          ][m - 1],
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  },
                  TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: Text(t('Hủy', 'Cancel')),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (selected != null && mounted) change(() => anchor = selected);
  }

  bool urgent(RecordMap r) => r['stock'] <= widget.threshold;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(t('Thống kê', 'Analytics')),
      actions: [
        if (widget.demo)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: badge('Demo', alert: true),
          ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: FutureBuilder<List<RecordMap>>(
            future: source,
            builder: (context, snapshot) {
              final rows = snapshot.connectionState == ConnectionState.done
                  ? snapshot.data ?? <RecordMap>[]
                  : <RecordMap>[];
              final visible = !log && urgentOnly
                  ? rows.where(urgent).toList()
                  : rows;
              final controls = stack([
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: false,
                      label: Text(t('Nhu cầu', 'Demand')),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text(t('Nhật ký lấy', 'Pick log')),
                    ),
                  ],
                  selected: {log},
                  onSelectionChanged: (s) => change(() => log = s.first),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    for (final p in DemandPeriod.values)
                      ChoiceChip(
                        showCheckmark: false,
                        selected: p == period,
                        label: Text(
                          [
                            t('Tuần', 'Week'),
                            t('Tháng', 'Month'),
                            t('Năm', 'Year'),
                          ][p.index],
                        ),
                        onSelected: (_) => change(() {
                          period = p;
                          anchor = null;
                        }),
                      ),
                  ],
                ),
                Row(
                  children: [
                    IconButton(
                      tooltip: t('Kỳ trước', 'Previous period'),
                      onPressed: window.start.isAfter(DateTime(1900))
                          ? () => move(-1)
                          : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Tooltip(
                        message: t('Chọn kỳ', 'Choose period'),
                        child: TextButton.icon(
                          onPressed: selectPeriod,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            minimumSize: const Size(0, 48),
                          ),
                          icon: const Icon(
                            Icons.calendar_month_outlined,
                            size: 20,
                          ),
                          label: Text(
                            window.label,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: t('Kỳ sau', 'Next period'),
                      onPressed: current ? null : () => move(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                if (!current)
                  TextButton(
                    onPressed: () => change(() => anchor = null),
                    child: Text(t('Về kỳ hiện tại', 'Current period')),
                  ),
                if (snapshot.connectionState != ConnectionState.done)
                  const LinearProgressIndicator()
                else if (snapshot.hasError)
                  OutlinedButton(
                    onPressed: () => setState(load),
                    child: Text(
                      t(
                        'Không đọc được dữ liệu · Thử lại',
                        'Cannot read data · Retry',
                      ),
                    ),
                  )
                else ...[
                  if (log)
                    Text(
                      t(
                        'Theo thời điểm thao tác. Bao gồm đơn đang lấy và đơn hủy.',
                        'By action time. Includes active and cancelled orders.',
                      ),
                    )
                  else ...[
                    if (visible.isNotEmpty) summary(visible),
                    Text(
                      t(
                        'Chỉ tính đơn đã chốt có ngày hoàn tất trong kỳ. Tồn kho là số hiện tại.',
                        'Only orders completed and dated within this period. Stock is current.',
                      ),
                    ),
                    if (rows.isNotEmpty) ...[
                      heading(t('Xếp hạng sản phẩm', 'Product ranking')),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final byCount in [false, true])
                            ChoiceChip(
                              showCheckmark: false,
                              label: Text(
                                byCount
                                    ? t('Số đơn', 'Orders')
                                    : t('Lượng đặt', 'Units ordered'),
                              ),
                              selected: frequency == byCount,
                              onSelected: (_) =>
                                  change(() => frequency = byCount),
                            ),
                          FilterChip(
                            label: Text(
                              "${t('Tồn thấp', 'Low stock')} ≤ ${widget.threshold}",
                            ),
                            selected: urgentOnly,
                            onSelected: (b) => setState(() => urgentOnly = b),
                          ),
                        ],
                      ),
                    ],
                  ],
                  if (visible.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        rows.isEmpty
                            ? t(
                                'Kỳ này chưa có dữ liệu',
                                'No records for this period',
                              )
                            : t(
                                'Không có mặt hàng tồn thấp',
                                'No low-stock items',
                              ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ], gap: 8);
              final ready =
                  snapshot.connectionState == ConnectionState.done &&
                  !snapshot.hasError;
              return ListView.builder(
                key: ValueKey((log, period, window.start)),
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                itemCount: 1 + (ready ? visible.length : 0),
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: i == 0
                      ? controls
                      : log
                      ? event(visible[i - 1])
                      : product(visible[i - 1], i, visible.first),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
  Widget summary(List<RecordMap> rows) {
    int total(String k) => rows.fold(0, (n, r) => n + (r[k] as int));
    return panel(
      stack([
        heading('${rows.length} SKU', color: mint),
        Wrap(
          spacing: 22,
          runSpacing: 10,
          children: [
            for (final (key, label) in [
              ('requested', t('Đặt', 'Ordered')),
              ('picked', t('Đã lấy', 'Picked')),
              ('missing', t('Thiếu', 'Short')),
            ])
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label),
                  heading(
                    '${total(key)}',
                    size: 24,
                    color: key == 'missing' && total(key) > 0
                        ? amber
                        : Colors.white,
                  ),
                ],
              ),
          ],
        ),
        Text(
          "${rows.where(urgent).length} ${t('SKU cần kiểm tra bổ sung', 'SKUs to review for restocking')}",
        ),
      ]),
      dark: true,
    );
  }

  Widget product(RecordMap p, int rank, RecordMap first) {
    final metric = frequency ? 'frequency' : 'requested';
    final parts = (p['name'] as String).split(' / ');
    final name = parts.length == 2 && widget.english ? parts.last : parts.first;
    return panel(
      InkWell(
        onTap: () => details(p),
        child: stack([
          Row(
            children: [
              Text('#$rank  '),
              Expanded(child: heading(name, size: 17)),
              const Icon(Icons.chevron_right),
            ],
          ),
          Text("${p['code']} · ${p['shelf']}"),
          LinearProgressIndicator(
            value: p[metric] / first[metric],
            borderRadius: BorderRadius.circular(8),
            minHeight: 7,
          ),
          Text(
            "${p['requested']} ${t('đã đặt', 'ordered')} · ${p['frequency']} ${t('đơn', 'orders')}",
          ),
          Text(
            "${t('Đã lấy', 'Picked')} ${p['picked']} · ${t('Thiếu', 'Short')} ${p['missing']}",
          ),
          Wrap(
            children: [
              badge(
                "${t('Tồn', 'Stock')} ${p['stock']}${urgent(p) ? t(' · Cần bổ sung', ' · Restock') : ''}",
                bad: p['stock'] == 0,
                alert: urgent(p),
              ),
            ],
          ),
        ], gap: 7),
      ),
    );
  }

  void details(RecordMap p) {
    final history = window.history(widget.repo, p['code']);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (c) => FractionallySizedBox(
        heightFactor: .75,
        child: FutureBuilder<List<RecordMap>>(
          future: history,
          builder: (_, s) {
            if (s.hasError) {
              return Center(
                child: Text(t('Không đọc được dữ liệu', 'Cannot read data')),
              );
            }
            if (!s.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: s.data!.length + 1,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (_, i) {
                if (i == 0) return heading("${p['code']} · ${window.label}");
                final r = s.data![i - 1];
                return stack([
                  heading(_ref(r['id']), size: 16),
                  Text("${_stamp(r['completedAt'])} · ${r['shelf']}"),
                  Text(
                    "${t('Đặt', 'Ordered')} ${r['need']} · ${t('Lấy', 'Picked')} ${r['got']} · ${t('Thiếu', 'Short')} ${r['need'] - r['got']}",
                  ),
                  if ((r['reason'] ?? '') != '') Text(r['reason']),
                ], gap: 5);
              },
            );
          },
        ),
      ),
    );
  }

  Widget event(RecordMap e) {
    final status = [
      t('Đang lấy', 'Active'),
      t('Đã chốt', 'Completed'),
      t('Đã hủy', 'Cancelled'),
    ][e['done']];
    final label = switch (e['kind']) {
      'pick' => t('Lấy hàng', 'Pick'),
      'revise' => t('Sửa số lượng', 'Revision'),
      'finish' => t('Chốt đơn', 'Complete'),
      'cancel' => t('Hủy đơn', 'Cancel'),
      _ => e['kind'].toString(),
    };
    return panel(
      stack([
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            heading(_ref(e['oid']), size: 16),
            badge(status, bad: e['done'] == 2, alert: e['done'] == 0),
          ],
        ),
        Text(_stamp(e['at'])),
        Text(
          [
            label,
            e['code'],
            if (e['qty'] != null)
              e['previousQty'] == null
                  ? "${e['qty']}"
                  : "${e['previousQty']} → ${e['qty']}",
          ].whereType<String>().join(' · '),
        ),
        if ((e['reason'] ?? '') != '') Text(e['reason']),
      ], gap: 7),
    );
  }
}
