part of 'main.dart';

enum _OrderSort { route, name, stock, shelf }

extension _Orders on _EazywareState {
  String name(RecordMap p) {
    final names = (p['name'] as String).split(' / ');
    return names.length == 2 ? (english ? names.last : names.first) : p['name'];
  }

  String date(dynamic ms) {
    if (ms == null) return '—';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} · ${two(d.hour)}:${two(d.minute)}';
  }

  Widget search(String hint) => TextField(
    onChanged: (v) => update(() => query = v.searchKey),
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.search),
      hintText: hint,
    ),
  );
  Widget history() {
    final states = [
      t('Đang lấy', 'Active'),
      t('Đã xong', 'Completed'),
      t('Đã hủy', 'Cancelled'),
    ];
    final found = orders.where(
      (o) =>
          (filter == 0 || o['done'] == filter - 1) &&
          ref(o['id']).searchKey.contains(query),
    );
    return Column(
      children: [
        Expanded(
          child: flow([
            search(t('Tìm mã đơn hàng', 'Search order ID')),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: 6,
                children: [
                  for (final (i, label) in [
                    t('Tất cả', 'All'),
                    ...states,
                  ].indexed)
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text(label),
                      selected: i == filter,
                      onSelected: (_) => update(() => filter = i),
                    ),
                ],
              ),
            ),
            if (found.isEmpty)
              Center(
                child: Text(t('Chưa có đơn phù hợp', 'No matching orders')),
              ),
            for (final o in found)
              panel(
                ListTile(
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: heading(ref(o['id']), size: 17),
                  subtitle: Text(
                    "${date(o['createdAt'])}\n${o['picked']}/${o['total']} SKU · ${o['units']} ${t('sản phẩm', 'units')}",
                  ),
                  trailing: badge(states[o['done']], bad: o['done'] == 2),
                  onTap: () => run(() => detail(o['id'])),
                ),
                pad: 2,
              ),
          ]),
        ),
        dock(
          action(
            active
                ? t('Tiếp tục lấy hàng', 'Resume picking')
                : t('Tạo đơn mới', 'New order'),
            active ? Icons.play_arrow : Icons.add,
            start,
          ),
        ),
      ],
    );
  }

  int number(String? s) => int.tryParse(s?.trim() ?? '', radix: 10) ?? -1;
  Widget create() {
    final notes = {
      for (final r in racks)
        r['code']: "${r['rowNote']} ${r['note']}".searchKey,
    };
    final found = products
        .where(
          (p) =>
              [
                'name',
                'code',
                'shelf',
              ].any((k) => p[k].toString().searchKey.contains(query)) ||
              (notes[p['shelf']] ?? '').contains(query),
        )
        .toList();
    final positions = {for (final (i, r) in racks.indexed) r['code']: i};
    int location(RecordMap a, RecordMap b) {
      final c = (positions[a['shelf']] ?? -1).compareTo(
        positions[b['shelf']] ?? -1,
      );
      if (c != 0) return c;
      for (final k in ['level', 'bin']) {
        final n = ((a[k] ?? 0) as int).compareTo(b[k] ?? 0);
        if (n != 0) return n;
      }
      return 0;
    }

    if (orderSort != _OrderSort.route) {
      found.sort((a, b) {
        final cmp = switch (orderSort) {
          _OrderSort.stock => (a['stock'] as int).compareTo(b['stock']),
          _OrderSort.shelf => location(a, b),
          _OrderSort.name => name(
            a,
          ).toLowerCase().compareTo(name(b).toLowerCase()),
          _OrderSort.route => 0,
        };
        return cmp != 0 ? cmp : (a['code'] as String).compareTo(b['code']);
      });
    }
    final labels = [
      t('Thứ tự lấy', 'Pick sequence'),
      t('Tên A–Z', 'Name A–Z'),
      t('Tồn thấp trước', 'Lowest stock first'),
      t('Vị trí', 'Location'),
    ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: search(
                  t(
                    'Tìm SKU, tên, kệ, loại hàng',
                    'Search SKU, name, rack, category',
                  ),
                ),
              ),
              PopupMenuButton<_OrderSort>(
                icon: const Icon(Icons.sort_rounded),
                tooltip: t('Sắp xếp', 'Sort'),
                initialValue: orderSort,
                itemBuilder: (_) => [
                  for (final s in _OrderSort.values)
                    PopupMenuItem(value: s, child: Text(labels[s.index])),
                ],
                onSelected: (s) => update(() => orderSort = s),
              ),
            ],
          ),
        ),
        Expanded(
          child: found.isEmpty
              ? Center(child: Text(t('Không tìm thấy', 'No results')))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  key: ValueKey(orderSort),
                  itemCount: found.length,
                  itemBuilder: (ctx, i) {
                    final p = found[i];
                    final String code = p['code'];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: panel(
                        Row(
                          children: [
                            ProductArt(
                              avatar: p['avatar'],
                              code: code,
                              size: 44,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: stack([
                                heading(code, size: 16),
                                Text(name(p)),
                                Text(
                                  [
                                    p['shelf'],
                                    if (p['level'] != null && p['bin'] != null)
                                      for (final key in ['level', 'bin'])
                                        p[key].toString().padLeft(2, '0'),
                                  ].join('-'),
                                  style: Theme.of(ctx).textTheme.bodySmall,
                                ),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: badge(
                                    "${t('Tồn', 'Stock')} ${p['stock']}",
                                    alert: p['stock'] <= threshold,
                                    bad: p['stock'] == 0,
                                  ),
                                ),
                              ], gap: 3),
                            ),
                            QtyEntry(
                              key: ValueKey(code),
                              code: code,
                              value: cart[code] ?? '',
                              changed: (v) => update(() {
                                if (v.isEmpty || v == '0') {
                                  cart.remove(code);
                                } else {
                                  cart[code] = v;
                                }
                              }),
                            ),
                          ],
                        ),
                        pad: 10,
                      ),
                    );
                  },
                ),
        ),
        dock(
          action(
            "${t('Xem lộ trình', 'View route')} · ${cart.length} SKU",
            Icons.route_outlined,
            cart.isEmpty
                ? null
                : () {
                    if (cart.values.any(
                      (v) => number(v) < 1 || !valid(number(v)),
                    )) {
                      warn(
                        t(
                          'Số lượng phải từ 1 đến 999999',
                          'Quantity must be 1–999999',
                        ),
                      );
                      return;
                    }
                    if (manualRoute.length != cart.length ||
                        !cart.keys.toSet().containsAll(manualRoute)) {
                      manualRoute.clear();
                    }
                    go(Screen.preview);
                  },
          ),
        ),
      ],
    );
  }

  Widget preview() {
    final selected = {
      for (final p in products)
        if (cart.containsKey(p['code'])) p['code'] as String: p,
    };
    final grouped = <String, List<RecordMap>>{};
    for (final code in manualRoute.isEmpty ? selected.keys : manualRoute) {
      final p = selected[code]!;
      (grouped[p['shelf']] ??= []).add(p);
    }
    final stops = grouped.keys.toList();
    final values = cart.map((k, v) => MapEntry(k, number(v)));
    void move<T>(List<T> list, int from, int to) {
      if (from == to) return;
      update(() {
        list.insert(to, list.removeAt(from));
        manualRoute
          ..clear()
          ..addAll([
            for (final rack in stops)
              for (final p in grouped[rack]!) p['code'] as String,
          ]);
      });
    }

    Widget handle(int index, String id, String label) =>
        ReorderableDragStartListener(
          key: ValueKey(id),
          index: index,
          child: Semantics(
            label: label,
            child: const SizedBox.square(
              dimension: 44,
              child: Icon(Icons.drag_handle),
            ),
          ),
        );
    Widget item(BuildContext ctx, List<RecordMap> lines, int i) {
      final p = lines[i];
      final String code = p['code'];
      final short = values[code]! - (p['stock'] as int);
      return Padding(
        key: ValueKey(code),
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            ProductArt(avatar: p['avatar'], code: code, size: 36),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name(p)),
                  Text(
                    "$code  ×${values[code]}",
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  if (short > 0)
                    badge("${t('Thiếu', 'Short')} $short", alert: true),
                ],
              ),
            ),
            if (lines.length > 1)
              handle(
                i,
                'sku-$code',
                "${t('Kéo sản phẩm', 'Drag product')} $code",
              ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                panel(
                  heading(
                    "${stops.length} ${t('kệ', 'racks')}  ·  ${cart.length} SKU  ·  ${values.values.reduce((a, b) => a + b)} ${t('sản phẩm', 'units')}",
                    color: mint,
                  ),
                  dark: true,
                ),
                if (cart.length > 1)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            t(
                              'Kéo tay nắm để đổi thứ tự kệ hoặc mặt hàng trong kệ.',
                              'Drag the handles to reorder racks or items within a rack.',
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: t(
                            'Khôi phục thứ tự ưu tiên',
                            'Restore priority order',
                          ),
                          onPressed: manualRoute.isEmpty
                              ? null
                              : () => update(manualRoute.clear),
                          icon: const Icon(Icons.restart_alt),
                        ),
                      ],
                    ),
                  )
                else
                  const SizedBox(height: 8),
              ],
            ),
            buildDefaultDragHandles: false,
            onReorderItem: (a, b) => move(stops, a, b),
            itemCount: stops.length,
            itemBuilder: (ctx, i) {
              final rack = stops[i];
              final lines = grouped[rack]!;
              return Padding(
                key: ValueKey(rack),
                padding: const EdgeInsets.only(bottom: 8),
                child: panel(
                  Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: heading('${i + 1}.  $rack', size: 18),
                          ),
                          if (stops.length > 1)
                            handle(
                              i,
                              'rack-$rack',
                              "${t('Kéo kệ', 'Drag rack')} $rack",
                            ),
                        ],
                      ),
                      const Divider(height: 8),
                      if (lines.length == 1)
                        item(ctx, lines, 0)
                      else
                        ReorderableListView.builder(
                          primary: false,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: EdgeInsets.zero,
                          buildDefaultDragHandles: false,
                          itemCount: lines.length,
                          onReorderItem: (a, b) => move(lines, a, b),
                          itemBuilder: (ctx, j) => item(ctx, lines, j),
                        ),
                    ],
                  ),
                  pad: 10,
                ),
              );
            },
          ),
        ),
        dock(
          action(
            t('Bắt đầu lấy', 'Start picking'),
            Icons.play_arrow,
            () => run(() async {
              final id = await repo.create(
                values,
                route: manualRoute.isEmpty ? null : manualRoute.toList(),
              );
              await refresh();
              await detail(id);
              filter = 0;
            }),
          ),
        ),
      ],
    );
  }

  Future<void> cancelOrder(BuildContext ctx) async {
    final ok = await showModalBottomSheet<bool>(
      context: ctx,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (c) => SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: stack([
          heading("${t('Hủy đơn', 'Cancel order')} ${ref(order!)}?"),
          Text(t('Tồn kho sẽ không thay đổi.', 'Stock will not change.')),
          OutlinedButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(
              t('Xác nhận hủy', 'Confirm cancellation'),
              style: TextStyle(color: Theme.of(c).colorScheme.error),
            ),
          ),
          action(
            t('Tiếp tục lấy hàng', 'Keep picking'),
            Icons.play_arrow,
            () => Navigator.pop(c, false),
          ),
        ]),
      ),
    );
    if (ok == true && mounted) {
      await run(() async {
        await repo.cancel(order!);
        await refresh();
        editing = null;
        filter = 0;
        if (mounted) go(Screen.orders);
      });
    }
  }
}

class QtyEntry extends StatefulWidget {
  const QtyEntry({
    super.key,
    required this.code,
    required this.value,
    required this.changed,
  });
  final String code, value;
  final ValueChanged<String> changed;
  @override
  State<QtyEntry> createState() => _QtyEntryState();
}

class _QtyEntryState extends State<QtyEntry> {
  late final input = TextEditingController(text: widget.value);
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void add(int delta) {
    final n = ((int.tryParse(input.text) ?? 0) + delta).clamp(0, 999999);
    input.text = n == 0 ? '' : n.toString();
    widget.changed(input.text);
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: () => add(-1),
        icon: const Icon(Icons.remove),
      ),
      SizedBox(
        width: 54,
        child: TextField(
          key: ValueKey('qty-${widget.code}'),
          controller: input,
          onChanged: widget.changed,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          decoration: const InputDecoration(
            contentPadding: EdgeInsets.symmetric(vertical: 10),
            hintText: '0',
          ),
        ),
      ),
      IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: () => add(1),
        icon: const Icon(Icons.add),
      ),
    ],
  );
}
