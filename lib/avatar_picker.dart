import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'brand.dart';

typedef AvatarLabel = String Function(String vi, String en);

const _icons = {
  'KB': ('Bàn phím', 'Keyboard'),
  'MS': ('Chuột', 'Mouse'),
  'HD': ('Tai nghe', 'Headphones'),
  'CB': ('Cáp', 'Cable'),
  'CH': ('Sạc', 'Charger'),
  'PK': ('Kiện hàng', 'Parcel'),
  'D41': ('Bút', 'Pen'),
  'D45': ('Sách', 'Book'),
  'D49': ('Kéo', 'Scissors'),
  'E53': ('Cốc', 'Mug'),
  'E57': ('Đèn', 'Light'),
  'E61': ('Gia dụng', 'Home'),
  'F65': ('Đồ uống', 'Beverage'),
  'F69': ('Bánh', 'Cookie'),
  'F73': ('Thực phẩm', 'Food'),
  'G77': ('Bóng đá', 'Football'),
  'G81': ('Tạ', 'Weight'),
  'G85': ('Thể thao', 'Sports'),
};

Future<String?> chooseAvatar(
  BuildContext context,
  AvatarLabel t,
  Object? current,
) => showModalBottomSheet<String>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (ctx) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        children: [
          Text(
            t('Đại diện sản phẩm', 'Product image'),
            style: Theme.of(ctx).textTheme.titleMedium,
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(t('Chọn ảnh từ thư viện', 'Choose from gallery')),
            onTap: () => Navigator.pop(ctx, 'photo'),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final entry in _icons.entries)
                IconButton(
                  tooltip: t(entry.value.$1, entry.value.$2),
                  style: IconButton.styleFrom(
                    padding: const EdgeInsets.all(4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    side: current == entry.key
                        ? BorderSide(
                            color: Theme.of(ctx).colorScheme.primary,
                            width: 2,
                          )
                        : null,
                  ),
                  icon: ProductArt(code: entry.key, size: 44),
                  onPressed: () => Navigator.pop(ctx, entry.key),
                ),
            ],
          ),
          ListTile(
            leading: const Icon(Icons.auto_awesome_outlined),
            title: Text(
              t('Tự động theo mã sản phẩm', 'Automatic by product code'),
            ),
            trailing: current == null ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(ctx, 'auto'),
          ),
        ],
      ),
    ),
  ),
);

// Re-encode a single frame to strip metadata and bound SQLite storage.
Future<Object?> pickThumbnail() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 320,
    maxHeight: 320,
    requestFullMetadata: false,
  );
  if (file == null) return null;
  if (await file.length() > 4 * 1024 * 1024) throw const FormatException();
  final buffer = await ui.ImmutableBuffer.fromUint8List(
    await file.readAsBytes(),
  );
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (w, h) {
      if (w <= 320 && h <= 320) return const ui.TargetImageSize();
      return w >= h
          ? const ui.TargetImageSize(width: 320)
          : const ui.TargetImageSize(height: 320);
    },
  );
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw const FormatException();
      return png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
