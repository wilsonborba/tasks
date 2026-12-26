/// Client-side recurrence engine helpers and horizon key/range calculations
/// aligned with `tasks_api` T2.19 and T2.20.
library;

import 'package:flutter/foundation.dart';

import '../models/schedule_models.dart';
import '../models/task_models.dart';

/// Inclusive UTC date window representing one horizon slice.
@immutable
class HorizonDateRange {
  const HorizonDateRange({
    required this.horizon,
    required this.horizonKey,
    required this.start,
    required this.end,
  });

  final TaskHorizon horizon;
  final String horizonKey;
  final DateTime start;
  final DateTime end;

  bool contains(DateTime candidate) {
    final DateTime utc = candidate.toUtc();
    return !utc.isBefore(start) && !utc.isAfter(end);
  }
}

/// Pure deterministic helpers for flexible schedules (interval, custom date
/// lists, variable-gap cycles) and planning horizons.
abstract final class RecurrenceEngine {
  /// Validates a [ScheduleSpec] client-side using the same rules as `tasks_api`.
  ///
  /// Returns `null` when valid, or an ASD-STE100 error message when invalid.
  static String? validateSpec(ScheduleSpec spec) {
    switch (spec.mode) {
      case ScheduleMode.none:
        return null;
      case ScheduleMode.single:
        if (spec.startAt == null || parseDateOrDateTime(spec.startAt!) == null) {
          return 'Single schedule mode requires a valid start_at datetime.';
        }
        return null;
      case ScheduleMode.interval:
        if ((spec.everyN ?? 0) < 1) {
          return 'Interval schedules require every_n >= 1.';
        }
        if (spec.unit == null) {
          return 'Interval schedules require a valid unit.';
        }
        if (spec.weekdays != null &&
            spec.weekdays!.any((int d) => d < 1 || d > 7)) {
          return 'Weekdays must use ISO numbers 1 to 7.';
        }
        if (spec.monthDays != null &&
            spec.monthDays!.any((int d) => d < 1 || d > 31)) {
          return 'Month days must be in range 1 to 31.';
        }
        return null;
      case ScheduleMode.customDates:
        final List<String> dates = spec.customDates ?? const <String>[];
        if (dates.isEmpty) {
          return 'Custom dates mode requires at least one date.';
        }
        for (final String entry in dates) {
          if (parseDateOrDateTime(entry) == null) {
            return 'Custom date "$entry" is not a valid ISO date or datetime.';
          }
        }
        return null;
      case ScheduleMode.customCycle:
        final List<int> offsets = spec.cycleOffsets ?? const <int>[];
        if (offsets.isEmpty) {
          return 'Custom cycle mode requires at least one day offset.';
        }
        if (offsets.any((int offset) => offset < 1)) {
          return 'All custom cycle day offsets must be >= 1.';
        }
        if (spec.cycleIndex != null &&
            (spec.cycleIndex! < 0 || spec.cycleIndex! >= offsets.length)) {
          return 'Cycle index is out of bounds for cycle_offsets.';
        }
        return null;
    }
  }

  /// Computes the next scheduled occurrence after [after] (or from [anchor]).
  static DateTime? computeNextOccurrence(
    ScheduleSpec spec, {
    required DateTime anchor,
    DateTime? completedAt,
  }) {
    if (validateSpec(spec) != null) {
      return null;
    }
    final DateTime base = (spec.advanceMode == AdvanceMode.afterCompletion &&
            completedAt != null)
        ? completedAt.toUtc()
        : anchor.toUtc();

    switch (spec.mode) {
      case ScheduleMode.none:
        return null;
      case ScheduleMode.single:
        final DateTime? target = parseDateOrDateTime(spec.startAt!);
        if (target == null) {
          return null;
        }
        if (completedAt != null && !target.isAfter(completedAt.toUtc())) {
          return null;
        }
        return target;
      case ScheduleMode.interval:
        final DateTime start = spec.startAt != null
            ? (parseDateOrDateTime(spec.startAt!) ?? base)
            : base;
        if (completedAt == null && !start.isBefore(base)) {
          return start;
        }
        return _advanceInterval(
          completedAt != null && spec.advanceMode == AdvanceMode.afterCompletion
              ? base
              : (start.isAfter(base) ? start : base),
          everyN: spec.everyN!,
          unit: spec.unit!,
          weekdays: spec.weekdays,
          monthDays: spec.monthDays,
        );
      case ScheduleMode.customDates:
        return _nextCustomDate(
          spec.customDates!,
          after: completedAt?.toUtc() ?? base,
          strictAfter: completedAt != null,
          repeatYearly: spec.repeatYearly == true,
        );
      case ScheduleMode.customCycle:
        final List<int> offsets = spec.cycleOffsets!;
        final int currentIdx = (spec.cycleIndex ?? 0).clamp(0, offsets.length - 1);
        final int nextIdx = _nextCycleIndex(
          currentIdx: currentIdx,
          length: offsets.length,
          loopMode: spec.loopMode ?? LoopMode.restart,
          advance: completedAt != null,
        );
        return base.add(Duration(days: offsets[nextIdx]));
    }
  }

  /// Generates up to [count] upcoming occurrences for calendar previews.
  static List<DateTime> previewOccurrences(
    ScheduleSpec spec, {
    required DateTime from,
    int count = 5,
  }) {
    if (count <= 0 || validateSpec(spec) != null) {
      return const <DateTime>[];
    }
    if (spec.mode == ScheduleMode.none) {
      return const <DateTime>[];
    }

    final List<DateTime> out = <DateTime>[];
    ScheduleSpec currentSpec = spec;
    DateTime cursor = from.toUtc();

    for (int i = 0; i < count; i++) {
      final DateTime? next = computeNextOccurrence(
        currentSpec,
        anchor: cursor,
        completedAt: i == 0 ? null : cursor,
      );
      if (next == null) {
        break;
      }
      out.add(next);
      if (currentSpec.mode == ScheduleMode.single) {
        break;
      }
      cursor = next;
      if (i > 0 && currentSpec.mode == ScheduleMode.customCycle) {
        final int len = currentSpec.cycleOffsets!.length;
        final int nextIndex = _nextCycleIndex(
          currentIdx: (currentSpec.cycleIndex ?? 0).clamp(0, len - 1),
          length: len,
          loopMode: currentSpec.loopMode ?? LoopMode.restart,
          advance: true,
        );
        currentSpec = ScheduleSpec(
          mode: currentSpec.mode,
          startAt: currentSpec.startAt,
          cycleOffsets: currentSpec.cycleOffsets,
          advanceMode: currentSpec.advanceMode,
          loopMode: currentSpec.loopMode,
          cycleIndex: nextIndex,
        );
      }
    }
    return List<DateTime>.unmodifiable(out);
  }

  /// Formats the canonical horizon key matching `tasks_api` conventions:
  /// - `day`: `YYYY-MM-DD`
  /// - `week`: ISO 8601 `YYYY-Www`
  /// - `month`: `YYYY-MM`
  /// - `quarter`: `YYYY-Qn`
  /// - `semester`: `YYYY-H1` or `YYYY-H2`
  /// - `year`: `YYYY`
  static String horizonKeyFor(TaskHorizon horizon, DateTime date) {
    final DateTime d = date.toUtc();
    final String year = d.year.toString().padLeft(4, '0');
    final String month = d.month.toString().padLeft(2, '0');
    final String day = d.day.toString().padLeft(2, '0');
    switch (horizon) {
      case TaskHorizon.day:
        return '$year-$month-$day';
      case TaskHorizon.week:
        final ({int isoYear, int isoWeek}) iso = _isoWeekNumber(d);
        return '${iso.isoYear.toString().padLeft(4, '0')}-W${iso.isoWeek.toString().padLeft(2, '0')}';
      case TaskHorizon.month:
        return '$year-$month';
      case TaskHorizon.quarter:
        final int quarter = ((d.month - 1) ~/ 3) + 1;
        return '$year-Q$quarter';
      case TaskHorizon.semester:
        final int half = d.month <= 6 ? 1 : 2;
        return '$year-H$half';
      case TaskHorizon.year:
        return year;
    }
  }

  /// Returns the inclusive UTC date window for [horizon] around [anchor].
  static HorizonDateRange dateRangeForHorizon(
    TaskHorizon horizon,
    DateTime anchor,
  ) {
    final DateTime d = anchor.toUtc();
    final String key = horizonKeyFor(horizon, d);

    switch (horizon) {
      case TaskHorizon.day:
        final DateTime start = DateTime.utc(d.year, d.month, d.day);
        final DateTime end = DateTime.utc(d.year, d.month, d.day, 23, 59, 59);
        return HorizonDateRange(
          horizon: horizon,
          horizonKey: key,
          start: start,
          end: end,
        );
      case TaskHorizon.week:
        final DateTime monday =
            DateTime.utc(d.year, d.month, d.day).subtract(
          Duration(days: d.weekday - DateTime.monday),
        );
        final DateTime sunday = monday.add(
          const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
        );
        return HorizonDateRange(
          horizon: horizon,
          horizonKey: key,
          start: monday,
          end: sunday,
        );
      case TaskHorizon.month:
        final DateTime start = DateTime.utc(d.year, d.month, 1);
        final int lastDay = daysInMonth(d.year, d.month);
        final DateTime end = DateTime.utc(d.year, d.month, lastDay, 23, 59, 59);
        return HorizonDateRange(
          horizon: horizon,
          horizonKey: key,
          start: start,
          end: end,
        );
      case TaskHorizon.quarter:
        final int startMonth = (((d.month - 1) ~/ 3) * 3) + 1;
        final int endMonth = startMonth + 2;
        final DateTime start = DateTime.utc(d.year, startMonth, 1);
        final DateTime end = DateTime.utc(
          d.year,
          endMonth,
          daysInMonth(d.year, endMonth),
          23,
          59,
          59,
        );
        return HorizonDateRange(
          horizon: horizon,
          horizonKey: key,
          start: start,
          end: end,
        );
      case TaskHorizon.semester:
        final bool firstHalf = d.month <= 6;
        final int startMonth = firstHalf ? 1 : 7;
        final int endMonth = firstHalf ? 6 : 12;
        final DateTime start = DateTime.utc(d.year, startMonth, 1);
        final DateTime end = DateTime.utc(
          d.year,
          endMonth,
          daysInMonth(d.year, endMonth),
          23,
          59,
          59,
        );
        return HorizonDateRange(
          horizon: horizon,
          horizonKey: key,
          start: start,
          end: end,
        );
      case TaskHorizon.year:
        return HorizonDateRange(
          horizon: horizon,
          horizonKey: key,
          start: DateTime.utc(d.year, 1, 1),
          end: DateTime.utc(d.year, 12, 31, 23, 59, 59),
        );
    }
  }

  /// Parses an RFC 3339 datetime or `YYYY-MM-DD` date into a UTC [DateTime].
  static DateTime? parseDateOrDateTime(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final RegExp dateOnly = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
    final RegExpMatch? match = dateOnly.firstMatch(trimmed);
    if (match != null) {
      final int year = int.parse(match.group(1)!);
      final int month = int.parse(match.group(2)!);
      final int day = int.parse(match.group(3)!);
      if (month < 1 || month > 12 || day < 1 || day > daysInMonth(year, month)) {
        return null;
      }
      return DateTime.utc(year, month, day, 2, 0, 0);
    }
    try {
      return DateTime.parse(trimmed).toUtc();
    } catch (_) {
      return null;
    }
  }

  static int daysInMonth(int year, int month) {
    final DateTime nextFirst =
        month == 12 ? DateTime.utc(year + 1, 1, 1) : DateTime.utc(year, month + 1, 1);
    return nextFirst.subtract(const Duration(days: 1)).day;
  }

  static DateTime _advanceInterval(
    DateTime from, {
    required int everyN,
    required IntervalUnit unit,
    List<int>? weekdays,
    List<int>? monthDays,
  }) {
    switch (unit) {
      case IntervalUnit.day:
        return from.add(Duration(days: everyN));
      case IntervalUnit.week:
        if (weekdays != null && weekdays.isNotEmpty) {
          final List<int> sorted = List<int>.from(weekdays)..sort();
          for (final int wd in sorted) {
            if (wd > from.weekday) {
              return from.add(Duration(days: wd - from.weekday));
            }
          }
          final int daysUntilNextWeekStart =
              (7 * everyN) - (from.weekday - sorted.first);
          return from.add(Duration(days: daysUntilNextWeekStart));
        }
        return from.add(Duration(days: 7 * everyN));
      case IntervalUnit.month:
        if (monthDays != null && monthDays.isNotEmpty) {
          final List<int> sorted = List<int>.from(monthDays)..sort();
          final int maxDayCurrent = daysInMonth(from.year, from.month);
          for (final int md in sorted) {
            final int clamped = md.clamp(1, maxDayCurrent);
            if (clamped > from.day) {
              return DateTime.utc(
                from.year,
                from.month,
                clamped,
                from.hour,
                from.minute,
                from.second,
              );
            }
          }
          return _addMonths(from, everyN, preferredDay: sorted.first);
        }
        return _addMonths(from, everyN);
      case IntervalUnit.semester:
        return _addMonths(from, 6 * everyN);
      case IntervalUnit.year:
        return _addMonths(from, 12 * everyN);
    }
  }

  static DateTime _addMonths(
    DateTime dt,
    int months, {
    int? preferredDay,
  }) {
    final int totalMonths = (dt.year * 12) + (dt.month - 1) + months;
    final int targetYear = totalMonths ~/ 12;
    final int targetMonth = (totalMonths % 12) + 1;
    final int maxDay = daysInMonth(targetYear, targetMonth);
    final int day = (preferredDay ?? dt.day).clamp(1, maxDay);
    return DateTime.utc(
      targetYear,
      targetMonth,
      day,
      dt.hour,
      dt.minute,
      dt.second,
    );
  }

  static DateTime? _nextCustomDate(
    List<String> rawDates, {
    required DateTime after,
    required bool strictAfter,
    required bool repeatYearly,
  }) {
    final List<DateTime> parsed = rawDates
        .map(parseDateOrDateTime)
        .whereType<DateTime>()
        .toList()
      ..sort();
    if (parsed.isEmpty) {
      return null;
    }

    for (final DateTime dt in parsed) {
      if (strictAfter ? dt.isAfter(after) : !dt.isBefore(after)) {
        return dt;
      }
    }

    if (!repeatYearly) {
      return null;
    }

    final List<DateTime> rolled = <DateTime>[];
    for (final DateTime dt in parsed) {
      int year = after.year;
      DateTime candidate = DateTime.utc(
        year,
        dt.month,
        dt.day.clamp(1, daysInMonth(year, dt.month)),
        dt.hour,
        dt.minute,
        dt.second,
      );
      while (strictAfter
          ? !candidate.isAfter(after)
          : candidate.isBefore(after)) {
        year++;
        candidate = DateTime.utc(
          year,
          dt.month,
          dt.day.clamp(1, daysInMonth(year, dt.month)),
          dt.hour,
          dt.minute,
          dt.second,
        );
      }
      rolled.add(candidate);
    }
    rolled.sort();
    return rolled.first;
  }

  static int _nextCycleIndex({
    required int currentIdx,
    required int length,
    required LoopMode loopMode,
    required bool advance,
  }) {
    if (!advance || length <= 1) {
      return currentIdx;
    }
    if (currentIdx + 1 < length) {
      return currentIdx + 1;
    }
    return loopMode == LoopMode.restart ? 0 : length - 1;
  }

  static ({int isoYear, int isoWeek}) _isoWeekNumber(DateTime date) {
    final DateTime thursday = date.add(
      Duration(days: DateTime.thursday - date.weekday),
    );
    final int isoYear = thursday.year;
    final DateTime firstJan = DateTime.utc(isoYear, 1, 1);
    final int dayOfYear = thursday.difference(firstJan).inDays + 1;
    final int isoWeek = ((dayOfYear - 1) ~/ 7) + 1;
    return (isoYear: isoYear, isoWeek: isoWeek);
  }
}
