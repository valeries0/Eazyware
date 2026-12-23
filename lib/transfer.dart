part of 'main.dart';

extension _Transfer on _EazywareState {
  Widget backupPanel(BuildContext ctx) => panel(
    stack([
      heading(
        demo
            ? t('Dữ liệu kho demo', 'Demo warehouse data')
            : t('Dữ liệu kho chính', 'Main warehouse data'),
      ),
      if (demo)
        Text(
          t(
            'Chỉ nhập và xuất tệp demo. Kho chính không bị thay đổi. Tệp không mã hóa.',
            'Only demo files can be transferred here. Your main warehouse is unchanged. Files are unencrypted.',
          ),
        )
      else
        Text(
          t(
            'Chuyển hàng hóa, hình ảnh, kệ, lịch sử đơn và cài đặt sang máy khác. Tệp không mã hóa. Chỉ chia sẻ với người tin cậy.',
            'Transfer stock, images, racks, order history and settings to another device. Files are unencrypted. Share only with trusted people.',
          ),
        ),
      OutlinedButton.icon(
        onPressed: () => transfer(ctx, importing: false),
        icon: const Icon(Icons.file_upload_outlined),
        label: Text(t('Xuất bản sao lưu', 'Export backup')),
      ),
      OutlinedButton.icon(
        onPressed: () => transfer(ctx, importing: true),
        icon: const Icon(Icons.file_download_outlined),
        label: Text(t('Nhập bản sao lưu', 'Import backup')),
      ),
      if (demo)
        TextButton.icon(
          onPressed: () => resetDemo(ctx),
          icon: const Icon(Icons.restart_alt),
          label: Text(t('Tạo lại dữ liệu mẫu', 'Reset demo data')),
        ),
    ]),
  );

  Future<void> resetDemo(BuildContext ctx) async {
    if (!demo) return;
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: Text(t('Tạo lại kho demo?', 'Reset demo warehouse?')),
        content: Text(
          t(
            'Thay toàn bộ sản phẩm, kệ và đơn demo bằng bộ mẫu ban đầu. Các thay đổi và đơn đang lấy trong demo sẽ mất. Cài đặt được giữ lại.',
            'Replace all demo products, racks and orders with fresh samples. Your changes and any active demo order will be lost. Preferences are kept.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(t('Hủy', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(t('Tạo lại', 'Reset')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted || !demo) return;
    await run(() async {
      final temp = await Repository.open(
        widget.demoFactory ?? databaseFactory,
        inMemoryDatabasePath,
        isolated: true,
      );
      try {
        await seedDemo(temp, initialPrefs: prefs);
        final sample = await WarehouseBackup.parse(
          await WarehouseBackup.export(temp, demo: true),
        );
        await sample.restore(repo, destinationDemo: true);
      } finally {
        await temp.db.close();
      }
      await refresh();
      if (!mounted) return;
      resetOrderState();
      go(Screen.home);
    });
  }

  Future<void> transfer(
    BuildContext ctx, {
    required bool importing,
  }) => run(() async {
    final target = repo;
    final isDemo = demo;
    try {
      if (!importing) {
        final bytes = await WarehouseBackup.export(target, demo: isDemo);
        if (!ctx.mounted) return;
        final saved = await FilePicker.saveFile(
          fileName:
              'Eazyware-${isDemo ? "DEMO-" : ""}${DateTime.now().millisecondsSinceEpoch}.json',
          mimeType: 'application/json',
          bytes: bytes,
        );
        if (saved != null && mounted) {
          warn(t('Đã xuất bản sao lưu', 'Backup exported'));
        }
        return;
      }

      final files = await FilePicker.pickFiles();
      if (files.isEmpty || !ctx.mounted) return;
      final file = files.single;
      if ((await file.length() ?? 0) > maxBackupSize) {
        throw BackupIssue.tooLarge;
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in file.readAsByteStream()) {
        if (builder.length + chunk.length > maxBackupSize) {
          throw BackupIssue.tooLarge;
        }
        builder.add(chunk);
      }
      final backup = await WarehouseBackup.parse(builder.takeBytes());
      if (!ctx.mounted) return;
      if (backup.demo != isDemo) {
        warn(
          isDemo
              ? t('Chỉ nhận bản sao lưu kho demo.', 'Choose a demo backup.')
              : t(
                  'Hãy mở kho demo để nhập tệp này.',
                  'Open the demo warehouse to import this file.',
                ),
        );
        return;
      }
      final ok = await showDialog<bool>(
        context: ctx,
        builder: (c) => AlertDialog(
          scrollable: true,
          title: Text(
            isDemo
                ? t('Thay thế kho demo?', 'Replace demo warehouse?')
                : t('Thay thế kho chính?', 'Replace main warehouse?'),
          ),
          content: stack([
            Text(
              "${t('Bản sao ngày', 'Backup from')} ${date(backup.created.millisecondsSinceEpoch)}",
            ),
            Text(
              "${backup.products} SKU · ${backup.racks} ${t('kệ', 'racks')} · ${backup.orders} ${t('đơn', 'orders')}",
            ),
            if (backup.active)
              Text(t('Có đơn cần lấy tiếp.', 'Includes an active order.')),
            if (isDemo)
              Text(
                t(
                  'Chỉ dữ liệu và cài đặt demo sẽ bị thay thế. Kho chính không thay đổi.',
                  'Only demo data and settings will be replaced. Your main warehouse is unchanged.',
                ),
              )
            else
              Text(
                t(
                  'Toàn bộ dữ liệu và cài đặt hiện tại sẽ bị thay thế. Hãy xuất bản sao lưu trước nếu muốn giữ lại.',
                  'This replaces all current data and preferences. Export a backup first to keep a copy.',
                ),
              ),
            if (active)
              Text(
                t(
                  'Đơn đang lấy trên máy này cũng sẽ bị thay thế.',
                  'Your current active order will also be replaced.',
                ),
                style: TextStyle(color: Theme.of(c).colorScheme.error),
              ),
          ]),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(t('Hủy', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(t('Thay thế', 'Replace')),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      await backup.restore(target, destinationDemo: isDemo);
    } catch (e) {
      if (!mounted) return;
      warn(
        e == BackupIssue.tooLarge
            ? t(
                'Bản sao vượt giới hạn 64 MiB.',
                'Backup exceeds the 64 MiB limit.',
              )
            : importing
            ? t(
                'Không thể nhập. Kiểm tra tệp sao lưu Eazyware. Kho hiện tại vẫn được giữ.',
                'Could not import this Eazyware backup. Current data is unchanged.',
              )
            : t(
                'Không thể xuất. Kiểm tra nơi lưu tệp.',
                'Export failed. Check the destination.',
              ),
      );
      return;
    }
    // The transaction has already committed. Do not report a rollback if
    // refreshing the UI fails.
    try {
      await refresh();
      if (!mounted) return;
      resetOrderState();
      if (active) {
        await detail(current!['id']);
      } else {
        go(Screen.home);
      }
      if (mounted) warn(t('Đã nhập dữ liệu kho', 'Warehouse imported'));
    } catch (_) {
      update(() {
        ready = false;
        failed = true;
        page = Screen.home;
      });
    }
  });
}
