import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show compute;

import 'repository.dart';

// Only these tables and columns may reach the database. Order respects FKs.
const _columns = {
  'warehouse_rows': 'code note',
  'racks': 'code rowCode position note',
  'products': 'code name shelf stock seq level bin',
  'product_art': 'code avatar',
  'orders': 'id done createdAt completedAt',
  'lines': 'oid code name shelf seq stock need got reason level bin',
  'pick_events': 'id oid code at qty previousQty reason kind',
  'prefs': 'key value',
};
const maxBackupSize = 64 * 1024 * 1024;
const _format = 'eazyware-v1';

enum BackupIssue { tooLarge, invalid }

typedef _Tables = Map<String, List<RecordMap>>;

void _check(bool ok) {
  if (!ok) throw BackupIssue.invalid;
}

class WarehouseBackup {
  final _Tables _tables;
  final DateTime created;
  final bool demo;
  WarehouseBackup._(this._tables, this.created, this.demo);
  int get products => _tables['products']!.length;
  int get racks => _tables['racks']!.length;
  int get orders => _tables['orders']!.length;
  bool get active => _tables['orders']!.any((o) => o['done'] == 0);

  static Future<Uint8List> export(Repository repo, {bool demo = false}) async {
    final tables = await repo.db.transaction(
      (tx) async => {
        for (final entry in _columns.entries)
          entry.key: await tx.query(entry.key, columns: entry.value.split(' ')),
      },
    );
    return compute(_encode, (tables, demo));
  }

  static Uint8List _encode((_Tables, bool) input) {
    final (tables, demo) = input;
    tables['product_art'] = [
      for (final row in tables['product_art']!)
        if (row['avatar'] is Uint8List)
          {
            ...row,
            'avatar': {'png': base64Encode(row['avatar'])},
          }
        else
          row,
    ];
    final data = {
      'format': demo ? 'eazyware-demo-v1' : _format,
      'created': DateTime.now().toUtc().toIso8601String(),
      'tables': tables,
    };
    final digest = sha256.convert(JsonUtf8Encoder().convert(data));
    final bytes = JsonUtf8Encoder().convert({
      'sha256': digest.toString(),
      'data': data,
    });
    if (bytes.length > maxBackupSize) throw BackupIssue.tooLarge;
    return bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  }

  static Future<WarehouseBackup> parse(Uint8List bytes) async {
    if (bytes.length > maxBackupSize) throw BackupIssue.tooLarge;
    try {
      return await compute(_decode, bytes);
    } catch (_) {
      throw BackupIssue.invalid;
    }
  }

  static WarehouseBackup _decode(Uint8List bytes) {
    final root = jsonDecode(utf8.decode(bytes)) as RecordMap;
    final data = root['data'] as RecordMap;
    _check(
      const {_format, 'eazyware-demo-v1'}.contains(data['format']) &&
          root['sha256'] ==
              sha256.convert(JsonUtf8Encoder().convert(data)).toString(),
    );
    final raw = data['tables'] as RecordMap;
    _check(raw.length == _columns.length);
    final tables = <String, List<RecordMap>>{};
    for (final entry in _columns.entries) {
      final keys = entry.value.split(' ');
      final rows = (raw[entry.key] as List).cast<RecordMap>().toList();
      tables[entry.key] = rows;
      for (final row in rows) {
        _check(row.length == keys.length && keys.every(row.containsKey));
        for (final key in keys) {
          final v = row[key];
          if (v == null &&
              const {
                'level',
                'bin',
                'got',
                'reason',
                'createdAt',
                'completedAt',
                'qty',
                'previousQty',
              }.contains(key)) {
            continue;
          }
          switch (key) {
            case 'id':
            case 'oid':
            case 'position':
              _check(v is int && v > 0);
            case 'stock':
            case 'seq':
            case 'got':
            case 'qty':
            case 'previousQty':
              _check(v is int && valid(v));
            case 'need':
              _check(v is int && valid(v) && v > 0);
            case 'done':
              _check(v is int && v >= 0 && v <= 2);
            case 'level':
            case 'bin':
              _check(v is int && v >= 1 && v <= 4);
            case 'createdAt':
            case 'completedAt':
            case 'at':
              _check(v is int && v >= 0 && v < 253402300800000);
            case 'avatar':
              if (v is Map) {
                final image = base64Decode(v['png']);
                _check(
                  image.length >= 24 &&
                      image.length <= 512 * 1024 &&
                      ByteData.sublistView(image).getUint32(0) == 0x89504e47,
                );
                for (final offset in [16, 20]) {
                  final size = ByteData.sublistView(image).getUint32(offset);
                  _check(size > 0 && size <= 320);
                }
                row[key] = image;
              } else {
                _check(v is String && v.isNotEmpty);
              }
            case 'note':
            case 'reason':
              _check(v is String);
            case 'code' when entry.key == 'pick_events' && v == null:
              break;
            default:
              _check(v is String && v.trim().isNotEmpty);
          }
        }
      }
    }
    final backup = WarehouseBackup._(
      tables,
      DateTime.parse(data['created']).toLocal(),
      data['format'] == 'eazyware-demo-v1',
    );
    _check(backup.racks > 0 && backup.products > 0);
    final orders = tables['orders']!;
    _check(orders.where((r) => r['done'] == 0).length <= 1);
    final states = {for (final o in orders) o['id']: o['done']};
    final pending = states.keys.toSet();
    final racks = {for (final r in tables['racks']!) r['code']};
    final products = {for (final p in tables['products']!) p['code']: p};
    _check(products.values.every((p) => racks.contains(p['shelf'])));
    for (final line in tables['lines']!) {
      final id = line['oid'];
      pending.remove(id);
      final got = line['got'];
      _check(
        got == null
            ? states[id] != 1
            : got <= line['need'] && got <= line['stock'],
      );
      if (states[id] == 0) {
        final p = products[line['code']];
        _check(
          p != null &&
              p['stock'] == line['stock'] &&
              p['shelf'] == line['shelf'],
        );
      }
    }
    _check(pending.isEmpty);
    final lines = {for (final l in tables['lines']!) (l['oid'], l['code']): l};
    for (final event in tables['pick_events']!) {
      final id = event['oid'];
      final kind = event['kind'];
      if (kind == 'finish' || kind == 'cancel') {
        _check(states[id] == (kind == 'finish' ? 1 : 2));
      } else {
        final line = lines[(id, event['code'])];
        final qty = event['qty'];
        _check(
          (kind == 'pick' || kind == 'revise') &&
              line != null &&
              qty is int &&
              qty <= line['stock'] &&
              qty <= line['need'],
        );
      }
    }
    return backup;
  }

  // SQLite also verifies uniqueness, references and CHECK constraints. A failed
  // insert rolls back all deletes and inserts, including preferences and images.
  Future<void> restore(Repository repo, {bool destinationDemo = false}) =>
      repo.db.transaction((tx) async {
        _check(demo == destinationDemo);
        final batch = tx.batch();
        for (final name in _columns.keys.toList().reversed) {
          batch.delete(name);
        }
        for (final name in _columns.keys) {
          for (final row in _tables[name]!) {
            batch.insert(name, row);
          }
        }
        await batch.commit(noResult: true);
      });
}
