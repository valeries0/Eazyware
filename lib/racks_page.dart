import 'package:material_ui/material_ui.dart';

import 'repository.dart';
import 'search.dart';
import 'style.dart';

class RacksPage extends StatefulWidget {
  const RacksPage({
    super.key,
    required this.repo,
    required this.english,
    required this.refresh,
    required this.locate,
  });
  final Repository repo;
  final bool english;
  final Future<void> Function() refresh;
  final void Function(String code) locate;
  @override
  State<RacksPage> createState() => _RacksPageState();
}

class _RacksPageState extends State<RacksPage> {
  String t(String vi, String en) => widget.english ? en : vi;
  List<RecordMap> racks = [];
  Map<String, List<RecordMap>> items = {};
  bool loading = true, failed = false;
  final search = TextEditingController();
  String? selected;
  bool autoSelected = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final locations = await widget.repo.racks();
      final products = await widget.repo.all();
      if (!mounted) return;
      setState(() {
        racks = locations;
        items = {};
        for (final p in products) {
          (items[p['shelf']] ??= []).add(p);
        }
        failed = false;
        loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          failed = true;
        });
      }
    }
  }

  Future<void> edit({
    String? row,
    String? rack,
    String note = '',
    bool adding = false,
  }) async {
    FocusScope.of(context).unfocus();
    final saved = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => _RackForm(
        repo: widget.repo,
        english: widget.english,
        row: row,
        rack: rack,
        note: note,
        adding: adding,
        existing: racks.map((r) => r['rowCode'] as String).toSet(),
      ),
    );
    if (!mounted || saved == null) return;
    search.clear();
    setState(() {
      selected = saved;
      autoSelected = true;
      loading = true;
    });
    await load();
    try {
      await widget.refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Đã lưu. Mở lại ứng dụng để cập nhật kho.',
                'Saved. Reopen to refresh inventory.',
              ),
            ),
          ),
        );
      }
    }
  }

  bool matches(RecordMap r, String q) =>
      q.isEmpty ||
      [
        r['code'],
        r['rowCode'],
        r['rowNote'],
        r['note'],
        for (final p in items[r['code']] ?? <RecordMap>[]) ...[
          p['name'],
          p['code'],
        ],
      ].any((v) => v.toString().searchKey.contains(q));
  @override
  Widget build(BuildContext context) {
    final rows = <String, List<RecordMap>>{};
    final q = search.text.searchKey;
    for (final r in racks) {
      if (matches(r, q)) {
        (rows[r['rowCode']] ??= []).add(r);
      }
    }
    final visible = selected == null
        ? rows.keys.toList()
        : [if (rows.containsKey(selected)) selected!];
    return Scaffold(
      appBar: AppBar(title: Text(t('Dãy và kệ', 'Rows and racks'))),
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : failed
            ? Center(
                child: TextButton(
                  onPressed: load,
                  child: Text(t('Tải lại', 'Retry')),
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: ListView.builder(
                      key: ValueKey(racks),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: 1 + visible.length,
                      itemBuilder: (ctx, i) {
                        if (i == 0) {
                          return stack([
                            TextField(
                              controller: search,
                              onChanged: (_) => setState(() {
                                if (autoSelected) {
                                  selected = null;
                                  autoSelected = false;
                                }
                              }),
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.search),
                                hintText: t(
                                  'Kệ, loại hàng, SKU',
                                  'Rack, category, SKU',
                                ),
                                suffixIcon: search.text.isEmpty
                                    ? null
                                    : IconButton(
                                        onPressed: () => setState(search.clear),
                                        icon: const Icon(Icons.clear),
                                      ),
                              ),
                            ),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                spacing: 8,
                                children: [
                                  for (final row in <String?>[
                                    null,
                                    ...racks
                                        .map((r) => r['rowCode'] as String)
                                        .toSet(),
                                  ])
                                    ChoiceChip(
                                      showCheckmark: false,
                                      selected: selected == row,
                                      label: Text(
                                        row == null
                                            ? t('Tất cả', 'All')
                                            : "${t('Dãy', 'Row')} $row",
                                      ),
                                      onSelected: (_) => setState(() {
                                        autoSelected = false;
                                        selected = selected == row ? null : row;
                                      }),
                                    ),
                                ],
                              ),
                            ),
                            if (visible.isEmpty)
                              Text(t('Không tìm thấy kệ', 'No matching racks')),
                          ]);
                        }
                        final row = visible[i - 1];
                        final locations = rows[row]!;
                        final note =
                            locations.first['rowNote'] as String? ?? '';
                        return Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: panel(
                            stack([
                              Row(
                                children: [
                                  Expanded(
                                    child: heading("${t('Dãy', 'Row')} $row"),
                                  ),
                                  IconButton(
                                    tooltip: t('Ghi chú dãy', 'Edit row note'),
                                    icon: const Icon(Icons.edit_note_rounded),
                                    onPressed: () => edit(row: row, note: note),
                                  ),
                                ],
                              ),
                              if (note.isNotEmpty)
                                Text(
                                  note,
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              for (final r in locations) ...[
                                const Divider(height: 1),
                                rackLine(r),
                              ],
                              OutlinedButton.icon(
                                icon: const Icon(Icons.add),
                                label: Text(
                                  "${t('Thêm kệ vào dãy', 'Add racks to row')} $row",
                                ),
                                onPressed: () => edit(row: row, adding: true),
                              ),
                            ], gap: 8),
                            pad: 14,
                          ),
                        );
                      },
                    ),
                  ),
                  dock(
                    action(
                      t('Tạo dãy mới', 'New row'),
                      Icons.add_business_outlined,
                      () => edit(adding: true),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget rackLine(RecordMap r) {
    final String code = r['code'];
    final products = items[code] ?? [];
    final String note = r['note'] ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: heading(code, size: 17)),
            IconButton(
              tooltip: t('Ghi chú kệ', 'Edit rack note'),
              onPressed: () => edit(row: r['rowCode'], rack: code, note: note),
              icon: const Icon(Icons.edit_outlined, size: 20),
            ),
            IconButton(
              tooltip: t('Xem kho 3D', 'View in 3D'),
              onPressed: () => widget.locate(code),
              icon: Icon(
                Icons.view_in_ar,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
        if (note.isNotEmpty) Text(note),
        Text(
          products.isEmpty
              ? t('Kệ trống', 'Empty rack')
              : "${products.length} SKU · ${products.map((p) => p['code']).join(', ')}",
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _RackForm extends StatefulWidget {
  const _RackForm({
    required this.repo,
    required this.english,
    required this.adding,
    required this.row,
    required this.rack,
    required this.note,
    required this.existing,
  });
  final Repository repo;
  final bool english, adding;
  final String? row, rack;
  final String note;
  final Set<String> existing;
  @override
  State<_RackForm> createState() => _RackFormState();
}

class _RackFormState extends State<_RackForm> {
  String t(String vi, String en) => widget.english ? en : vi;
  String? error;
  bool busy = false;
  final form = GlobalKey<FormState>();
  late String code = widget.row ?? '', note = widget.note;
  int count = 1;
  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    form.currentState!.save();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (widget.adding) {
        await widget.repo.addRacks(
          code,
          count,
          rowNote: widget.row == null ? note : null,
        );
      } else if (widget.rack != null) {
        await widget.repo.setRackNote(widget.rack!, note);
      } else {
        await widget.repo.setRowNote(code, note);
      }
      if (mounted) Navigator.of(context).pop(code);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = switch (e) {
            Fault.invalid => t(
              'Dữ liệu không hợp lệ. Kiểm tra mã và số kệ.',
              'Invalid row code or rack count.',
            ),
            Fault.duplicate => t(
              'Trùng mã kệ hoặc dãy.',
              'Rack or row code already exists.',
            ),
            _ => t('Không thể lưu. Hãy thử lại.', 'Could not save. Try again.'),
          };
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final creating = widget.row == null;
    final label = creating
        ? t('Tạo dãy mới', 'New row')
        : widget.adding
        ? "${t('Thêm kệ vào dãy', 'Add racks to row')} $code"
        : "${t('Ghi chú', 'Note')} · ${widget.rack ?? code}";
    return PopScope(
      canPop: !busy,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          18,
          14,
          18,
          18 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Form(
          key: form,
          child: AbsorbPointer(
            absorbing: busy,
            child: stack([
              Row(
                children: [
                  Expanded(child: heading(label)),
                  IconButton(
                    tooltip: t('Đóng', 'Close'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              if (creating)
                TextFormField(
                  key: const ValueKey('rowCode'),
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: t('Mã dãy', 'Row code'),
                    hintText: 'D',
                    helperText: 'A–Z, 0–9 · 1–8',
                  ),
                  validator: (s) {
                    final value = s!.trim().toUpperCase();
                    if (!RegExp(r'^[A-Z0-9]{1,8}$').hasMatch(value)) {
                      return t('Mã dãy không hợp lệ', 'Invalid row code');
                    }
                    if (widget.existing.contains(value)) {
                      return t('Dãy đã tồn tại', 'Row already exists');
                    }
                    return null;
                  },
                  onSaved: (s) => code = s!.trim().toUpperCase(),
                ),
              if (widget.adding)
                TextFormField(
                  key: const ValueKey('rackCount'),
                  initialValue: '1',
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: t('Số kệ mới (1–20)', 'Racks to add (1–20)'),
                  ),
                  validator: (s) {
                    final n = int.tryParse(s!.trim(), radix: 10) ?? 0;
                    return n < 1 || n > 20
                        ? t('Chọn từ 1 đến 20', 'Choose 1 to 20')
                        : null;
                  },
                  onSaved: (s) => count = int.parse(s!.trim(), radix: 10),
                ),
              if (creating || !widget.adding)
                TextFormField(
                  key: const ValueKey('categoryNote'),
                  initialValue: note,
                  maxLength: 160,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: t('Loại hàng hoặc ghi chú', 'Category or note'),
                    hintText: t(
                      'Thiết bị ngoại vi, lô 12',
                      'Peripherals, batch 12',
                    ),
                  ),
                  onSaved: (s) => note = s!.trim(),
                ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              if (busy) const LinearProgressIndicator(),
              action(t('Lưu', 'Save'), Icons.check, busy ? null : save),
            ]),
          ),
        ),
      ),
    );
  }
}
