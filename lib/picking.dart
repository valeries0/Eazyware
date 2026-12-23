part of 'main.dart';

extension _Picking on _EazywareState {
  Future<String?> readQR(BuildContext ctx) =>
      Navigator.of(ctx)
          .push<String>(MaterialPageRoute(builder: (_) => Scanner(english)));
  void adjust(int n) => update(() => amount.text = n.toString());
  Widget picking(BuildContext ctx) {
    final status = selected['done'];
    final p = editing ?? lines.where((l) => l['got'] == null).firstOrNull;
    if (status != 0 || p == null) return summary(ctx, status);
    final limit = math.min<int>(p['stock'], p['need']);
    final n = number(amount.text);
    final entered = shelf.text.trim().toUpperCase();
    final ok = entered == p['shelf'];
    final wrong = entered.isNotEmpty && !ok;
    final short = n >= 0 && n < p['need'];
    final count = lines.where((l) => l['got'] != null).length;
    final index = lines.indexOf(p);
    final address = [
      p['shelf'],
      if (p['level'] != null && p['bin'] != null)
        for (final k in ['level', 'bin']) p[k].toString().padLeft(2, '0'),
    ].join('-');
    final reasons = [
      t('Hết hàng', 'Not enough stock'),
      t('Hư hỏng', 'Damaged'),
      t('Khác', 'Other'),
    ];
    final can =
        ok && n >= 0 && n <= limit && (!short || reason.text.trim().isNotEmpty);
    Future<void> scan() async {
      final code = await readQR(ctx);
      if (!mounted || code == null) return;
      update(() => shelf.text = code);
      final match = code.trim().toUpperCase() == p['shelf'];
      if (prefs['haptic'] != 'off') {
        if (match) {
          HapticFeedback.lightImpact();
        } else {
          HapticFeedback.heavyImpact();
        }
      }
      if (prefs['sound'] != 'off') {
        SystemSound.play(match ? SystemSoundType.click : SystemSoundType.alert);
      }
    }

    return Column(
      children: [
        Expanded(
          child: flow([
            Row(
              children: [
                Expanded(
                  child: LinearProgressIndicator(
                    value: count / lines.length,
                    minHeight: 7,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(width: 12),
                heading('$count/${lines.length}'),
              ],
            ),
            panel(
              stack([
                Row(
                  children: [
                    const Icon(Icons.location_on, color: mint),
                    Expanded(
                      child: heading(address, size: 22, color: Colors.white),
                    ),
                    IconButton(
                      tooltip: t('Xem kho 3D', 'View 3D'),
                      onPressed: () => locate(
                        ctx,
                        p,
                        from: index > 0 ? lines[index - 1]['shelf'] : null,
                      ),
                      icon: const Icon(Icons.view_in_ar, color: mint),
                    ),
                  ],
                ),
                if (!ok && p['level'] != null)
                  RackPreview(product: p, english: english, products: products),
                heading(name(p), color: Colors.white),
                Text(p['code']),
                Row(
                  children: [
                    for (final (label, value) in [
                      (t('Cần', 'Need'), p['need']),
                      (t('Tồn', 'Stock'), p['stock']),
                      (
                        t('Thiếu', 'Short'),
                        math.max(
                          0,
                          p['need'] - (n >= 0 && n <= limit ? n : limit),
                        ),
                      ),
                    ])
                      Expanded(
                        child: Column(
                          children: [
                            Text(label),
                            heading('$value', color: mint, size: 24),
                          ],
                        ),
                      ),
                  ],
                ),
              ]),
              dark: true,
            ),
            if (wrong)
              badge(
                "${t('Sai kệ', 'Wrong shelf')} · $entered · ${t('Cần quét', 'Scan')} ${p['shelf']}",
                bad: true,
              ),
            if (!ok)
              action(
                t('Quét mã kệ', 'Scan shelf'),
                Icons.qr_code_scanner,
                scan,
              ),
            TextField(
              key: const ValueKey('shelf-code'),
              controller: shelf,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => update(() {}),
              decoration: InputDecoration(
                labelText: t('Nhập mã kệ', 'Enter shelf code'),
                prefixIcon: ok
                    ? const Icon(Icons.check_circle, color: Colors.green)
                    : null,
                suffixIcon: IconButton(
                  tooltip: t('Quét QR', 'Scan QR'),
                  onPressed: scan,
                  icon: const Icon(Icons.qr_code_scanner),
                ),
              ),
            ),
            if (ok) ...[
              Row(
                children: [
                  IconButton(
                    onPressed: n > 0 ? () => adjust(n - 1) : null,
                    icon: const Icon(Icons.remove),
                  ),
                  Expanded(
                    child: TextField(
                      key: const ValueKey('collected'),
                      controller: amount,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => update(() {}),
                      decoration: InputDecoration(
                        labelText: "${t('Số lấy', 'Picked')} (0–$limit)",
                        errorText:
                            amount.text.isNotEmpty && (n < 0 || n > limit)
                            ? t('Số không hợp lệ', 'Invalid quantity')
                            : null,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: n < limit
                        ? () => adjust(math.max(0, n) + 1)
                        : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              OutlinedButton(
                onPressed: () => adjust(limit),
                child: Text(t('Lấy tối đa', 'Pick maximum')),
              ),
              if (short) ...[
                heading(t('Lý do lấy thiếu', 'Reason for shortage')),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final r in reasons)
                      ChoiceChip(
                        label: Text(r),
                        selected: quickReason == r,
                        onSelected: (_) => update(() {
                          quickReason = r;
                          reason.text = r == reasons.last ? '' : r;
                        }),
                      ),
                  ],
                ),
                TextField(
                  controller: reason,
                  onChanged: (_) => update(() => quickReason = reasons.last),
                  decoration: InputDecoration(labelText: t('Lý do', 'Reason')),
                ),
              ],
            ],
            heading(t('Lộ trình lấy', 'Pick route')),
            for (final l in lines) line(l, 0),
          ], id: "$order-${p['code']}-${editing != null}"),
        ),
        dock(
          action(
            t('Xác nhận dòng', 'Confirm line'),
            Icons.check,
            can
                ? () => run(() async {
                    FocusManager.instance.primaryFocus?.unfocus();
                    await repo.pick(
                      order!,
                      p['code'],
                      entered,
                      n,
                      reason.text,
                      revise: editing != null,
                    );
                    await refresh();
                    await detail(order!);
                  })
                : null,
          ),
        ),
      ],
    );
  }

  Widget line(RecordMap l, int status) {
    final got = l['got'];
    return panel(
      stack([
        Row(
          children: [
            ProductArt(avatar: l['avatar'], code: l['code'], size: 40),
            const SizedBox(width: 8),
            Expanded(child: heading("${l['code']} · ${name(l)}", size: 16)),
            if (status == 0 && got != null)
              IconButton(
                tooltip: t('Sửa dòng', 'Edit line'),
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => update(() {
                  clearPick();
                  editing = l;
                  shelf.text = l['shelf'];
                  amount.text = '$got';
                  reason.text = l['reason'] ?? '';
                }),
              ),
          ],
        ),
        Text(
          "${l['shelf']}   ·   ${t('Cần', 'Requested')} ${l['need']}   ·   ${t('Lấy', 'Picked')} ${got ?? '—'}",
        ),
        if (got != null) ...[
          if (l['need'] > got)
            badge(
              "${t('Thiếu', 'Missing')} ${l['need'] - got} · ${l['reason']}",
              alert: true,
            ),
          if (status != 2)
            Text(
              "${status == 1 ? t('Tồn', 'Stock') : t('Dự kiến', 'Projected stock')} ${l['stock']} → ${l['stock'] - got}",
            ),
        ],
      ], gap: 6),
    );
  }

  Widget summary(BuildContext ctx, int status) {
    final need = lines.fold<int>(0, (n, l) => n + (l['need'] as int));
    final got = lines.fold<int>(0, (n, l) => n + ((l['got'] ?? 0) as int));
    return Column(
      children: [
        Expanded(
          child: flow([
            panel(
              stack([
                heading(
                  [
                    t('Kiểm tra đơn', 'Review order'),
                    t('Đã hoàn tất', 'Order completed'),
                    t('Đã hủy', 'Cancelled'),
                  ][status],
                  color: mint,
                ),
                if (status != 2)
                  heading(
                    "${t('Đã lấy', 'Picked')} $got / $need   ·   ${t('Thiếu', 'Missing')} ${need - got}",
                    color: Colors.white,
                    size: 24,
                  ),
                Text("${t('Tạo', 'Created')} · ${date(selected['createdAt'])}"),
                if (status == 1)
                  Text(
                    "${t('Hoàn tất', 'Completed')} · ${date(selected['completedAt'])}",
                  ),
              ]),
              dark: true,
            ),
            for (final l in lines) line(l, status),
          ], id: 'summary-$status'),
        ),
        if (status == 1)
          dock(
            action(
              t('Xuất phiếu xuất hàng', 'Export dispatch slip'),
              Icons.picture_as_pdf_outlined,
              () => showDispatchSlip(
                ctx,
                selected,
                lines,
                english: english,
                demo: demo,
              ),
            ),
          ),
        if (status == 0)
          dock(
            action(
              t('Hoàn tất và trừ kho', 'Complete and deduct stock'),
              Icons.done_all,
              () => run(() async {
                await repo.finish(order!);
                await refresh();
              }),
            ),
          ),
      ],
    );
  }
}
