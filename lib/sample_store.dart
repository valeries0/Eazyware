import 'repository.dart';

/// The demo uses its own database. Each row groups related products.
const _assortment = {
  'Văn phòng phẩm / Stationery': [
    'Bút bi / Ballpoint pen',
    'Bút dạ / Marker',
    'Bút chì / Pencil',
    'Bút nhớ / Highlighter',
    'Sổ tay / Notebook',
    'Giấy A4 / A4 paper',
    'Giấy ghi chú / Sticky notes',
    'Phong bì / Envelopes',
    'Dập ghim / Stapler',
    'Kẹp giấy / Paper clips',
    'Băng keo / Tape',
    'Kéo / Scissors',
  ],
  'Đồ gia dụng / Home': [
    'Ly sứ / Mug',
    'Bình nước / Water bottle',
    'Hộp cơm / Lunch box',
    'Bát gốm / Bowl',
    'Đèn bàn / Desk lamp',
    'Quạt mini / Mini fan',
    'Đồng hồ / Clock',
    'Đèn ngủ / Night light',
    'Khăn bếp / Kitchen towel',
    'Găng tay / Gloves',
    'Móc treo / Hanger',
    'Thảm / Mat',
  ],
  'Thực phẩm khô / Pantry': [
    'Trà xanh / Green tea',
    'Cà phê / Coffee',
    'Ca cao / Cocoa',
    'Trà sen / Lotus tea',
    'Bánh quy / Cookies',
    'Hạt điều / Cashews',
    'Hạnh nhân / Almonds',
    'Nho khô / Raisins',
    'Gạo lứt / Brown rice',
    'Yến mạch / Oats',
    'Mì Ý / Spaghetti',
    'Đậu đỏ / Red beans',
  ],
  'Thể thao / Sports': [
    'Bóng đá / Football',
    'Bóng rổ / Basketball',
    'Bóng tennis / Tennis ball',
    'Cầu lông / Shuttlecock',
    'Vợt / Racket',
    'Dây nhảy / Jump rope',
    'Tạ tay / Dumbbell',
    'Thảm yoga / Yoga mat',
    'Khăn tập / Gym towel',
    'Túi thể thao / Kit bag',
    'Tất / Socks',
    'Băng trán / Headband',
  ],
};

/// Two additional items on every rack. Keep the existing SKU codes and routes.
const _extras = {
  'A-01': (
    'Thiết bị ngoại vi / Peripherals',
    [
      ('KB', 'Bàn phím 68 phím / 68-key keyboard'),
      ('MS', 'Chuột dọc 1600 DPI / Vertical mouse 1600 DPI'),
    ],
  ),
  'A-02': (
    'Lưu trữ và cổng nối / Storage and hubs',
    [
      ('CB', 'Cáp SSD 10 Gbps / SSD cable 10 Gbps'),
      ('CB', 'Cáp OTG 15 cm / OTG cable 15 cm'),
    ],
  ),
  'A-03': (
    'Nguồn di động / Portable power',
    [
      ('CH', 'Sạc GaN 65 W / GaN charger 65 W'),
      ('CB', 'Cáp bện 100 W / Braided cable 100 W'),
    ],
  ),
  'A-04': (
    'Ghi hình và âm thanh / Recording and audio',
    [
      ('HD', 'Tai nghe kiểm âm 32 Ω / Studio headphones 32 Ω'),
      ('CB', 'Cáp mic XLR 3 m / XLR mic cable 3 m'),
    ],
  ),
  'B-01': (
    'Chơi game / Gaming',
    [
      ('MS', 'Chuột RGB 8000 DPI / RGB mouse 8000 DPI'),
      ('KB', 'Bàn phím RGB 87 phím / RGB keyboard 87 keys'),
    ],
  ),
  'B-02': (
    'Cáp dữ liệu / Data cables',
    [
      ('CB', 'Cáp Cat 6 5 m / Cat 6 cable 5 m'),
      ('CB', 'Cáp DisplayPort 2 m / DisplayPort cable 2 m'),
    ],
  ),
  'B-03': (
    'Đàm thoại / Voice chat',
    [
      ('HD', 'Tai nghe USB 7.1 / USB headset 7.1'),
      ('HD', 'Tai nghe một bên BT 5.3 / Mono headset BT 5.3'),
    ],
  ),
  'B-04': (
    'Phụ kiện laptop / Laptop accessories',
    [
      ('CH', 'Sạc du lịch 45 W / Travel charger 45 W'),
      ('CB', 'Cáp chuyển VGA 20 cm / VGA adapter cable 20 cm'),
    ],
  ),
  'C-01': (
    'Sạc và nguồn / Chargers and power',
    [
      ('CH', 'Sạc xe hơi 30 W / Car charger 30 W'),
      ('CH', 'Sạc hai cổng 40 W / Dual charger 40 W'),
    ],
  ),
  'C-02': (
    'Nghe nhạc / Music',
    [
      ('HD', 'Tai nghe mở 80 Ω / Open headphones 80 Ω'),
      ('CB', 'Cáp AUX 3.5 mm / AUX cable 3.5 mm'),
    ],
  ),
  'C-03': (
    'Góc làm việc / Workstations',
    [
      ('CH', 'Sạc màn hình 90 W / Monitor charger 90 W'),
      ('CB', 'Cáp HDMI 8K 2 m / HDMI 8K cable 2 m'),
    ],
  ),
  'C-04': (
    'Thiết bị văn phòng / Office equipment',
    [
      ('MS', 'Chuột im lặng 95 g / Silent mouse 95 g'),
      ('KB', 'Bàn phím số 19 phím / Numeric keypad 19 keys'),
    ],
  ),
  'D-01': (
    'Bút viết / Pens and pencils',
    [
      ('D41', 'Bút gel xanh 0.5 mm / Blue gel pen 0.5 mm'),
      ('D41', 'Bút chì bấm 0.7 mm / Mechanical pencil 0.7 mm'),
    ],
  ),
  'D-02': (
    'Giấy và sổ / Paper and notebooks',
    [
      ('D45', 'Sổ chấm A5 120 trang / A5 dot journal 120 pages'),
      ('D45', 'Giấy ảnh A6 50 tờ / A6 photo paper 50 sheets'),
    ],
  ),
  'D-03': (
    'Lưu hồ sơ / Filing',
    [
      ('D45', 'Bìa còng A4 5 cm / A4 binder 5 cm'),
      ('D45', 'Túi hồ sơ A5 10 cái / A5 file pockets 10 pcs'),
    ],
  ),
  'D-04': (
    'Đóng gói / Packaging',
    [
      ('D49', 'Dao rọc giấy 18 mm / Box cutter 18 mm'),
      ('D49', 'Kéo cắt vải 24 cm / Fabric scissors 24 cm'),
    ],
  ),
  'E-01': (
    'Đồ dùng ăn uống / Tableware',
    [
      ('E53', 'Cốc giữ nhiệt 450 ml / Thermal cup 450 ml'),
      ('E53', 'Ấm trà thủy tinh 1 L / Glass teapot 1 L'),
    ],
  ),
  'E-02': (
    'Chiếu sáng / Lighting',
    [
      ('E57', 'Bóng LED E27 9 W / LED bulb E27 9 W'),
      ('E57', 'Đèn đọc sách 5 W / Reading lamp 5 W'),
    ],
  ),
  'E-03': (
    'Tiện ích gia đình / Home essentials',
    [
      ('E61', 'Khay tre 30 cm / Bamboo tray 30 cm'),
      ('E61', 'Khăn tay 30×50 cm / Hand towel 30×50 cm'),
    ],
  ),
  'E-04': (
    'Sắp xếp và vệ sinh / Storage and cleaning',
    [
      ('E61', 'Giỏ đựng đồ 12 L / Storage basket 12 L'),
      ('E61', 'Túi giặt 40×50 cm / Laundry bag 40×50 cm'),
    ],
  ),
  'F-01': (
    'Đồ uống / Beverages',
    [
      ('F65', 'Matcha 50 g / Matcha powder 50 g'),
      ('F65', 'Cà phê Arabica 250 g / Arabica coffee 250 g'),
    ],
  ),
  'F-02': (
    'Bánh và hạt / Biscuits and nuts',
    [
      ('F69', 'Bánh yến mạch 180 g / Oat cookies 180 g'),
      ('F69', 'Hạt mắc ca 200 g / Macadamia nuts 200 g'),
    ],
  ),
  'F-03': (
    'Bữa sáng / Breakfast',
    [
      ('F73', 'Ngũ cốc 350 g / Granola 350 g'),
      ('F73', 'Hạt chia 100 g / Chia seeds 100 g'),
    ],
  ),
  'F-04': (
    'Ngũ cốc và đậu / Grains and beans',
    [
      ('F73', 'Hạt diêm mạch 500 g / Quinoa 500 g'),
      ('F73', 'Đậu gà 1 kg / Chickpeas 1 kg'),
    ],
  ),
  'G-01': (
    'Môn bóng / Ball sports',
    [
      ('G77', 'Bóng chuyền số 5 / Volleyball size 5'),
      ('G77', 'Bóng futsal số 4 / Futsal ball size 4'),
    ],
  ),
  'G-02': (
    'Dụng cụ tập / Training gear',
    [
      ('G81', 'Dây kháng lực 15 kg / Resistance band 15 kg'),
      ('G81', 'Tạ cổ chân 1 kg / Ankle weight 1 kg'),
    ],
  ),
  'G-03': (
    'Thể hình / Fitness',
    [
      ('G81', 'Tạ ấm 8 kg / Kettlebell 8 kg'),
      ('G81', 'Con lăn 33 cm / Foam roller 33 cm'),
    ],
  ),
  'G-04': (
    'Phụ kiện chạy bộ / Running accessories',
    [
      ('G85', 'Đai chạy bộ 1 L / Running belt 1 L'),
      ('G85', 'Băng cổ tay 8 cm / Wristband 8 cm'),
    ],
  ),
};

Future<void> seedDemo(
  Repository repo, {
  Map<String, String> initialPrefs = const {},
}) => repo.db.transaction((t) async {
  if ((await t.query('orders', limit: 1)).isNotEmpty) return;
  for (final e in initialPrefs.entries) {
    await t.insert('prefs', {'key': e.key, 'value': e.value});
  }
  const groups = {
    'A': 'Thiết bị điện tử / Electronics',
    'B': 'Phụ kiện máy tính / Computer accessories',
    'C': 'Thiết bị cá nhân / Personal devices',
  };
  for (final entry in groups.entries) {
    await t.update(
      'warehouse_rows',
      {'note': entry.value},
      where: 'code=?',
      whereArgs: [entry.key],
    );
  }
  int seq = 40;
  for (final (index, entry) in _assortment.entries.indexed) {
    final row = 'DEFG'[index];
    await t.insert('warehouse_rows', {'code': row, 'note': entry.key});
    for (final (i, name) in entry.value.indexed) {
      final position = i ~/ 3 + 1;
      final shelf = '$row-0$position';
      if (i % 3 == 0) {
        await t.insert('racks', {
          'code': shelf,
          'rowCode': row,
          'position': position,
        });
      }
      await t.insert('products', {
        'code': '$row${++seq}',
        'shelf': shelf,
        'seq': seq,
        'name': name,
        'stock': seq * 13 % 37,
        'level': 1 + i % 4,
        'bin': 1 + i % 3,
      });
    }
  }
  final extras = t.batch();
  for (final entry in _extras.entries) {
    final rack = entry.key;
    final (category, items) = entry.value;
    final lot = rack.replaceFirst('-0', '');
    final labels = category.split(' / ');
    extras.update(
      'racks',
      {'note': '${labels.first} · Lô $lot / ${labels.last} · Lot $lot'},
      where: 'code=?',
      whereArgs: [rack],
    );
    for (final (index, (icon, name)) in items.indexed) {
      final code = '${rack[0]}${++seq}';
      // The original assortment on every rack leaves these two slots free.
      extras.insert('products', {
        'code': code,
        'name': name,
        'shelf': rack,
        'seq': seq,
        'level': index + 1,
        'bin': 4,
        'stock': seq * 17 % 43,
      });
      extras.insert('product_art', {'code': code, 'avatar': icon});
    }
  }
  await extras.commit(noResult: true);
  final products = await t.query('products', orderBy: 'seq');
  final balance = [for (final p in products) p['stock'] as int];
  final now = DateTime.now();
  final batch = t.batch();
  // Work backwards from current balances to reconstruct each order's snapshot.
  for (int i = 0; i < 210; i++) {
    final id = 210 - i;
    final startToday = DateTime(now.year, now.month, now.day);
    final at = i < 6
        ? now.millisecondsSinceEpoch -
              (now.difference(startToday).inMilliseconds * i ~/ 7)
        : now
              .subtract(
                Duration(days: i < 20 ? i - 5 : i * 2 - 24, minutes: i % 53),
              )
              .millisecondsSinceEpoch;
    batch.insert('orders', {
      'id': id,
      'done': 1,
      'createdAt': at - 900000,
      'completedAt': at,
    });
    int line = 0;
    for (final j in {
      i < 15
          ? 1
          : i < 50
          ? 41
          : 65,
      i % 3 == 0 ? 0 : 70,
      (i * 17 + 12) % products.length,
      (i * 13 + 56) % products.length,
    }) {
      final p = products[j];
      final need = 2 + (i + j * 3) % 8;
      final got = need - (line == 0 && i % 4 == 0 ? 2 : 0);
      final reason = need == got ? '' : 'Hư hỏng / Damaged';
      balance[j] += got;
      batch.insert('lines', {
        ...p,
        'stock': balance[j],
        'oid': id,
        'need': need,
        'got': got,
        'reason': reason,
      });
      batch.insert('pick_events', {
        'oid': id,
        'code': p['code'],
        'at': at - 300000 + (line++) * 60000,
        'qty': got,
        'reason': reason,
        'kind': 'pick',
      });
    }
    batch.insert('pick_events', {'oid': id, 'at': at, 'kind': 'finish'});
  }
  await batch.commit(noResult: true);
});
