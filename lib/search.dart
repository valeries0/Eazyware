/// Only for human search. QR and SKU identity checks keep their original codes.
const _groups = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};
final _fold = {
  for (final e in _groups.entries)
    for (final c in e.value.split('')) c: e.key,
};

extension WarehouseSearch on String {
  String get searchKey =>
      trim().toLowerCase().replaceAllMapped(RegExp(r'[à-ỹ\u0300-\u036f]'), (m) {
        final c = m[0]!;
        final k = c.codeUnitAt(0);
        return k >= 0x300 && k <= 0x36f ? '' : _fold[c] ?? c;
      });
}
