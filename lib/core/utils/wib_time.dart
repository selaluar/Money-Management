/// Utilitas waktu WIB (UTC+7).
///
/// Seluruh waktu transaksi disimpan sebagai epoch milidetik (UTC asli).
/// Untuk ditampilkan dan dihitung per-hari, waktu dikonversi menjadi
/// "wall clock" WIB yang direpresentasikan sebagai [DateTime] ber-flag UTC
/// (field year/month/day/hour-nya adalah jam dinding WIB). Dengan cara ini
/// perhitungan tidak bergantung pada zona waktu yang disetel di perangkat.
class WibTime {
  WibTime._();

  static const Duration offset = Duration(hours: 7);
  static const int _dayMs = 86400000;

  /// Override untuk pengujian.
  static DateTime Function() clock = DateTime.now;

  /// Waktu sekarang dalam jam dinding WIB.
  static DateTime now() => clock().toUtc().add(offset);

  /// Tanggal hari ini (00:00 WIB).
  static DateTime today() => dateOnly(now());

  /// Membuat jam dinding WIB.
  static DateTime wall(int year,
          [int month = 1, int day = 1, int hour = 0, int minute = 0, int second = 0]) =>
      DateTime.utc(year, month, day, hour, minute, second);

  /// Memotong menjadi tanggal saja (00:00).
  static DateTime dateOnly(DateTime wall) =>
      DateTime.utc(wall.year, wall.month, wall.day);

  /// Jam dinding WIB -> epoch milidetik.
  static int toEpoch(DateTime wall) => DateTime.utc(wall.year, wall.month,
              wall.day, wall.hour, wall.minute, wall.second, wall.millisecond)
          .subtract(offset)
          .millisecondsSinceEpoch;

  /// Epoch milidetik -> jam dinding WIB.
  static DateTime fromEpoch(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).add(offset);

  /// Nomor hari (sejak epoch) menurut kalender WIB.
  static int dayNumber(int epochMs) => (epochMs + offset.inMilliseconds) ~/ _dayMs;

  /// Nomor hari dari tanggal WIB.
  static int dayNumberOfDate(DateTime wallDate) =>
      DateTime.utc(wallDate.year, wallDate.month, wallDate.day)
          .millisecondsSinceEpoch ~/
      _dayMs;

  /// Tanggal WIB dari nomor hari.
  static DateTime dateOfDayNumber(int day) =>
      DateTime.fromMillisecondsSinceEpoch(day * _dayMs, isUtc: true);

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static DateTime addDays(DateTime wallDate, int days) =>
      DateTime.utc(wallDate.year, wallDate.month, wallDate.day + days);

  static int daysInMonth(int year, int month) =>
      DateTime.utc(year, month + 1, 0).day;
}
