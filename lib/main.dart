import 'dart:math' as math;
import 'dart:typed_data' show BytesBuilder;

import 'package:file_picker/file_picker.dart' show FilePicker;

import 'slips.dart';
import 'backup.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:sqflite/sqflite.dart';

import 'repository.dart';
import 'search.dart';
import 'demand.dart';
import 'sample_store.dart';
import 'racks_page.dart';
import 'brand.dart';
import 'inventory.dart';
import 'warehouse.dart';
import 'style.dart';
part 'home.dart';
part 'transfer.dart';
part 'orders.dart';
part 'picking.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Eazyware());
}

class Eazyware extends StatefulWidget {
  const Eazyware({super.key, this.repository, this.demoFactory});
  final DatabaseFactory? demoFactory;
  final Repository? repository;
  @override
  State<Eazyware> createState() => _EazywareState();
}

enum Screen {
  home,
  inventory,
  orders,
  warehouse,
  settings,
  create,
  preview,
  detail,
}

class _EazywareState extends State<Eazyware> {
  late Repository repo, primary;
  Repository? sandbox;
  bool get demo => sandbox != null && identical(repo, sandbox);
  List<RecordMap> racks = [];
  List<RecordMap> weekly = [];

  final messenger = GlobalKey<ScaffoldMessengerState>();
  List<RecordMap> products = [], orders = [], lines = [];
  Map<String, String> prefs = {};
  Screen page = Screen.home;
  bool busy = false, ready = false, failed = false;
  int? order;
  RecordMap? editing;
  _OrderSort orderSort = _OrderSort.route;
  final manualRoute = <String>[];
  final cart = <String, String>{};
  final shelf = TextEditingController(),
      amount = TextEditingController(),
      reason = TextEditingController();
  String query = '';
  bool get english => prefs['language'] == 'en';
  String t(String vi, String en) => english ? en : vi;
  bool get active => orders.any((o) => o['done'] == 0);
  bool get nested => page.index >= 5;
  @override
  void dispose() {
    for (final c in [shelf, amount, reason]) {
      c.dispose();
    }
    sandbox?.db.close();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      repo =
          widget.repository ??
          await Repository.open(databaseFactory, 'eazyware.db');
      primary = repo;
      await refresh();
      if (widget.repository == null) {
        await Future<void>.delayed(const Duration(milliseconds: 650));
      }
      if (active) {
        await detail(current!['id']);
      }
      if (mounted) {
        setState(() {
          ready = true;
          failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> refresh() async {
    final nextPrefs = await repo.prefs();
    final nextProducts = await repo.all();
    final nextOrders = await repo.orders();
    final nextRacks = await repo.racks();
    final nextWeekly = await DemandWindow(
      DemandPeriod.week,
      DateTime.now(),
    ).ranking(repo);
    prefs = nextPrefs;
    products = nextProducts;
    orders = nextOrders;
    racks = nextRacks;
    weekly = nextWeekly;
  }

  void clearPick() {
    quickReason = null;
    shelf.clear();
    amount.clear();
    reason.clear();
  }

  Future<void> detail(int id) async {
    lines = await repo.lines(id);
    editing = null;
    order = id;
    clearPick();
    page = Screen.detail;
  }

  void go(Screen next) {
    FocusManager.instance.primaryFocus?.unfocus();
    messenger.currentState?.clearSnackBars();
    setState(() {
      query = '';
      page = next;
    });
  }

  void back() {
    if (editing != null) {
      update(() {
        editing = null;
        clearPick();
      });
      return;
    }
    go(page == Screen.preview ? Screen.create : Screen.orders);
  }

  void warn(String message) => messenger.currentState
    ?..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(message)));
  String error(Object e) => switch (e) {
    Fault.invalid => t(
      'Điền đủ thông tin và nhập số nguyên từ 0 đến 999999.',
      'Fill all fields and enter integers from 0 to 999999.',
    ),
    Fault.duplicate => t('Mã sản phẩm đã tồn tại', 'Duplicate product code'),
    Fault.active => t(
      'Hoàn tất đơn đang lấy trước khi thay đổi',
      'Finish the active order first',
    ),
    Fault.shelf => t(
      'Sai kệ. Hãy kiểm tra lại mã.',
      'Wrong shelf. Check the code.',
    ),
    Fault.amount => t(
      'Số lấy phải từ 0 đến mức cho phép',
      'Enter a quantity from zero to the allowed limit',
    ),
    Fault.reason => t(
      'Vui lòng ghi lý do lấy thiếu',
      'Enter a reason for the shortage',
    ),
    _ => t('Không thể cập nhật. Hãy thử lại.', 'Update failed. Please retry.'),
  };
  Future<void> run(Future<void> Function() job) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await job();
    } catch (e) {
      if (mounted) warn(error(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  int filter = 0;
  String? quickReason;
  RecordMap? get current => orders.where((o) => o['done'] == 0).firstOrNull;
  RecordMap get selected => orders.firstWhere((o) => o['id'] == order);
  int get threshold => int.tryParse(prefs['threshold'] ?? '') ?? 5;
  void update(VoidCallback change) {
    if (mounted) setState(change);
  }

  Future<void> reload() async {
    await refresh();
    update(() {});
  }

  void change(String key, String value) => run(() async {
    await repo.pref(key, value);
    prefs = await repo.prefs();
  });
  String ref(int id) => 'ORD-${id.toString().padLeft(4, "0")}';
  void locate(BuildContext ctx, RecordMap? item, {String? from, String? rack}) {
    Navigator.of(ctx).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(t('Kho 3D', '3D warehouse'))),
          body: SafeArea(
            child: Warehouse(
              products: products,
              english: english,
              target: item,
              racks: racks,
              initialRack: rack,
              previousShelf: from,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> switchStore(BuildContext ctx) async {
    final enter = !demo;
    if (enter || nested) {
      final ok = await showDialog<bool>(
        context: ctx,
        builder: (c) => AlertDialog(
          title: Text(
            enter
                ? t('Mở kho demo?', 'Open demo warehouse?')
                : t('Thoát kho demo?', 'Leave demo?'),
          ),
          content: Text(
            enter
                ? t(
                    'Kho demo lưu riêng dữ liệu và cài đặt. Sau khi khởi động lại, mở demo tại đây để tiếp tục.',
                    'Demo data and preferences are saved separately. Reopen the demo here after restarting to continue.',
                  )
                : t(
                    'Các dòng đã xác nhận được lưu trong kho demo. Thông tin đang nhập sẽ bị bỏ.',
                    'Confirmed lines remain in the demo. Unsaved input will be discarded.',
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(t('Quay lại', 'Back')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(
                enter ? t('Mở demo', 'Open demo') : t('Thoát', 'Exit'),
              ),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    await run(() async {
      if (enter && sandbox == null) {
        final temp = await Repository.open(
          widget.demoFactory ?? databaseFactory,
          widget.demoFactory == null
              ? 'eazyware-demo.db'
              : inMemoryDatabasePath,
          isolated: true,
        );
        try {
          await seedDemo(temp, initialPrefs: prefs);
        } catch (_) {
          await temp.db.close();
          rethrow;
        }
        sandbox = temp;
      }
      final previous = repo;
      repo = enter ? sandbox! : primary;
      try {
        await refresh();
      } catch (_) {
        repo = previous;
        rethrow;
      }
      if (!mounted) return;
      resetOrderState();
      if (enter && active) {
        await detail(current!['id']);
      } else {
        go(Screen.home);
      }
    });
  }

  void manageRacks(BuildContext ctx) {
    Navigator.of(ctx).push(
      MaterialPageRoute<void>(
        builder: (_) => RacksPage(
          repo: repo,
          english: english,
          refresh: reload,
          locate: (code) => locate(ctx, null, rack: code),
        ),
      ),
    );
  }

  void reports(BuildContext ctx) {
    Navigator.of(ctx).push(
      MaterialPageRoute<void>(
        builder: (_) => DemandPage(
          repo: repo,
          english: english,
          threshold: threshold,
          demo: demo,
        ),
      ),
    );
  }

  void resetOrderState() {
    editing = null;
    order = null;
    lines = [];
    cart.clear();
    manualRoute.clear();
    orderSort = _OrderSort.route;
    query = '';
    filter = 0;
    clearPick();
  }

  void start() {
    if (active) {
      run(() => detail(current!['id']));
      return;
    }
    resetOrderState();
    go(Screen.create);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Eazyware',
    scaffoldMessengerKey: messenger,
    theme: theme(Brightness.light),
    darkTheme: theme(Brightness.dark),
    themeMode: prefs['theme'] == 'dark' ? ThemeMode.dark : ThemeMode.light,
    locale: Locale(english ? 'en' : 'vi'),
    supportedLocales: const [Locale('vi'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Builder(
      builder: (ctx) {
        if (!ready) {
          return failed
              ? Scaffold(
                  body: Center(
                    child: TextButton(
                      onPressed: load,
                      child: const Text('Lỗi dữ liệu · Thử lại / Retry'),
                    ),
                  ),
                )
              : const BrandSplash();
        }
        final titles = [
          t('Tổng quan', 'Home'),
          t('Kho hàng', 'Inventory'),
          t('Đơn hàng', 'Orders'),
          t('Kho 3D', '3D map'),
          t('Cài đặt', 'Settings'),
          t('Tạo đơn', 'New order'),
          t('Lộ trình lấy', 'Pick route'),
          order == null ? '' : ref(order!),
        ];
        final icons = [
          Icons.dashboard_outlined,
          Icons.inventory_2_outlined,
          Icons.assignment_outlined,
          Icons.view_in_ar_outlined,
          Icons.tune,
        ];
        final full = page == Screen.inventory || page == Screen.warehouse;
        return PopScope(
          canPop: !nested && !busy,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && !busy && nested) back();
          },
          child: AbsorbPointer(
            absorbing: busy,
            child: Scaffold(
              appBar: full
                  ? null
                  : AppBar(
                      leading: nested
                          ? BackButton(onPressed: back)
                          : const Center(child: BrandMark(size: 32)),
                      titleSpacing: 2,
                      title: Text(titles[page.index]),
                      actions: [
                        if (page == Screen.detail && selected['done'] == 0)
                          IconButton(
                            tooltip: t('Hủy đơn', 'Cancel order'),
                            onPressed: () => cancelOrder(ctx),
                            icon: const Icon(Icons.cancel_outlined),
                          ),
                        if (page == Screen.home || page == Screen.orders)
                          IconButton(
                            tooltip: t('Thống kê', 'Analytics'),
                            onPressed: () => reports(ctx),
                            icon: const Icon(Icons.insights_rounded),
                          ),
                        if (page == Screen.home)
                          IconButton(
                            tooltip: t('Cảnh báo tồn kho', 'Stock alerts'),
                            onPressed: () => alerts(ctx),
                            icon: const Icon(Icons.notifications_none_rounded),
                          ),
                      ],
                    ),
              bottomNavigationBar: nested
                  ? null
                  : NavigationBar(
                      height: 70,
                      selectedIndex: page.index,
                      onDestinationSelected: (i) => go(Screen.values[i]),
                      destinations: [
                        for (int i = 0; i < 5; i++)
                          NavigationDestination(
                            icon: Icon(icons[i]),
                            label: titles[i],
                          ),
                      ],
                    ),
              body: SafeArea(
                child: Column(
                  children: [
                    if (demo)
                      Material(
                        color: mint,
                        child: Row(
                          children: [
                            const SizedBox(width: 14),
                            const Icon(
                              Icons.science_outlined,
                              color: navy,
                              size: 19,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                t('Kho demo', 'Demo warehouse'),
                                style: const TextStyle(
                                  color: navy,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => switchStore(ctx),
                              child: Text(
                                t('Thoát demo', 'Exit demo'),
                                style: const TextStyle(color: navy),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (busy) const LinearProgressIndicator(),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: full ? double.infinity : 740,
                          ),
                          child: KeyedSubtree(
                            key: ValueKey(page),
                            child: switch (page) {
                              Screen.home => dashboard(ctx),
                              Screen.inventory => Inventory(
                                exportStock: () => showInventorySlip(
                                  ctx,
                                  products,
                                  racks,
                                  english: english,
                                  demo: demo,
                                ),
                                racks: racks,
                                manageRacks: () => manageRacks(ctx),
                                products: products,
                                repo: repo,
                                english: english,
                                threshold: threshold,
                                refresh: reload,
                                locate: (p) => locate(ctx, p),
                              ),
                              Screen.orders => history(),
                              Screen.settings => settings(ctx),
                              Screen.warehouse => Warehouse(
                                manageRacks: () => manageRacks(ctx),
                                racks: racks,
                                products: products,
                                english: english,
                              ),
                              Screen.create => create(),
                              Screen.preview => preview(),
                              Screen.detail => picking(ctx),
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

class Scanner extends StatefulWidget {
  final bool english;
  const Scanner(this.english, {super.key});
  @override
  State<Scanner> createState() => _ScannerState();
}

class _ScannerState extends State<Scanner> {
  bool returned = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.english ? 'Scan shelf QR' : 'Quét QR trên kệ'),
    ),
    body: SafeArea(
      child: MobileScanner(
        errorBuilder: (context, error) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              widget.english
                  ? 'Camera unavailable. Enable access in Settings or go back to enter the code.'
                  : 'Không dùng được camera. Cấp quyền trong Cài đặt hoặc quay lại để nhập mã kệ.',
            ),
          ),
        ),
        onDetect: (capture) {
          for (final b in capture.barcodes) {
            if (!returned &&
                b.format == BarcodeFormat.qrCode &&
                b.rawValue != null &&
                context.mounted &&
                ModalRoute.of(context)?.isCurrent == true) {
              returned = true;
              Navigator.pop(context, b.rawValue);
            }
          }
        },
      ),
    ),
  );
}
