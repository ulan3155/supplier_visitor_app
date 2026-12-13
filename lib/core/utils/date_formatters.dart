import 'package:intl/intl.dart';

class DateFormatters {
  const DateFormatters._();

  static final DateFormat _date = DateFormat('dd MMM yyyy');
  static final DateFormat _dateShort = DateFormat('dd/MM/yyyy');
  static final DateFormat _time = DateFormat('HH:mm');
  static final DateFormat _dateTime = DateFormat('dd MMM yyyy, HH:mm');
  static final DateFormat _dayHeading = DateFormat('EEEE, dd MMM yyyy');

  static String date(DateTime dt) => _date.format(dt.toLocal());
  static String dateShort(DateTime dt) => _dateShort.format(dt.toLocal());
  static String time(DateTime dt) => _time.format(dt.toLocal());
  static String dateTime(DateTime dt) => _dateTime.format(dt.toLocal());
  static String dayHeading(DateTime dt) => _dayHeading.format(dt.toLocal());

  static bool isSameDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }

  /// Formats elapsed duration cleanly for tabular monospace counters.
  static String duration(Duration d) {
    if (d.isNegative) return '0m';
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    if (hours >= 24) {
      final days = d.inDays;
      final remHours = hours.remainder(24);
      return '${days}h ${remHours}j ${minutes}m';
    }
    if (hours > 0) {
      return '${hours}j ${minutes.toString().padLeft(2, '0')}m';
    }
    return '${minutes}m';
  }

  /// Evaluates whether an active (`dipinjam`) visit is overstay:
  /// either elapsed >= [overstayHours] or crossed calendar day.
  static bool isOverstay({
    required DateTime checkInAt,
    required bool isActive,
    required int overstayHours,
    DateTime? now,
  }) {
    if (!isActive) return false;
    final reference = (now ?? DateTime.now()).toLocal();
    final start = checkInAt.toLocal();
    if (!isSameDay(start, reference) && reference.isAfter(start)) {
      return true;
    }
    return reference.difference(start).inMinutes >= overstayHours * 60;
  }
}
