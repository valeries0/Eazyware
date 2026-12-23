import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'repository.dart';
import 'search.dart';

Future<void> showInventorySlip(
  BuildContext context,
  List<RecordMap> products,
  List<RecordMap> racks, {
  required bool english,
  required bool demo,
}) => _showSlip(context, products, racks, english, demo, null);

Future<void> showDispatchSlip(
  BuildContext context,
  RecordMap order,
  List<RecordMap> lines, {
  required bool english,
  required bool demo,
}) => _showSlip(context, lines, const [], english, demo, order);

List<RecordMap> countItems(
  List<RecordMap> products,
  List<RecordMap> racks,
  String query,
) {
  final byShelf = {for (final r in racks) r['code']: r};
  final rank = {for (final (i, r) in racks.indexed) r['code']: i};
  final key = query.searchKey;
  final result = products.where((p) {
    if (key.isEmpty) return true;
    final r = byShelf[p['shelf']];
    return [
      p['code'],
      p['name'],
      p['shelf'],
      r?['rowNote'],
      r?['note'],
    ].any((value) => (value ?? '').toString().searchKey.contains(key));
  }).toList();
  result.sort((a, b) {
    final shelf = (rank[a['shelf']] ?? -1).compareTo(rank[b['shelf']] ?? -1);
    if (shelf != 0) return shelf;
    for (final k in ['level', 'bin']) {
      final c = (a[k] as int? ?? 0).compareTo(b[k] as int? ?? 0);
      if (c != 0) return c;
    }
    return (a['code'] as String).compareTo(b['code']);
  });
  return result;
}

enum _Action { save, print, share }

Future<void> _showSlip(
  BuildContext context,
  List<RecordMap> source,
  List<RecordMap> racks,
  bool english,
  bool demo,
  RecordMap? order,
) async {
  final count = order == null;
  String t(String vi, String en) => english ? en : vi;
  String query = '';
  bool busy = false;
  String? error;
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => StatefulBuilder(
      builder: (ctx, update) {
        final items = count ? countItems(source, racks, query) : source;
        final valid = items.isNotEmpty && (count || order['done'] == 1);
        Future<void> export(_Action action) async {
          if (!valid || busy) return;
          FocusScope.of(ctx).unfocus();
          update(() {
            busy = true;
            error = null;
          });
          try {
            final now = DateTime.now();
            final name =
                'Eazyware-${demo ? "DEMO-" : ""}${count ? "stock-${now.millisecondsSinceEpoch}" : _ref(order)}.pdf';
            final bytes = await buildSlipPdf(
              items,
              order: order,
              english: english,
              demo: demo,
              at: now,
            );
            if (!ctx.mounted) return;
            switch (action) {
              case _Action.save:
                final saved = await FilePicker.saveFile(
                  fileName: name,
                  bytes: bytes,
                  mimeType: 'application/pdf',
                );
                if (saved != null && ctx.mounted && context.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(t('Đã lưu phiếu PDF', 'PDF saved'))),
                  );
                }
              case _Action.print:
                await Printing.layoutPdf(
                  onLayout: (_) => bytes,
                  format: PdfPageFormat.a4,
                  name: name,
                  dynamicLayout: false,
                );
              case _Action.share:
                final box = ctx.findRenderObject() as RenderBox;
                await Printing.sharePdf(
                  bytes: bytes,
                  filename: name,
                  bounds: box.localToGlobal(Offset.zero) & box.size,
                );
            }
          } catch (_) {
            error = t(
              'Không thể xuất phiếu. Hãy thử lại hoặc chọn cách khác.',
              'Export failed. Retry or choose another option.',
            );
          } finally {
            if (ctx.mounted) {
              update(() {
                busy = false;
              });
            }
          }
        }

        Widget option(_Action action, IconData icon, String label) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon),
          title: Text(label),
          onTap: busy || !valid ? null : () => export(action),
        );
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom + 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  count
                      ? t('Phiếu kiểm kho', 'Stock count sheet')
                      : '${t("Phiếu xuất hàng", "Dispatch slip")} · ${_ref(order)}',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (count)
                  TextField(
                    enabled: !busy,
                    decoration: InputDecoration(
                      labelText: t(
                        'Tên, SKU, kệ, loại hàng',
                        'Name, SKU, rack, category',
                      ),
                      hintText: t(
                        'Để trống để chọn tất cả',
                        'Leave blank for all',
                      ),
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (s) => update(() => query = s),
                  ),
                const SizedBox(height: 8),
                Text(
                  valid
                      ? '${demo ? "DEMO · " : ""}${items.length} SKU · PDF A4'
                      : t('Không có dữ liệu để xuất', 'Nothing to export'),
                ),
                if (busy) const LinearProgressIndicator(),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                  ),
                option(
                  _Action.save,
                  Icons.file_download_outlined,
                  t('Lưu PDF', 'Save PDF'),
                ),
                option(
                  _Action.share,
                  Icons.share_outlined,
                  t('Chia sẻ', 'Share'),
                ),
                option(
                  _Action.print,
                  Icons.print_outlined,
                  t('In phiếu', 'Print'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

String _ref(RecordMap order) => 'ORD-${order["id"].toString().padLeft(4, "0")}';
String _stamp(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}  ${two(d.hour)}:${two(d.minute)}';
}

Future<Uint8List> buildSlipPdf(
  List<RecordMap> items, {
  RecordMap? order,
  required bool english,
  required bool demo,
  required DateTime at,
}) async {
  if (items.isEmpty ||
      order != null &&
          (order['done'] != 1 ||
              items.any((p) => p['oid'] != order['id'] || p['got'] == null))) {
    throw StateError('No completed document');
  }
  String t(String vi, String en) => english ? en : vi;
  final count = order == null;
  final title = count
      ? t('PHIẾU KIỂM KHO', 'STOCK COUNT SHEET')
      : t('PHIẾU XUẤT HÀNG', 'DISPATCH SLIP');
  final date = order?['completedAt'] as int?;
  final stamp = date == null
      ? '${t("Ngày xuất phiếu", "Generated")}  ${_stamp(at)}'
      : '${t("Hoàn tất", "Completed")}  ${_stamp(DateTime.fromMillisecondsSinceEpoch(date))}';
  final data = <List<String>>[];
  int units = 0;
  for (final p in items) {
    final parts = (p['name'] as String).split(' / ');
    final name = parts.length == 2 ? t(parts.first, parts.last) : p['name'];
    final location = [
      p['shelf'],
      if (p['level'] != null || p['bin'] != null) ...[
        p['level'] ?? '?',
        p['bin'] ?? '?',
      ],
    ].join('-');
    final qty = (count ? p['stock'] : p['got']) as int;
    units += qty;
    data.add([
      p['code'],
      name,
      location,
      if (count) ...[
        '$qty',
        '',
        '',
      ] else ...[
        '${p["need"]}',
        '$qty',
        '${p["need"] - qty}',
      ],
    ]);
  }
  final regular = await rootBundle.load(
    'assets/slips/LiberationSans-Regular.ttf',
  );
  final bold = await rootBundle.load('assets/slips/LiberationSans-Bold.ttf');
  final reference = count ? '' : _ref(order);
  final summary =
      '${items.length} SKU    /    ${count ? t("Tổng tồn", "On hand") : t("Tổng thực xuất", "Total dispatched")}  $units';
  final labels = [
    'SKU',
    t('Sản phẩm', 'Product'),
    t('Vị trí', 'Location'),
    if (count) ...[
      t('Tồn', 'Stock'),
      t('Thực tế', 'Count'),
      t('Lệch', 'Diff.'),
    ] else ...[
      t('Đặt', 'Ordered'),
      t('Thực xuất', 'Sent'),
      t('Thiếu', 'Short'),
    ],
  ];
  final signatures = [
    t('Người lập phiếu', 'Prepared by'),
    count ? t('Người kiểm kho', 'Counted by') : t('Người nhận', 'Received by'),
  ];
  // Only send printable fields to the worker. Photos and DB handles stay out.
  return compute((_) async {
    final base = pw.Font.ttf(regular);
    final strong = pw.Font.ttf(bold);
    final pdf = pw.Document(
      title: title,
      author: 'Eazyware',
      theme: pw.ThemeData.withFont(base: base, bold: strong),
    );
    const green = PdfColor.fromInt(0xff006956);
    const navy = PdfColor.fromInt(0xff102a36);
    pw.Widget text(
      String s, {
      double size = 10,
      bool heavy = false,
      PdfColor color = navy,
    }) => pw.Text(
      s,
      style: pw.TextStyle(
        font: heavy ? strong : base,
        fontSize: size,
        color: color,
      ),
    );
    final rows = <pw.TableRow>[];
    void row(List<String> values, int i) {
      rows.add(
        pw.TableRow(
          repeat: i < 0,
          decoration: pw.BoxDecoration(
            color: i < 0
                ? green
                : i.isEven
                ? PdfColors.white
                : const PdfColor.fromInt(0xfff1f6f5),
          ),
          children: [
            for (final (j, value) in values.indexed)
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 7,
                ),
                alignment: j < 3
                    ? pw.Alignment.centerLeft
                    : pw.Alignment.center,
                child: text(
                  value,
                  size: 9,
                  heavy: i < 0 || j == 4,
                  color: i < 0 ? PdfColors.white : navy,
                ),
              ),
          ],
        ),
      );
    }

    row(labels, -1);
    for (final (i, values) in data.indexed) {
      // Split long identifiers without losing characters. Limit each row so
      // even one exceptionally long product can span several pages safely.
      const widths = [9, 20, 10, 9, 9, 9];
      final cells = [
        for (final (j, v) in values.indexed) _chunks(v, widths[j]),
      ];
      for (int k = 0; cells.any((c) => k < c.length); k++) {
        row([for (final c in cells) k < c.length ? c[k] : ''], i);
      }
    }
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        maxPages: rows.length + 3,
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                text(
                  demo ? 'EAZYWARE   /   DEMO' : 'EAZYWARE',
                  heavy: true,
                  color: green,
                ),
                text(stamp),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                text(title, size: 18, heavy: true),
                text(reference, size: 13, heavy: true),
              ],
            ),
            pw.SizedBox(height: 8),
            text(summary),
            pw.SizedBox(height: 12),
          ],
        ),
        footer: (ctx) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 10),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              text('Eazyware Management'),
              text('${ctx.pageNumber} / ${ctx.pagesCount}'),
            ],
          ),
        ),
        build: (_) => [
          pw.Table(
            border: pw.TableBorder.all(width: .45, color: PdfColors.grey400),
            columnWidths: {
              for (final (j, w) in [90, 176, 98, 54, 62, 51].indexed)
                j: pw.FlexColumnWidth(w.toDouble()),
            },
            children: rows,
          ),
          pw.Container(
            height: 84,
            padding: const pw.EdgeInsets.only(top: 16),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [for (final s in signatures) text(s, heavy: true)],
            ),
          ),
        ],
      ),
    );
    return pdf.save();
  }, null);
}

List<String> _chunks(String value, int width) {
  final trimmed = value.replaceAll(RegExp(r'\s+'), ' ');
  if (trimmed.isEmpty) return [''];
  final words = trimmed.replaceAllMapped(
    RegExp('\\S{$width}(?=\\S)', unicode: true),
    (m) => '${m[0]}\n',
  );
  final chars = words.runes.toList();
  final result = <String>[];
  while (chars.isNotEmpty) {
    final n = width * 12;
    result.add(String.fromCharCodes(chars.take(n)));
    if (chars.length <= n) break;
    chars.removeRange(0, n);
  }
  return result;
}
