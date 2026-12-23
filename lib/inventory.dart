import 'package:material_ui/material_ui.dart';

import 'avatar_picker.dart';
import 'brand.dart';
import 'warehouse.dart' show RackPreview;
import 'repository.dart';
import 'search.dart';
import 'style.dart' show dock, stockBadge;

const _navy = Color(0xff102a36);
const _weight = FontWeight.w800;
const _gap = SizedBox(height: 8);

String _address(RecordMap p) => [
  p['shelf'],
  if (p['level'] != null && p['bin'] != null)
    for (final key in ['level', 'bin']) p[key].toString().padLeft(2, '0'),
].join('-');

String _name(RecordMap p, bool english) {
  final parts = (p['name'] as String).split(' / ');
  if (parts.length != 2) return p['name'];
  return english ? parts.last : parts.first;
}

String _category(RecordMap? rack) => [
  for (final key in ['rowNote', 'note'])
    if ((rack?[key] ?? '').toString().isNotEmpty) rack![key],
].join(' · ');

enum _Stock { all, low, out }

enum _Sort { route, name, stock, shelf }

class Inventory extends StatefulWidget {
  const Inventory({
    super.key,
    required this.products,
    required this.racks,
    required this.manageRacks,
    this.exportStock,
    required this.repo,
    required this.english,
    required this.threshold,
    required this.refresh,
    required this.locate,
  });
  final List<RecordMap> products;
  final List<RecordMap> racks;
  final VoidCallback manageRacks;
  final VoidCallback? exportStock;
  final Repository repo;
  final bool english;
  final int threshold;
  final Future<void> Function() refresh;
  final void Function(RecordMap) locate;

  @override
  State<Inventory> createState() => _InventoryState();
}

class _InventoryState extends State<Inventory> {
  final _search = TextEditingController();
  _Stock _filter = _Stock.all;
  _Sort _sort = _Sort.route;
  String _query = '';
  String t(String vi, String en) => widget.english ? en : vi;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open([RecordMap? p]) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final locate = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _ProductScreen(config: widget, product: p),
      ),
    );
    if (!mounted) return;
    if (locate == true && p != null) {
      widget.locate(p);
    } else if (locate == false) {
      _search.clear();
      setState(() {
        _query = '';
        _filter = _Stock.all;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _query.searchKey;
    String localNote(String raw) {
      final parts = raw.split(' / ');
      return parts.length == 2
          ? (widget.english ? parts.last : parts.first)
          : raw;
    }

    final displayNotes = {
      for (final rack in widget.racks)
        rack['code']: [
          for (final key in ['rowNote', 'note'])
            if ((rack[key] ?? '').toString().isNotEmpty) localNote(rack[key]),
        ].join(' · '),
    };
    final labels = {
      for (final rack in widget.racks) rack['code']: _category(rack),
    };
    final subset = widget.products
        .where(
          (p) =>
              query.isEmpty ||
              [
                p['code'],
                p['name'],
                _address(p),
                labels[p['shelf']] ?? '',
              ].any((s) => s.toString().searchKey.contains(query)),
        )
        .toList();
    final counts = {
      _Stock.all: subset.length,
      _Stock.low: subset
          .where((p) => p['stock'] > 0 && p['stock'] <= widget.threshold)
          .length,
      _Stock.out: subset.where((p) => p['stock'] == 0).length,
    };
    subset.removeWhere(
      (p) => switch (_filter) {
        _Stock.all => false,
        _Stock.low => p['stock'] == 0 || p['stock'] > widget.threshold,
        _Stock.out => p['stock'] != 0,
      },
    );
    final positions = {
      for (final (idx, rack) in widget.racks.indexed) rack['code']: idx,
    };
    int compareLocations(RecordMap a, RecordMap b) {
      final rack = (positions[a['shelf']] ?? -1).compareTo(
        positions[b['shelf']] ?? -1,
      );
      return rack == 0 ? _address(a).compareTo(_address(b)) : rack;
    }

    if (_sort != _Sort.route) {
      subset.sort(
        (a, b) => switch (_sort) {
          _Sort.stock => (a['stock'] as int).compareTo(b['stock']),
          _Sort.shelf => compareLocations(a, b),
          _ => _name(
            a,
            widget.english,
          ).toLowerCase().compareTo(_name(b, widget.english).toLowerCase()),
        },
      );
    }
    final sorts = [
      t('Thứ tự lấy', 'Pick sequence'),
      t('Tên A–Z', 'Name A–Z'),
      t('Tồn thấp trước', 'Lowest stock first'),
      t('Vị trí', 'Location'),
    ];
    final filters = [
      t('Tất cả', 'All'),
      t('Sắp hết', 'Low'),
      t('Hết hàng', 'Out'),
    ];
    final total = widget.products.fold<int>(
      0,
      (sum, p) => sum + (p['stock'] as int),
    );
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: subset.isEmpty ? 2 : 1 + subset.length,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  children: [
                    Row(
                      children: [
                        if (widget.exportStock == null ||
                            MediaQuery.sizeOf(context).width >= 390) ...[
                          const BrandMark(),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Text(
                            t('Kho hàng', 'Inventory'),
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: _weight,
                            ),
                          ),
                        ),
                        if (widget.exportStock != null)
                          IconButton(
                            icon: const Icon(Icons.assignment_outlined),
                            tooltip: t(
                              'Xuất phiếu kiểm kho',
                              'Export stock count sheet',
                            ),
                            onPressed: widget.exportStock,
                          ),
                        IconButton(
                          icon: const Icon(Icons.shelves),
                          tooltip: t(
                            'Quản lý dãy và kệ',
                            'Manage rows and racks',
                          ),
                          onPressed: widget.manageRacks,
                        ),
                        PopupMenuButton<_Sort>(
                          icon: const Icon(Icons.sort_rounded),
                          tooltip: t('Sắp xếp', 'Sort'),
                          initialValue: _sort,
                          itemBuilder: (_) => [
                            for (final s in _Sort.values)
                              PopupMenuItem(
                                value: s,
                                child: Text(sorts[s.index]),
                              ),
                          ],
                          onSelected: (s) => setState(() => _sort = s),
                        ),
                      ],
                    ),
                    _gap,
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        gradient: const LinearGradient(
                          colors: [_navy, Color(0xff104453)],
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          _metric(
                            Icons.inventory_2_outlined,
                            t('Sản phẩm', 'Products'),
                            widget.products.length,
                          ),
                          const SizedBox(width: 18),
                          _metric(
                            Icons.layers_outlined,
                            t('Tổng tồn', 'Total units'),
                            total,
                          ),
                        ],
                      ),
                    ),
                    _gap,
                    TextField(
                      controller: _search,
                      onChanged: (v) => setState(() => _query = v),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: t(
                          'Tên, SKU, kệ, loại hàng',
                          'Name, SKU, rack, category',
                        ),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _search.clear();
                                  setState(() => _query = '');
                                },
                                tooltip: t('Xóa tìm kiếm', 'Clear search'),
                                icon: const Icon(Icons.close),
                              ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final f in _Stock.values)
                              Padding(
                                padding: const EdgeInsets.only(right: 7),
                                child: ChoiceChip(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),

                                  label: Text(
                                    '${filters[f.index]} (${counts[f]})',
                                  ),
                                  showCheckmark: false,
                                  selected: _filter == f,
                                  selectedColor: theme.colorScheme.primary,
                                  labelStyle: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: _filter == f
                                        ? theme.colorScheme.onPrimary
                                        : theme.colorScheme.onSurface,
                                  ),
                                  onSelected: (_) =>
                                      setState(() => _filter = f),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                  ],
                );
              }
              if (subset.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(30),
                  child: Center(
                    child: Text(
                      t('Không tìm thấy sản phẩm', 'No matching products'),
                    ),
                  ),
                );
              }
              final p = subset[index - 1];
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: theme.colorScheme.surfaceContainerLowest,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(
                      color: theme.colorScheme.outlineVariant.withValues(
                        alpha: .55,
                      ),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _open(p),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          ProductArt(
                            code: p['code'],
                            avatar: p['avatar'],
                            size: 48,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _name(p, widget.english),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: _weight,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Wrap(
                                  spacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      p['code'],
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    Text(
                                      _address(p),
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme.colorScheme.primary,
                                          ),
                                    ),
                                  ],
                                ),
                                if ((displayNotes[p['shelf']] ?? '').isNotEmpty)
                                  Text(
                                    displayNotes[p['shelf']]!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 78),
                            child: stockBadge(
                              p["stock"],
                              widget.threshold,
                              p['stock'] == 0
                                  ? t('Hết', 'Out')
                                  : p['stock'] <= widget.threshold
                                  ? t('Sắp hết', 'Low')
                                  : t('Tồn', 'Stock'),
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
        ),
        dock(
          FilledButton.icon(
            onPressed: () => _open(),
            icon: const Icon(Icons.add),
            label: Text(t('Thêm sản phẩm', 'Add product')),
          ),
        ),
      ],
    );
  }

  Widget _metric(IconData icon, String label, int value) => Expanded(
    child: Row(
      children: [
        Icon(icon, color: const Color(0xff93ffdb), size: 26),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
              Text(
                '$value',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: _weight,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ProductScreen extends StatefulWidget {
  const _ProductScreen({required this.config, this.product});
  final Inventory config;
  final RecordMap? product;

  @override
  State<_ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<_ProductScreen> {
  RecordMap? get p => widget.product;
  String t(String vi, String en) => widget.config.english ? en : vi;
  late bool editing = p == null;
  late Object? avatar = p?['avatar'];

  Future<void> changeAvatar() async {
    FocusScope.of(context).unfocus();
    final choice = await chooseAvatar(context, t, avatar);
    if (!mounted || choice == null) return;
    if (choice != 'photo') {
      setState(() => avatar = choice == 'auto' ? null : choice);
      return;
    }
    setState(() => busy = true);
    try {
      final photo = await pickThumbnail();
      if (mounted && photo != null) avatar = photo;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Không đọc được ảnh. Kiểm tra quyền truy cập hoặc chọn ảnh khác.',
                'Cannot read photo. Check permissions or choose another image.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  late final inputs = [
    for (final key in ['code', 'name', 'shelf', 'stock', 'seq'])
      TextEditingController(text: p?[key]?.toString() ?? ''),
  ];
  late int? level = p?['level'], bin = p?['bin'];
  bool busy = false;
  final form = GlobalKey<FormState>();
  @override
  void dispose() {
    for (final c in inputs) {
      c.dispose();
    }
    super.dispose();
  }

  void back() {
    if (p != null && editing) {
      for (final (index, key) in [
        'code',
        'name',
        'shelf',
        'stock',
        'seq',
      ].indexed) {
        inputs[index].text = p![key].toString();
      }
      level = p!['level'];
      bin = p!['bin'];
      avatar = p!['avatar'];
      setState(() => editing = false);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = editing
        ? p == null
              ? t('Thêm sản phẩm', 'Add product')
              : t('Sửa sản phẩm', 'Edit product')
        : t('Chi tiết sản phẩm', 'Product details');
    return PopScope<bool>(
      canPop: !busy && (!editing || p == null),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !busy) back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: busy ? null : back),
          title: Text(title),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: editing ? _editor() : _details(p!),
            ),
          ),
        ),
      ),
    );
  }

  Widget _details(RecordMap row) {
    final theme = Theme.of(context);
    final int stock = row['stock'];
    final label = stock == 0
        ? t('Hết hàng', 'Out of stock')
        : stock <= widget.config.threshold
        ? t('Sắp hết', 'Low stock')
        : t('Còn hàng', 'Available');
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Center(
          child: ProductArt(
            code: row['code'],
            avatar: row['avatar'],
            size: 154,
          ),
        ),
        _gap,
        Text(
          _name(row, widget.config.english),
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: _weight),
        ),
        Text(row['code'], style: theme.textTheme.titleMedium),
        _gap,
        Row(
          children: [
            stockBadge(stock, widget.config.threshold, label, detail: true),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                "${t('Thứ tự lấy ưu tiên', 'Pick priority')}  #${row['seq']}",
              ),
            ),
          ],
        ),
        _gap,
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.location_on),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _address(row),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: _weight,
                  ),
                ),
              ),
            ],
          ),
        ),
        _gap,
        for (final rack in widget.config.racks)
          if (rack['code'] == row['shelf'] && _category(rack).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_category(rack), style: theme.textTheme.titleMedium),
            ),
        if (row['level'] != null && row['bin'] != null)
          for (int l = 4; l >= 1; l--)
            Row(
              children: [
                SizedBox(
                  width: 78,
                  child: Text(
                    "${t('Tầng', 'Level')} $l",
                    style: TextStyle(
                      fontWeight: l == row['level'] ? _weight : null,
                      color: l == row['level']
                          ? theme.colorScheme.primary
                          : null,
                    ),
                  ),
                ),
                for (int b = 1; b <= 4; b++)
                  Expanded(
                    child: Container(
                      height: 44,
                      margin: const EdgeInsets.all(2),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        color: l == row['level'] && b == row['bin']
                            ? theme.colorScheme.primary
                            : theme.colorScheme.surfaceContainerHighest,
                      ),
                      child: l == row['level'] && b == row['bin']
                          ? Icon(
                              Icons.inventory_2_rounded,
                              color: theme.colorScheme.onPrimary,
                            )
                          : Text('$b'),
                    ),
                  ),
              ],
            )
        else
          Text(t('Chưa gán tầng và ô', 'Level and bin not assigned')),
        _gap,
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pop(true),
          icon: const Icon(Icons.view_in_ar),
          label: Text(t('Xem kho 3D', 'View in 3D')),
        ),
        FilledButton.icon(
          onPressed: () => setState(() => editing = true),
          icon: const Icon(Icons.edit_outlined),
          label: Text(t('Chỉnh sửa', 'Edit')),
        ),
      ],
    );
  }

  Widget _preview(String shelf) {
    final rack = widget.config.racks
        .where((r) => r['code'] == shelf)
        .firstOrNull;
    final neighbors = widget.config.products
        .where((item) => item['shelf'] == shelf && item['code'] != p?['code'])
        .toList();
    final assigned = level != null && bin != null;
    final shared =
        assigned &&
        neighbors.any((item) => item['level'] == level && item['bin'] == bin);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _navy,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: RackPreview(
              product: {'shelf': shelf, 'level': level, 'bin': bin},
              english: widget.config.english,
              products: neighbors,
              frontView: true,
            ),
          ),
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white, fontSize: 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shelf.isEmpty
                          ? t('Vị trí dự kiến', 'Planned location')
                          : "${t('Kệ', 'Rack')} $shelf",
                      style: const TextStyle(
                        color: Color(0xff80f4ca),
                        fontWeight: _weight,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      assigned
                          ? "${t('Tầng', 'Level')} $level · ${t('Ô', 'Bin')} $bin"
                          : t('Chọn tầng và ô', 'Choose level and bin'),
                    ),
                    if (shared)
                      Text(
                        t('Ô có hàng khác', 'Shared bin'),
                        style: const TextStyle(color: Color(0xffffcc82)),
                      ),
                    if (shelf.isEmpty)
                      Text(
                        t(
                          'Nhập hoặc chọn mã kệ',
                          'Enter or choose a shelf code',
                        ),
                      )
                    else if (rack == null)
                      Text(t('Kệ mới', 'New rack'))
                    else if (_category(rack).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          _category(rack),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _editor() {
    final labels = [
      t('Mã sản phẩm', 'Product code'),
      t('Tên sản phẩm', 'Product name'),
      t('Mã kệ', 'Shelf code'),
      t('Tồn kho', 'Stock'),
      t('Thứ tự lấy ưu tiên', 'Pick priority'),
    ];
    Widget field(int i) => TextFormField(
      controller: inputs[i],
      readOnly: i == 0 && p != null,
      textCapitalization: i == 0 || i == 2
          ? TextCapitalization.characters
          : TextCapitalization.sentences,
      keyboardType: i >= 3 ? TextInputType.number : TextInputType.text,
      textInputAction: i == 4 ? TextInputAction.done : TextInputAction.next,
      decoration: InputDecoration(
        labelText: labels[i],
        hintText: i == 2 ? 'A-01' : null,
        suffixIcon: i == 0 && p != null
            ? const Icon(Icons.lock_outline)
            : i == 2
            ? PopupMenuButton<String>(
                icon: const Icon(Icons.expand_more),
                tooltip: t('Chọn kệ', 'Choose shelf'),
                onSelected: (s) => inputs[i].text = s,
                itemBuilder: (_) => [
                  for (final rack in widget.config.racks)
                    PopupMenuItem(
                      value: rack['code'] as String,
                      child: Text(
                        [
                          rack['code'],
                          if (_category(rack).isNotEmpty) _category(rack),
                        ].join(' · '),
                      ),
                    ),
                ],
              )
            : null,
      ),
      validator: (s) {
        if (s == null || s.trim().isEmpty) return t('Bắt buộc', 'Required');
        if (i >= 3 && !valid(int.tryParse(s.trim(), radix: 10) ?? -1)) {
          return t(
            'Số nguyên từ 0 đến 999999',
            'Whole number from 0 to 999999',
          );
        }
        return null;
      },
    );
    Widget select(bool floor) => DropdownButtonFormField<int>(
      initialValue: (floor ? level : bin) ?? 0,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: floor ? t('Tầng', 'Level') : t('Ô', 'Bin'),
      ),
      items: [
        for (int n = 0; n <= 4; n++)
          DropdownMenuItem(value: n, child: Text(n == 0 ? '—' : '$n')),
      ],
      validator: (_) => (level == null) != (bin == null)
          ? t('Chọn đủ tầng, ô', 'Select both')
          : null,
      onChanged: (v) => setState(() {
        final number = v == 0 ? null : v;
        if (floor) {
          level = number;
        } else {
          bin = number;
        }
      }),
    );
    return AbsorbPointer(
      absorbing: busy,
      child: Form(
        key: form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: inputs.first,
                  builder: (_, value, _) => ProductArt(
                    code: value.text.trim(),
                    avatar: avatar,
                    size: 52,
                  ),
                ),
                title: Text(t('Ảnh hoặc biểu tượng', 'Photo or icon')),
                trailing: const Icon(Icons.edit_outlined),
                onTap: changeAvatar,
              ),
              _gap,
              for (int i = 0; i < 3; i++) ...[field(i), _gap],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: select(true)),
                  const SizedBox(width: 12),
                  Expanded(child: select(false)),
                ],
              ),
              _gap,
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: inputs[2],
                builder: (_, value, _) {
                  final shelf = value.text.trim().toUpperCase();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _preview(shelf),
                  );
                },
              ),
              field(3),
              _gap,
              field(4),
              _gap,
              if (busy)
                const LinearProgressIndicator()
              else
                FilledButton.icon(
                  onPressed: save,
                  icon: const Icon(Icons.check),
                  label: Text(t('Lưu thay đổi', 'Save changes')),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    var saved = false;
    try {
      final v = inputs.map((c) => c.text.trim()).toList();
      await widget.config.repo.save(
        v[0],
        v[1],
        v[2],
        int.parse(v[3], radix: 10),
        int.parse(v[4], radix: 10),
        edit: p != null,
        avatar: avatar,
        resetAvatar: avatar == null,
        level: level,
        bin: bin,
      );
      saved = true;
      await widget.config.refresh();
      if (mounted) Navigator.of(context).pop(false);
    } catch (e) {
      if (!mounted) return;
      final msg = saved
          ? t(
              'Đã lưu. Mở lại ứng dụng để tải dữ liệu.',
              'Saved. Reopen the app to refresh.',
            )
          : switch (e) {
              Fault.duplicate => t(
                'Mã sản phẩm đã tồn tại',
                'Duplicate product code',
              ),
              Fault.active => t(
                'Hoàn tất đơn đang lấy trước khi sửa',
                'Finish the active order before editing',
              ),
              Fault.invalid => t(
                'Kiểm tra dữ liệu đã nhập',
                'Check your inputs',
              ),
              _ => t('Không thể lưu sản phẩm', 'Could not save product'),
            };
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(msg)));
      if (saved) Navigator.of(context).pop(false);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}
