part of 'main.dart';

extension _Dashboard on _EazywareState {
  List<RecordMap> get low =>
      products.where((p) => p['stock'] <= threshold).toList()
        ..sort((a, b) => a['stock'].compareTo(b['stock']));
  void alerts(BuildContext ctx) {
    showModalBottomSheet<void>(
      context: ctx,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => flow([
        heading(t('Cảnh báo tồn kho', 'Stock alerts')),
        if (low.isEmpty) Text(t('Không có cảnh báo', 'No alerts')),
        for (final p in low) stockLine(ctx, p, modal: true),
      ]),
    );
  }

  Widget stockLine(BuildContext ctx, RecordMap p, {bool modal = false}) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: ProductArt(avatar: p['avatar'], code: p['code'], size: 46),
        title: Text(name(p)),
        subtitle: Text("${p['code']} · ${p['shelf']}"),
        trailing: stockBadge(
          p['stock'],
          threshold,
          p['stock'] == 0
              ? t('Hết', 'Out')
              : p['stock'] <= threshold
              ? t('Sắp hết', 'Low')
              : t('Tồn', 'Stock'),
        ),
        onTap: () {
          if (modal) Navigator.pop(ctx);
          locate(ctx, p);
        },
      );
  Widget metric(int value, String label, IconData icon, {bool alert = false}) =>
      Expanded(
        child: panel(
          Row(
            children: [
              Icon(
                icon,
                size: 26,
                color: alert ? amber : const Color(0xff008f75),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [heading('$value', size: 24), Text(label)],
                ),
              ),
            ],
          ),
          pad: 12,
        ),
      );
  Widget shortcut(String text, IconData icon, VoidCallback tap) => Expanded(
    child: InkWell(
      onTap: tap,
      child: panel(
        Column(
          children: [
            Icon(icon, color: const Color(0xff008f75), size: 30),
            const SizedBox(height: 6),
            Text(text, textAlign: TextAlign.center),
          ],
        ),
        pad: 10,
      ),
    ),
  );
  Widget dashboard(BuildContext ctx) {
    final o = current;
    return flow([
      panel(
        stack([
          Text(
            o == null
                ? t('KHO HÀNG', 'WAREHOUSE')
                : t('Đơn hàng đang lấy', 'Active order'),
            style: const TextStyle(color: mint, fontWeight: FontWeight.w700),
          ),
          heading(o == null ? 'Eazyware' : ref(o['id']), size: 29),
          if (o != null)
            Row(
              children: [
                Expanded(
                  child: LinearProgressIndicator(
                    borderRadius: BorderRadius.circular(8),
                    minHeight: 8,
                    color: mint,
                    backgroundColor: Colors.white24,
                    value: o['picked'] / o['total'],
                  ),
                ),
                const SizedBox(width: 14),
                Text("${o['picked']}/${o['total']}"),
              ],
            )
          else
            Text(
              "${products.fold<int>(0, (n, p) => n + (p['stock'] as int))} ${t('sản phẩm trong kho', 'units in stock')}",
            ),
          action(
            active
                ? t('Tiếp tục lấy hàng', 'Resume picking')
                : t('Tạo đơn mới', 'New order'),
            active ? Icons.play_arrow_rounded : Icons.add,
            start,
            light: true,
          ),
        ]),
        dark: true,
        pad: 20,
      ),
      Row(
        spacing: 8,
        children: [
          metric(
            products.length,
            t('Sản phẩm', 'Products'),
            Icons.inventory_2_outlined,
          ),
          metric(
            products.map((p) => p['shelf']).toSet().length,
            t('Kệ có SKU', 'Used racks'),
            Icons.shelves,
          ),
        ],
      ),
      Row(
        spacing: 8,
        children: [
          metric(
            orders.where((o) => o['done'] == 1).length,
            t('Đã xong', 'Completed'),
            Icons.check_circle_outline,
          ),
          metric(
            low.where((p) => p['stock'] > 0).length,
            t('Sắp hết', 'Low stock'),
            Icons.warning_amber_rounded,
            alert: true,
          ),
        ],
      ),
      panel(
        InkWell(
          onTap: () => reports(ctx),
          child: stack([
            Row(
              children: [
                const Icon(Icons.insights_rounded, color: Color(0xff008f75)),
                const SizedBox(width: 8),
                Expanded(
                  child: heading(t('Nhu cầu tuần này', 'Demand this week')),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
            if (weekly.isEmpty)
              Text(
                t(
                  'Chưa có đơn hoàn tất trong tuần.',
                  'No orders completed this week.',
                ),
              ),
            for (final item in weekly.take(3))
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name(item),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  badge("${item['requested']} ${t('đặt', 'ordered')}"),
                  const SizedBox(width: 6),
                  badge(
                    "${t('Tồn', 'Stock')} ${item['stock']}",
                    alert: item['stock'] <= threshold,
                    bad: item['stock'] == 0,
                  ),
                ],
              ),
            action(
              t('Thống kê và nhật ký', 'Reports and activity'),
              Icons.bar_chart,
              () => reports(ctx),
            ),
          ]),
        ),
      ),
      heading(t('Thao tác nhanh', 'Quick actions')),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          shortcut(t('Quét mã', 'Scan QR'), Icons.qr_code_scanner, () async {
            final code = await readQR(ctx);
            if (code == null || !ctx.mounted) return;
            final matches = products.where(
              (p) => p['shelf'] == code.trim().toUpperCase(),
            );
            if (matches.isEmpty) {
              warn(
                t(
                  'Không tìm thấy sản phẩm trên kệ',
                  'No products on this rack',
                ),
              );
              return;
            }
            showModalBottomSheet<void>(
              context: ctx,
              useSafeArea: true,
              showDragHandle: true,
              builder: (_) => flow([
                heading(matches.first['shelf']),
                for (final p in matches) stockLine(ctx, p, modal: true),
              ]),
            );
          }),
          shortcut(
            t('Đơn', 'Orders list'),
            Icons.assignment_outlined,
            () => go(Screen.orders),
          ),
          shortcut(
            t('Xem kho', 'View 3D'),
            Icons.view_in_ar,
            () => go(Screen.warehouse),
          ),
        ],
      ),
      OutlinedButton.icon(
        onPressed: () => manageRacks(ctx),
        icon: const Icon(Icons.shelves),
        label: Text(t('Quản lý dãy và kệ', 'Manage rows and racks')),
      ),
      if (low.isNotEmpty)
        panel(
          stack([
            heading(t('Cảnh báo tồn kho', 'Stock alerts')),
            for (final p in low.take(3)) stockLine(ctx, p),
          ], gap: 2),
        ),
    ]);
  }

  Widget settings(BuildContext ctx) => flow([
    panel(
      stack([
        heading(t('Ngôn ngữ', 'Language')),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'vi', label: Text('Tiếng Việt')),
            ButtonSegment(value: 'en', label: Text('English')),
          ],
          selected: {english ? 'en' : 'vi'},
          onSelectionChanged: (s) => change('language', s.first),
        ),
      ]),
    ),
    panel(
      SwitchListTile(
        secondary: const Icon(Icons.dark_mode_outlined),
        title: Text(t('Giao diện tối', 'Dark mode')),
        value: prefs['theme'] == 'dark',
        onChanged: (v) => change('theme', v ? 'dark' : 'light'),
      ),
      pad: 4,
    ),
    panel(
      stack([
        heading(t('Phản hồi khi quét', 'Scan feedback')),
        for (final k in ['haptic', 'sound'])
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              k == 'sound' ? t('Âm thanh', 'Sound') : t('Rung', 'Vibration'),
            ),
            value: prefs[k] != 'off',
            onChanged: (v) => change(k, v ? 'on' : 'off'),
          ),
      ]),
    ),
    panel(
      stack([
        heading(t('Ngưỡng sắp hết', 'Low stock threshold')),
        Text(
          t(
            'Cảnh báo khi tồn kho từ 1 đến ngưỡng này.',
            'Flag stock between 1 and this limit.',
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              onPressed: threshold <= 1
                  ? null
                  : () => change('threshold', '${threshold - 1}'),
              icon: const Icon(Icons.remove),
            ),
            heading('$threshold'),
            IconButton(
              onPressed: () => change('threshold', '${threshold + 1}'),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
      ]),
    ),
    if (!demo)
      action(
        t('Khám phá kho demo', 'Explore demo warehouse'),
        Icons.science_outlined,
        () => switchStore(ctx),
      ),
    backupPanel(ctx),
    const Center(child: Text('Eazyware 2.4.0')),
  ]);
}
