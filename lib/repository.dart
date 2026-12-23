import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

part 'storage_v3.dart';

typedef RecordMap = Map<String, dynamic>;

enum Fault { invalid, duplicate, active, shelf, amount, reason, changed }

bool valid(int n) => n >= 0 && n <= 999999;

const List<List<Object>> _samples = [
  ['KB01', 'Bàn phím / Keyboard', 'A-01', 12, 1, 1, 1],
  ['MS02', 'Chuột / Mouse', 'A-01', 3, 2, 2, 3],
  ['CB03', 'Cáp USB / USB cable', 'B-02', 24, 3, 1, 1],
  ['HD04', 'Tai nghe / Headphones', 'C-03', 8, 4, 1, 1],
  ['CH05', 'Củ sạc / Charger', 'C-03', 0, 5, 2, 2],
  ['MN06', 'Màn hình / Monitor', 'A-01', 6, 6, 1, 2],
  ['LT07', 'Lót chuột / Mouse pad', 'A-01', 30, 7, 2, 1],
  ['DP08', 'Đầu đọc thẻ / Card reader', 'A-02', 10, 8, 1, 1],
  ['HB09', 'Hub nối / USB hub', 'A-02', 5, 9, 2, 2],
  ['WD10', 'Ổ cứng di động / Portable SSD', 'A-02', 4, 10, 3, 3],
  ['SC11', 'Cáp sạc / Charging cable', 'A-03', 20, 11, 1, 1],
  ['AD12', 'Củ sạc nhanh / Fast charger', 'A-03', 2, 12, 2, 2],
  ['PP13', 'Pin dự phòng / Power bank', 'A-03', 7, 13, 3, 3],
  ['SP14', 'Loa Bluetooth / Bluetooth speaker', 'A-04', 9, 14, 1, 1],
  ['MC15', 'Microphone / Microphone', 'A-04', 3, 15, 2, 2],
  ['WC16', 'Webcam / Webcam', 'A-04', 6, 16, 3, 3],
  ['KB17', 'Bàn phím cơ / Mechanical keyboard', 'B-01', 11, 17, 1, 1],
  ['MS18', 'Chuột không dây / Wireless mouse', 'B-01', 14, 18, 2, 2],
  ['DK19', 'Đế tản nhiệt / Laptop cooling pad', 'B-01', 2, 19, 3, 3],
  ['CB20', 'Cáp HDMI / HDMI cable', 'B-02', 18, 20, 2, 2],
  ['CB21', 'Cáp mạng / Ethernet cable', 'B-02', 0, 21, 3, 3],
  ['CB22', 'Cáp Type-C / Type-C cable', 'B-02', 25, 22, 4, 4],
  ['HD23', 'Tai nghe có mic / Headset', 'B-03', 8, 23, 1, 1],
  ['HD24', 'Tai nghe Bluetooth / Wireless earbuds', 'B-03', 13, 24, 2, 2],
  ['SP25', 'Loa máy tính / PC speaker', 'B-03', 5, 25, 3, 3],
  ['TK26', 'Bộ chuyển đổi / Adapter', 'B-04', 16, 26, 1, 1],
  ['TK27', 'Giá đỡ laptop / Laptop stand', 'B-04', 7, 27, 2, 2],
  ['TK28', 'Balo laptop / Laptop bag', 'B-04', 4, 28, 3, 3],
  ['CH29', 'Sạc laptop / Laptop charger', 'C-01', 9, 29, 1, 1],
  ['CH30', 'Sạc không dây / Wireless charger', 'C-01', 6, 30, 2, 2],
  ['CH31', 'Cáp Lightning / Lightning cable', 'C-01', 0, 31, 3, 3],
  [
    'HD32',
    'Tai nghe chống ồn / Noise cancelling headphones',
    'C-02',
    3,
    32,
    1,
    1,
  ],
  ['HD33', 'Đế tai nghe / Headphone stand', 'C-02', 12, 33, 2, 2],
  ['SP34', 'Loa soundbar / Soundbar', 'C-02', 2, 34, 3, 3],
  ['MN35', 'Màn hình cong / Curved monitor', 'C-03', 1, 35, 3, 3],
  ['MN36', 'Giá treo màn hình / Monitor arm', 'C-03', 5, 36, 4, 4],
  ['MO37', 'Chuột văn phòng / Office mouse', 'C-04', 22, 37, 1, 1],
  ['KB38', 'Bàn phím văn phòng / Office keyboard', 'C-04', 19, 38, 2, 2],
  ['CB39', 'Cáp in / Printer cable', 'C-04', 4, 39, 3, 3],
  ['CB40', 'Cáp quang / Optical cable', 'C-04', 0, 40, 4, 4],
];

Future<void> _upgradeArt(Database d) => d.execute(
  'CREATE TABLE product_art(code TEXT PRIMARY KEY REFERENCES products(code) ON DELETE CASCADE,avatar BLOB NOT NULL)',
);

class Repository {
  final Database db;
  Repository(this.db);
  static Future<Repository> open(
    DatabaseFactory factory,
    String path, {
    bool isolated = false,
  }) async => Repository(
    await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 4,
        singleInstance: !isolated,
        onConfigure: (d) => d.execute('PRAGMA foreign_keys=ON'),
        onCreate: (d, v) async {
          await d.execute(
            'CREATE TABLE products(code TEXT PRIMARY KEY,name TEXT,shelf TEXT,stock INTEGER CHECK(stock>=0),seq INTEGER,level INTEGER CHECK(level IS NULL OR (level BETWEEN 1 AND 4)),bin INTEGER CHECK(bin IS NULL OR (bin BETWEEN 1 AND 4)))',
          );
          await d.execute('CREATE INDEX location ON products(shelf,seq)');
          await d.execute(
            'CREATE TABLE orders(id INTEGER PRIMARY KEY,done INTEGER DEFAULT 0,createdAt INTEGER,completedAt INTEGER)',
          );
          await d.execute(
            'CREATE TABLE lines(oid INTEGER REFERENCES orders(id),code TEXT REFERENCES products(code),name TEXT,shelf TEXT,seq INTEGER,stock INTEGER,need INTEGER,got INTEGER,reason TEXT,level INTEGER CHECK(level IS NULL OR (level BETWEEN 1 AND 4)),bin INTEGER CHECK(bin IS NULL OR (bin BETWEEN 1 AND 4)),PRIMARY KEY(oid,code))',
          );
          await d.execute(
            'CREATE TABLE prefs(key TEXT PRIMARY KEY,value TEXT)',
          );
          for (final row in _samples) {
            await d.rawInsert(
              'INSERT INTO products(code,name,shelf,stock,seq,level,bin) VALUES(?,?,?,?,?,?,?)',
              row,
            );
          }
          await _upgradeWarehouse(d);
          await _upgradeArt(d);
        },
        onUpgrade: (d, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await d.execute(
              'ALTER TABLE products ADD COLUMN level INTEGER CHECK(level IS NULL OR (level BETWEEN 1 AND 4))',
            );
            await d.execute(
              'ALTER TABLE products ADD COLUMN bin INTEGER CHECK(bin IS NULL OR (bin BETWEEN 1 AND 4))',
            );
            await d.execute('ALTER TABLE orders ADD COLUMN createdAt INTEGER');
            await d.execute(
              'ALTER TABLE orders ADD COLUMN completedAt INTEGER',
            );
            await d.execute(
              'ALTER TABLE lines ADD COLUMN level INTEGER CHECK(level IS NULL OR (level BETWEEN 1 AND 4))',
            );
            await d.execute(
              'ALTER TABLE lines ADD COLUMN bin INTEGER CHECK(bin IS NULL OR (bin BETWEEN 1 AND 4))',
            );
          }
          if (oldVersion < 3) await _upgradeWarehouse(d);
          if (oldVersion < 4) await _upgradeArt(d);
        },
      ),
    ),
  );
  Future<List<RecordMap>> all() => db.rawQuery(
    'SELECT p.*,a.avatar FROM products p LEFT JOIN product_art a USING(code) ORDER BY seq,shelf,code',
  );
  Future<List<RecordMap>> orders() => db.rawQuery(
    'SELECT o.id,o.done,o.createdAt,o.completedAt,count(l.code) total,count(l.got) picked,sum(l.need) units FROM orders o LEFT JOIN lines l ON l.oid=o.id GROUP BY o.id ORDER BY o.id DESC',
  );
  Future<List<RecordMap>> lines(int id) => db.rawQuery(
    'SELECT l.*,a.avatar FROM lines l LEFT JOIN product_art a USING(code) WHERE oid=? ORDER BY (SELECT min(seq) FROM lines WHERE oid=l.oid AND shelf=l.shelf),shelf,seq,code',
    [id],
  );
  Future<Map<String, String>> prefs() async => {
    for (final r in await db.query('prefs'))
      r['key'] as String: r['value'] as String,
  };
  Future<void> pref(String key, String value) async {
    await db.insert('prefs', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> save(
    String sku,
    String name,
    String shelf,
    int stock,
    int seq, {
    bool edit = false,
    int? level,
    int? bin,
    Object? avatar,
    bool resetAvatar = false,
  }) => db.transaction((t) async {
    final code = sku.trim().toUpperCase();
    if (code.isEmpty ||
        name.trim().isEmpty ||
        shelf.trim().isEmpty ||
        !valid(stock) ||
        !valid(seq) ||
        (level != null && (level < 1 || level > 4)) ||
        (bin != null && (bin < 1 || bin > 4))) {
      throw Fault.invalid;
    }
    final data = {
      'name': name.trim(),
      'shelf': shelf.trim().toUpperCase(),
      'stock': stock,
      'seq': seq,
      'level': level,
      'bin': bin,
    };
    await _registerRack(t, shelf.trim().toUpperCase());
    if (edit) {
      if ((await t.rawQuery(
        'SELECT 1 FROM lines JOIN orders ON oid=id WHERE done=0 AND code=?',
        [code],
      )).isNotEmpty) {
        throw Fault.active;
      }
      if (await t.update(
            'products',
            data,
            where: 'code=?',
            whereArgs: [code],
          ) !=
          1) {
        throw Fault.changed;
      }
    } else {
      if ((await t.query(
        'products',
        where: 'code=?',
        whereArgs: [code],
      )).isNotEmpty) {
        throw Fault.duplicate;
      }
      await t.insert('products', {'code': code, ...data});
    }
    if (resetAvatar) {
      await t.delete('product_art', where: 'code=?', whereArgs: [code]);
    } else if (avatar != null) {
      if (avatar is! String && avatar is! Uint8List) throw Fault.invalid;
      await t.insert('product_art', {
        'code': code,
        'avatar': avatar,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  });
  Future<int> create(Map<String, int> cart, {List<String>? route}) =>
      db.transaction((t) async {
        if (route != null &&
            (route.length != cart.length ||
                !route.toSet().containsAll(cart.keys))) {
          throw Fault.invalid;
        }
        if (cart.isEmpty || cart.values.any((n) => !valid(n) || n == 0)) {
          throw Fault.invalid;
        }
        if ((await t.query('orders', where: 'done=0')).isNotEmpty) {
          throw Fault.active;
        }
        final id = await t.insert('orders', {
          'createdAt': DateTime.now().millisecondsSinceEpoch,
        });
        final visited = <String>{};
        String? currentShelf;
        for (final (i, code) in (route ?? cart.keys.toList()).indexed) {
          final p = await t.query(
            'products',
            where: 'code=?',
            whereArgs: [code],
          );
          if (p.isEmpty) throw Fault.changed;
          final shelf = p.single['shelf'] as String;
          if (route != null && currentShelf != shelf && !visited.add(shelf)) {
            throw Fault.invalid;
          }
          currentShelf = shelf;
          // The custom rank belongs to this order; keep the product's priority intact.
          await t.insert('lines', {
            ...p.single,
            'oid': id,
            'need': cart[code],
            if (route != null) 'seq': i + 1,
          });
        }
        return id;
      });
  Future<void> pick(
    int id,
    String code,
    String shelf,
    int n,
    String reason, {
    bool revise = false,
  }) => db.transaction((t) async {
    final rows = await t.rawQuery(
      'SELECT * FROM lines JOIN orders ON oid=id WHERE oid=? AND code=? AND done=0',
      [id, code],
    );
    if (rows.isEmpty) throw Fault.changed;
    final r = rows.single;
    if (revise != (r['got'] != null)) throw Fault.changed;
    if (shelf.trim().toUpperCase() != r['shelf']) throw Fault.shelf;
    if (n < 0 || n > (r['stock'] as int) || n > (r['need'] as int)) {
      throw Fault.amount;
    }
    if (n != r['need'] && reason.trim().isEmpty) throw Fault.reason;
    if (await t.update(
          'lines',
          {'got': n, 'reason': n == r['need'] ? '' : reason.trim()},
          where: 'oid=? AND code=?',
          whereArgs: [id, code],
        ) !=
        1) {
      throw Fault.changed;
    }
    await t.insert('pick_events', {
      'oid': id,
      'code': code,
      'kind': revise ? 'revise' : 'pick',
      'at': DateTime.now().millisecondsSinceEpoch,
      'qty': n,
      'previousQty': r['got'],
      'reason': n == r['need'] ? '' : reason.trim(),
    });
  });
  Future<void> finish(int id) => db.transaction((t) async {
    if (await t.update(
          'orders',
          {'done': 1, 'completedAt': DateTime.now().millisecondsSinceEpoch},
          where: 'id=? AND done=0',
          whereArgs: [id],
        ) ==
        0) {
      return;
    }
    for (final r in await t.query('lines', where: 'oid=?', whereArgs: [id])) {
      if (r['got'] == null ||
          await t.rawUpdate(
                'UPDATE products SET stock=stock-? WHERE code=? AND stock=?',
                [r['got'], r['code'], r['stock']],
              ) !=
              1) {
        throw Fault.changed;
      }
    }
    await t.insert('pick_events', {
      'oid': id,
      'kind': 'finish',
      'at': DateTime.now().millisecondsSinceEpoch,
    });
  });
  Future<void> cancel(int id) => db.transaction((t) async {
    final changed = await t.update(
      'orders',
      {'done': 2},
      where: 'id=? AND done=0',
      whereArgs: [id],
    );
    if (changed == 1) {
      await t.insert('pick_events', {
        'oid': id,
        'kind': 'cancel',
        'at': DateTime.now().millisecondsSinceEpoch,
      });
    }
  });
}
