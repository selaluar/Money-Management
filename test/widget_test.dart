import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:moneydaily/data/db/app_database.dart';
import 'package:moneydaily/main.dart';
import 'package:moneydaily/state/app_state.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets('MoneyDaily merender layar utama tanpa overflow pada layar kecil',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final db = AppDatabase(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    final appState = AppState(database: db);
    await tester.runAsync(() => appState.init());

    await tester.pumpWidget(MoneyDailyApp(appState: appState));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();

    expect(find.text('MoneyDaily'), findsOneWidget);
    expect(find.text('Saldo Saat Ini'), findsOneWidget);
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget);
    expect(find.text('Statistik'), findsOneWidget);
    expect(find.text('Pengaturan'), findsOneWidget);

    // Pindah ke tab Riwayat, Statistik, Pengaturan
    await tester.tap(find.text('Riwayat'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(find.text('Riwayat Transaksi'), findsOneWidget);

    await tester.tap(find.text('Statistik'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(find.text('Laporan & Statistik'), findsOneWidget);

    await tester.tap(find.text('Pengaturan'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(find.text('Saldo Awal'), findsOneWidget);

    await tester.runAsync(() => db.close());
  });
}
