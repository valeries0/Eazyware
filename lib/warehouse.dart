import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'repository.dart';
import 'search.dart';

part 'warehouse_scene.dart';

const _mint = Color(0xff75ffd2);
const _ink = Color(0xff102a36);
const _white = Colors.white;

String _address(RecordMap p) {
  final level = p['level'], bin = p['bin'];
  if (level == null || bin == null) return p['shelf'];
  return "${p['shelf']}-${level.toString().padLeft(2, '0')}-${bin.toString().padLeft(2, '0')}";
}

class Warehouse extends StatefulWidget {
  const Warehouse({
    super.key,
    required this.products,
    required this.english,
    this.target,
    this.previousShelf,
    this.racks = const [],
    this.initialRack,
    this.manageRacks,
  });
  final List<RecordMap> products;
  final bool english;
  final RecordMap? target;
  final VoidCallback? manageRacks;
  final String? previousShelf, initialRack;
  final List<RecordMap> racks;
  @override
  State<Warehouse> createState() => _WarehouseState();
}

class _WarehouseState extends State<Warehouse> {
  String t(String vi, String en) => widget.english ? en : vi;
  RecordMap? selection;
  String? rack;
  double yaw = .18, pitch = .93, zoom = 1, baseZoom = 1;
  Offset pan = Offset.zero;
  bool close = false;
  final hits = <String, Path>{};
  late RackLayout layout;
  Map<String, Offset> get _racks => layout.positions;
  double get maxZoom => math.max(4, math.max(layout.width, layout.depth) / 10);
  void _loadLayout() {
    layout = RackLayout(
      widget.racks.isEmpty ? _defaultRacks : widget.racks,
      widget.products,
    );
  }

  void _initialSelection() {
    _select(widget.target);
    if (widget.target == null && widget.initialRack != null) {
      rack = widget.initialRack;
      selection = widget.products.where((p) => p['shelf'] == rack).firstOrNull;
      _reset(false);
    }
  }

  @override
  void initState() {
    super.initState();
    _loadLayout();
    _initialSelection();
  }

  @override
  void didUpdateWidget(Warehouse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.racks != widget.racks ||
        oldWidget.products != widget.products) {
      _loadLayout();
      if (widget.target == null && rack != null) {
        final matches = widget.products.where((p) => p['shelf'] == rack);
        selection =
            matches.where((p) => p['code'] == selection?['code']).firstOrNull ??
            matches.firstOrNull;
        if (!_racks.containsKey(rack)) _select(null);
      }
    }
    if (oldWidget.target != widget.target ||
        oldWidget.initialRack != widget.initialRack) {
      _initialSelection();
    }
  }

  void _select(RecordMap? p) {
    selection = p;
    rack = p?['shelf'];
    _reset(false);
  }

  void _reset(bool focus) {
    close = focus;
    zoom = 1;
    pan = Offset.zero;
    yaw = focus ? 0 : (_racks[rack]?.dx ?? 9).clamp(-10, 10) * .02;
    pitch = focus ? .15 : .93;
  }

  void _openRack(String shelf) {
    if (widget.target != null) {
      if (shelf == rack) setState(() => _reset(true));
      return;
    }
    final items = widget.products.where((p) => p['shelf'] == shelf).toList();
    setState(() {
      if (shelf != rack) {
        selection = items.firstOrNull;
        rack = shelf;
      }
      _reset(true);
    });
    if (items.length > 1) _search(shelf);
  }

  Future<void> _search([String? shelf]) async {
    String q = '';
    final result = await showModalBottomSheet<RecordMap>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          final shelves = shelf == null
              ? _racks.keys
                    .where((s) => '$s ${layout.notes[s]}'.searchKey.contains(q))
                    .map<RecordMap>((s) => {'shelf': s})
              : <RecordMap>[];
          final entries = [
            ...widget.products.where(
              (p) =>
                  (shelf == null || shelf == p['shelf']) &&
                  "${p['code']} ${p['name']} ${_address(p)} ${layout.notes[p['shelf']] ?? ''}"
                      .searchKey
                      .contains(q),
            ),
            ...shelves,
          ];
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: FractionallySizedBox(
              heightFactor: .85,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: TextField(
                      autofocus: shelf == null,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText:
                            shelf ??
                            t(
                              "Tìm mã, tên, kệ, ghi chú",
                              "Search SKU, rack, note",
                            ),
                      ),
                      onChanged: (s) => update(() => q = s.searchKey),
                    ),
                  ),
                  if (entries.isEmpty)
                    Text(t("Không có kết quả", "No matches")),
                  Expanded(
                    child: ListView.builder(
                      itemCount: entries.length,
                      itemBuilder: (ctx, i) {
                        final p = entries[i];
                        return ListTile(
                          leading: Icon(
                            p['code'] == null
                                ? Icons.shelves
                                : Icons.inventory_2_outlined,
                          ),
                          title: Text(p['name'] ?? p['shelf']),
                          subtitle: Text(
                            [
                              if (p['code'] != null)
                                "${p['code']} · ${_address(p)}",
                              if ((layout.notes[p['shelf']] ?? '').isNotEmpty)
                                layout.notes[p['shelf']]!,
                            ].join(' · '),
                          ),
                          onTap: () => Navigator.pop(ctx, p),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _select(result);
        if (result['code'] == null) {
          selection = widget.products
              .where((p) => p["shelf"] == rack)
              .firstOrNull;
          _reset(true);
        } else if (shelf != null) {
          _reset(true);
        }
      });
    }
  }

  Widget icon(String vi, String en, IconData icon, VoidCallback onTap) =>
      IconButton(
        tooltip: t(vi, en),
        style: IconButton.styleFrom(
          backgroundColor: _ink,
          foregroundColor: _white,
        ),
        icon: Icon(icon),
        onPressed: onTap,
      );
  @override
  Widget build(BuildContext context) {
    final p = selection;
    final known = _racks.containsKey(rack);
    final prior = _racks.containsKey(widget.previousShelf)
        ? widget.previousShelf
        : null;
    final status = !known
        ? t('Kệ ngoài sơ đồ', 'Rack outside map')
        : p == null
        ? t('Kệ trống', 'Empty rack')
        : p['level'] == null || p['bin'] == null
        ? t('Chưa có tầng và ô', 'Level and bin unknown')
        : "${t('Tầng', 'Level')} ${p['level']} · ${t('Ô', 'Bin')} ${p['bin']}";
    final height = MediaQuery.sizeOf(context).height;
    final names = (p?['name'] as String?)?.split(' / ');
    final displayName = names?.length == 2
        ? (widget.english ? names!.last : names!.first)
        : p?['name'];
    return ColoredBox(
      color: _ink,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: _white),
        child: Column(
          children: [
            if (widget.target == null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Text(
                      t("Kho 3D", "3D map"),
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () => _search(),
                        style: TextButton.styleFrom(
                          backgroundColor: Colors.white12,
                          foregroundColor: _white,
                        ),
                        icon: const Icon(Icons.search),
                        label: Text(
                          t("Tìm mã, tên, kệ", "Find SKU, rack"),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    if (widget.manageRacks != null)
                      icon(
                        'Quản lý dãy và kệ',
                        'Manage rows and racks',
                        Icons.shelves,
                        widget.manageRacks!,
                      ),
                  ],
                ),
              ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) {
                      for (final s in hits.keys.toList().reversed) {
                        if (hits[s]!.contains(d.localPosition)) {
                          _openRack(s);
                          break;
                        }
                      }
                    },
                    onScaleStart: (_) => baseZoom = zoom,
                    onScaleUpdate: (d) => setState(() {
                      if (d.pointerCount > 1) {
                        zoom = (baseZoom * d.scale).clamp(.55, maxZoom);
                        pan += d.focalPointDelta;
                      } else {
                        yaw += d.focalPointDelta.dx * .01;
                        pitch = (pitch + d.focalPointDelta.dy * .01).clamp(
                          .04,
                          1.48,
                        );
                      }
                    }),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _Scene(
                          yaw,
                          pitch,
                          zoom,
                          pan,
                          rack,
                          p,
                          prior,
                          close,
                          hits,
                          layout,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 6,
                    top: 6,
                    bottom: 6,
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          icon(
                            "Đặt lại góc nhìn",
                            "Reset view",
                            Icons.center_focus_strong,
                            () => setState(() => _reset(close)),
                          ),
                          icon(
                            "Phóng to",
                            "Zoom in",
                            Icons.add,
                            () => setState(
                              () => zoom = math.min(zoom * 1.3, maxZoom),
                            ),
                          ),
                          icon(
                            "Thu nhỏ",
                            "Zoom out",
                            Icons.remove,
                            () => setState(
                              () => zoom = math.max(zoom / 1.3, .55),
                            ),
                          ),
                          if (rack != null && widget.target == null)
                            icon(
                              "Bỏ chọn",
                              "Clear",
                              Icons.close,
                              () => setState(() => _select(null)),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (height > 520)
                    Positioned(
                      left: 12,
                      bottom: 8,
                      right: 48,
                      child: IgnorePointer(
                        child: Text(
                          known && !close
                              ? "${prior ?? t('Lối vào', 'Entrance')} → $rack"
                              : t(
                                  'Kéo để xoay · Chụm để thu phóng',
                                  'Drag to rotate · Pinch to zoom',
                                ),
                          style: const TextStyle(
                            color: _mint,
                            shadows: [Shadow(blurRadius: 4)],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (rack != null)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: height * .34),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "${p == null ? rack : _address(p)}  ·  $status",
                          style: const TextStyle(
                            color: _mint,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        if ((layout.notes[rack] ?? '').isNotEmpty)
                          Text(
                            layout.notes[rack]!,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        if (p != null)
                          Text(
                            "${p['code']} · $displayName · ${t('Tồn', 'Stock')} ${p['stock']}",
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        Row(
                          children: [
                            if (known)
                              Expanded(
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: _mint,
                                    foregroundColor: _ink,
                                  ),
                                  onPressed: () =>
                                      setState(() => _reset(!close)),
                                  child: Text(
                                    close
                                        ? t('Toàn kho', 'Overview')
                                        : t('Xem vị trí', 'Locate'),
                                  ),
                                ),
                              ),
                            if (widget.target != null ||
                                widget.initialRack != null)
                              Expanded(
                                child: TextButton(
                                  style: TextButton.styleFrom(
                                    foregroundColor: _white,
                                  ),
                                  onPressed: () => Navigator.maybePop(context),
                                  child: Text(t("Quay lại", "Go back")),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Static, bounded projection using the same orientation and slot numbering
/// as the interactive close-up. Does not own a timer or capture gestures.
class RackPreview extends StatelessWidget {
  const RackPreview({
    super.key,
    required this.product,
    required this.english,
    this.products = const [],
    this.frontView = false,
  });
  final List<RecordMap> products;
  final RecordMap product;
  final bool frontView;
  final bool english;
  @override
  Widget build(BuildContext context) {
    final level = product['level'], bin = product['bin'];
    final hint = level != null && bin != null
        ? (english ? 'Level $level · Bin $bin' : 'Tầng $level · Ô $bin')
        : (english ? 'Unassigned bin' : 'Chưa gán ô');
    return Semantics(
      label: "${product['shelf']} · $hint",
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: frontView ? 182 : 150,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  painter: _Scene(
                    frontView ? 0 : -.13,
                    .12,
                    1.3,
                    Offset.zero,
                    product['shelf'],
                    product,
                    null,
                    true,
                    {},
                    RackLayout([
                      {'code': product['shelf'], 'rowCode': 'target'},
                    ], products),
                    fitRack: frontView,
                  ),
                ),
              ),
              if (!frontView)
                Positioned(
                  left: 8,
                  top: 8,
                  child: Text(
                    "${product['shelf']}",
                    style: const TextStyle(
                      color: _mint,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
