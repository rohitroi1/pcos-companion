import 'package:intl/intl.dart';

/// Date formatting and cycle calculation helpers.
abstract final class DateHelpers {
  static final DateFormat _fullDateFormat = DateFormat('MMM d, yyyy');
  static final DateFormat _shortDateFormat = DateFormat('MMM d');
  static final DateFormat _timeFormat = DateFormat('h:mm a');
  static final DateFormat _isoDateFormat = DateFormat('yyyy-MM-dd');

  /// Formats a date as `Nov 29, 2026`.
  static String formatDate(DateTime date) => _fullDateFormat.format(date);

  /// Formats a date as `Nov 29`.
  static String formatShortDate(DateTime date) => _shortDateFormat.format(date);

  /// Formats time as `8:30 PM`.
  static String formatTime(DateTime date) => _timeFormat.format(date);

  /// Formats a date as `2026-11-29` for Firestore document keys.
  static String formatIsoDate(DateTime date) => _isoDateFormat.format(date);

  /// Returns whole calendar days between [a] and [b] (b - a).
  static int daysBetween(DateTime a, DateTime b) {
    final from = DateTime(a.year, a.month, a.day);
    final to = DateTime(b.year, b.month, b.day);
    return to.difference(from).inDays;
  }

  /// Returns true if [date] falls on today's local calendar date.
  static bool isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  /// Returns true if [date] is within the current Monday–Sunday week.
  static bool isThisWeek(DateTime date) {
    final weekDates = getWeekDates(DateTime.now());
    final target = DateTime(date.year, date.month, date.day);
    return weekDates.any(
      (d) => d.year == target.year && d.month == target.month && d.day == target.day,
    );
  }

  /// Returns the 7 dates (Monday through Sunday) for the week containing [date].
  static List<DateTime> getWeekDates(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    final monday = normalized.subtract(Duration(days: normalized.weekday - 1));
    return List.generate(7, (index) => monday.add(Duration(days: index)));
  }

  /// Returns the 1-based cycle day given [periodStart] and [current] date.
  static int getCycleDay(DateTime periodStart, DateTime current) {
    final diff = daysBetween(periodStart, current);
    return diff >= 0 ? diff + 1 : 1;
  }
}
