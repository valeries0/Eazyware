part of 'repository.dart';

Future<void> _upgradeWarehouse(Database d) async {
  await d.execute(
    "CREATE TABLE warehouse_rows(code TEXT PRIMARY KEY,note TEXT NOT NULL DEFAULT '')",
  );
  await d.execute(
    "CREATE TABLE racks(code TEXT PRIMARY KEY,rowCode TEXT NOT NULL REFERENCES warehouse_rows(code),position INTEGER NOT NULL,note TEXT NOT NULL DEFAULT '', UNIQUE(rowCode,position))",
  );
  await d.execute("""CREATE TABLE pick_events(id INTEGER PRIMARY KEY,oid INTEGER NOT NULL REFERENCES orders(id),
 code TEXT REFERENCES products(code),at INTEGER NOT NULL,qty INTEGER,previousQty INTEGER,reason TEXT,
 kind TEXT NOT NULL CHECK(kind IN ('pick','revise','cancel','finish')))""");
  await d.execute('CREATE INDEX events_at ON pick_events(at DESC,id DESC)');
  await d.execute('CREATE INDEX completed_orders ON orders(done,completedAt)');
  for (final row in ['A', 'B', 'C']) {
    for (int i = 1; i <= 4; i++) {
      await _registerRack(d, '$row-0$i');
    }
  }
  for (final p in await d.rawQuery(
    'SELECT DISTINCT shelf FROM products ORDER BY shelf',
  )) {
    await _registerRack(d, p['shelf'] as String);
  }
}

Future<void> _registerRack(DatabaseExecutor t, String code) async {
  if ((await t.query('racks', where: 'code=?', whereArgs: [code])).isNotEmpty) {
    return;
  }
  final match = RegExp(r'^(.+)-(\d+)$').firstMatch(code);
  final row = match?.group(1) ?? 'OTHER';
  await t.insert('warehouse_rows', {
    'code': row,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  final max =
      Sqflite.firstIntValue(
        await t.rawQuery('SELECT MAX(position) FROM racks WHERE rowCode=?', [
          row,
        ]),
      ) ??
      0;
  final n = int.tryParse(match?.group(2) ?? '') ?? 0;
  final free =
      n > 0 &&
      n <= 999999 &&
      (n > max ||
          (await t.query(
            'racks',
            columns: ['code'],
            where: 'rowCode=? AND position=?',
            whereArgs: [row, n],
          )).isEmpty);
  await t.insert('racks', {
    'code': code,
    'rowCode': row,
    'position': free ? n : max + 1,
  });
}

String _note(String note) {
  final text = note.trim();
  if (text.length > 160) throw Fault.invalid;
  return text;
}

extension WarehouseStorage on Repository {
  Future<List<RecordMap>> racks() => db.rawQuery(
    'SELECT r.code,r.rowCode,r.position,r.note,w.note AS rowNote FROM racks r JOIN warehouse_rows w ON w.code=r.rowCode ORDER BY r.rowCode,r.position',
  );
  Future<void> addRacks(String rowCode, int count, {String? rowNote}) =>
      db.transaction((t) async {
        final row = rowCode.trim().toUpperCase();
        if (count < 1 || count > 20 || row.isEmpty) throw Fault.invalid;
        final existing = await t.query(
          'warehouse_rows',
          where: 'code=?',
          whereArgs: [row],
        );
        if (existing.isEmpty) {
          if (!RegExp(r'^[A-Z0-9]{1,8}$').hasMatch(row)) throw Fault.invalid;
          await t.insert('warehouse_rows', {
            'code': row,
            'note': _note(rowNote ?? ''),
          });
        } else if (rowNote != null) {
          throw Fault.duplicate;
        }
        var pos =
            Sqflite.firstIntValue(
              await t.rawQuery(
                'SELECT MAX(position) FROM racks WHERE rowCode=?',
                [row],
              ),
            ) ??
            0;
        for (int i = 0; i < count; i++) {
          pos++;
          final code = '$row-${pos.toString().padLeft(2, '0')}';
          await t.insert('racks', {
            'rowCode': row,
            'code': code,
            'position': pos,
          });
        }
      });
  Future<void> setRackNote(String code, String note) =>
      _setNote('racks', code, note);
  Future<void> setRowNote(String rowCode, String note) =>
      _setNote('warehouse_rows', rowCode, note);
  Future<void> _setNote(String table, String key, String note) async {
    if (await db.update(
          table,
          {'note': _note(note)},
          where: 'code=?',
          whereArgs: [key],
        ) !=
        1) {
      throw Fault.changed;
    }
  }
}
