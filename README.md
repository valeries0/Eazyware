# Eazyware Management

Eazyware guides a worker through picking a customer order on a single device. It groups products by shelf, checks each shelf by QR or manual entry and records shortages. It deducts the collected units once, when the worker completes the order.

[Android demo APK and checksum](https://github.com/valeries0/Eazyware/releases/tag/v2.4.0) · [Flutter source](lib/) · [Tests](test/)

<p>
  <img src="docs/screenshots/04-home.png" width="23%" alt="English demo dashboard">
  <img src="docs/screenshots/17-route.png" width="23%" alt="Picking route with two racks">
  <img src="docs/screenshots/28-rack.png" width="23%" alt="Rack B-02 with level 1 bin 1 highlighted">
  <img src="docs/screenshots/32-completed.png" width="23%" alt="Order completed with six of eight units">
</p>

## Try a sample order

In Settings, select English and choose **Explore demo warehouse → Open demo**. Vietnamese is also available. The demo includes 144 products on 28 racks. It has its own SQLite database, history and preferences. Open it again from Settings after restarting.

1. On Home, tap **New order**. Enter the quantities below and select **View route**. Keep the default order and tap **Start picking**.
2. Scan [B-02](docs/B-02.svg) for the keyboard to see the incorrect shelf warning. Scan [A-01](docs/A-01.svg) or type the shelf code. Confirm two keyboards.
3. Confirm A-01 again. Try four mice, then correct the count to three and select **Not enough stock**.
4. Restart and reopen the demo. The next line is the USB cable. Open the 3D view to find B-02, level 1, bin 1. Confirm the rack and pick one cable.
5. Complete the order and reopen its summary. On the initial demo dataset, warehouse stock falls from 2,450 to 2,444 and stays there.

| SKU | Rack | Initial stock | Requested | Picked | Missing | Final stock |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| KB01 | A-01 | 12 | 2 | 2 | 0 | 10 |
| MS02 | A-01 | 3 | 5 | 3 | 2 | 0 |
| CB03 | B-02 | 24 | 1 | 1 | 0 | 23 |

## Features

- Search by name, product code, rack or category. Assign images, pick priorities and bin positions.
- Manage rows and racks, rotate the 3D layout and inspect the target bin. The map uses logical rack positions.
- Reorder stops or products within a stop, resume confirmed work and review completed orders.
- Compare demand by week, month or year. Export PDF stock count sheets and dispatch slips.
- Export or restore a local JSON backup in Settings. Import replaces the selected warehouse after confirmation. Demo and main files are separate. Backups are unencrypted.

## Development

The project uses Flutter 3.50.4, Dart 3.14.4 and SQLite. Use JDK 17 and an Android SDK for Android builds. A native iOS build requires macOS and Xcode.

```sh
flutter pub get
flutter analyze
flutter test
flutter test tool/ios_widgets.dart
flutter run
```

The Android demo is a debug APK tested on an Android 14 emulator. The separate Flutter iOS target test exercises the shared widgets with manual shelf entry on Linux. Native iOS integration is unverified.

The PDF forms use [Liberation Sans](assets/slips/LICENSE).
