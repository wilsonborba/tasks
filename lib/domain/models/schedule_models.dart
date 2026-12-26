/// Domain models for flexible schedules, variable loops, and reminders/alarms
/// matching `tasks_api` T2.19.
library;

import 'package:flutter/foundation.dart';

import '../../core/api_envelope.dart';
import 'task_models.dart';

/// Supported unified schedule modes (T2.19.A).
enum ScheduleMode {
  none('none'),
  single('single'),
  interval('interval'),
  customDates('custom_dates'),
  customCycle('custom_cycle');

  const ScheduleMode(this.value);
  final String value;

  static ScheduleMode parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'single':
        return ScheduleMode.single;
      case 'interval':
        return ScheduleMode.interval;
      case 'custom_dates':
        return ScheduleMode.customDates;
      case 'custom_cycle':
        return ScheduleMode.customCycle;
      default:
        return ScheduleMode.none;
    }
  }
}

/// Recurrence interval unit for `ScheduleMode.interval`.
enum IntervalUnit {
  day('day'),
  week('week'),
  month('month'),
  semester('semester'),
  year('year');

  const IntervalUnit(this.value);
  final String value;

  static IntervalUnit? parseNullable(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'day':
        return IntervalUnit.day;
      case 'week':
        return IntervalUnit.week;
      case 'month':
        return IntervalUnit.month;
      case 'semester':
        return IntervalUnit.semester;
      case 'year':
        return IntervalUnit.year;
      default:
        return null;
    }
  }
}

/// Occurrence rollover mode (T2.19.B).
enum AdvanceMode {
  calendar('calendar'),
  afterCompletion('after_completion');

  const AdvanceMode(this.value);
  final String value;

  static AdvanceMode parse(String? raw) {
    return raw?.trim().toLowerCase() == 'after_completion'
        ? AdvanceMode.afterCompletion
        : AdvanceMode.calendar;
  }
}

/// Loop behavior when reaching the end of `cycle_offsets`.
enum LoopMode {
  restart('restart'),
  holdLast('hold_last');

  const LoopMode(this.value);
  final String value;

  static LoopMode parse(String? raw) {
    return raw?.trim().toLowerCase() == 'hold_last'
        ? LoopMode.holdLast
        : LoopMode.restart;
  }
}

/// Flexible schedule specification validated by `tasks_api` (`schedule_spec`).
@immutable
class ScheduleSpec {
  const ScheduleSpec({
    required this.mode,
    this.startAt,
    this.everyN,
    this.unit,
    this.weekdays,
    this.monthDays,
    this.customDates,
    this.cycleOffsets,
    this.advanceMode,
    this.repeatYearly,
    this.loopMode,
    this.cycleIndex,
  });

  const ScheduleSpec.none() : this(mode: ScheduleMode.none);

  factory ScheduleSpec.fromJson(Map<String, dynamic> json) {
    return ScheduleSpec(
      mode: ScheduleMode.parse(json['mode'] as String?),
      startAt: _optString(json['start_at']),
      everyN: _optInt(json['every_n']),
      unit: IntervalUnit.parseNullable(json['unit'] as String?),
      weekdays: _optIntList(json['weekdays']),
      monthDays: _optIntList(json['month_days']),
      customDates: _optStringList(json['custom_dates']),
      cycleOffsets: _optIntList(json['cycle_offsets']),
      advanceMode: json['advance_mode'] == null
          ? null
          : AdvanceMode.parse(json['advance_mode'] as String?),
      repeatYearly: json['repeat_yearly'] as bool?,
      loopMode: json['loop_mode'] == null
          ? null
          : LoopMode.parse(json['loop_mode'] as String?),
      cycleIndex: _optInt(json['cycle_index']),
    );
  }

  final ScheduleMode mode;
  final String? startAt;
  final int? everyN;
  final IntervalUnit? unit;
  final List<int>? weekdays;
  final List<int>? monthDays;
  final List<String>? customDates;
  final List<int>? cycleOffsets;
  final AdvanceMode? advanceMode;
  final bool? repeatYearly;
  final LoopMode? loopMode;
  final int? cycleIndex;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'mode': mode.value,
        if (startAt != null) 'start_at': startAt,
        if (everyN != null) 'every_n': everyN,
        if (unit != null) 'unit': unit!.value,
        if (weekdays != null) 'weekdays': weekdays,
        if (monthDays != null) 'month_days': monthDays,
        if (customDates != null) 'custom_dates': customDates,
        if (cycleOffsets != null) 'cycle_offsets': cycleOffsets,
        if (advanceMode != null) 'advance_mode': advanceMode!.value,
        if (repeatYearly != null) 'repeat_yearly': repeatYearly,
        if (loopMode != null) 'loop_mode': loopMode!.value,
        if (cycleIndex != null) 'cycle_index': cycleIndex,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ScheduleSpec &&
        other.mode == mode &&
        other.startAt == startAt &&
        other.everyN == everyN &&
        other.unit == unit &&
        listEquals(other.weekdays, weekdays) &&
        listEquals(other.monthDays, monthDays) &&
        listEquals(other.customDates, customDates) &&
        listEquals(other.cycleOffsets, cycleOffsets) &&
        other.advanceMode == advanceMode &&
        other.repeatYearly == repeatYearly &&
        other.loopMode == loopMode &&
        other.cycleIndex == cycleIndex;
  }

  @override
  int get hashCode => Object.hash(
        mode,
        startAt,
        everyN,
        unit,
        weekdays == null ? null : Object.hashAll(weekdays!),
        monthDays == null ? null : Object.hashAll(monthDays!),
        customDates == null ? null : Object.hashAll(customDates!),
        cycleOffsets == null ? null : Object.hashAll(cycleOffsets!),
        advanceMode,
        repeatYearly,
        loopMode,
        cycleIndex,
      );
}

/// Schedule state returned by `GET/PUT /tasks/{task_id}/schedule` and
/// `POST /tasks/{task_id}/complete-occurrence`.
@immutable
class TaskScheduleState {
  const TaskScheduleState({
    required this.task,
    required this.schedule,
    this.nextDueAt,
  });

  factory TaskScheduleState.fromJson(Map<String, dynamic> json) {
    return TaskScheduleState(
      task: TaskSummary.fromJson(requireJsonMap(json['task'], 'task')),
      schedule: ScheduleSpec.fromJson(
        requireJsonMap(json['schedule'], 'schedule'),
      ),
      nextDueAt: _optString(json['next_due_at']),
    );
  }

  final TaskSummary task;
  final ScheduleSpec schedule;
  final String? nextDueAt;
}

/// Reminder delivery kind (`notification` or `alarm`).
enum ReminderKind {
  notification('notification'),
  alarm('alarm');

  const ReminderKind(this.value);
  final String value;

  static ReminderKind parse(String? raw) {
    return raw?.trim().toLowerCase() == 'alarm'
        ? ReminderKind.alarm
        : ReminderKind.notification;
  }
}

/// Reminder lifecycle status.
enum ReminderStatus {
  pending('pending'),
  fired('fired'),
  snoozed('snoozed'),
  dismissed('dismissed');

  const ReminderStatus(this.value);
  final String value;

  static ReminderStatus parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'fired':
        return ReminderStatus.fired;
      case 'snoozed':
        return ReminderStatus.snoozed;
      case 'dismissed':
        return ReminderStatus.dismissed;
      default:
        return ReminderStatus.pending;
    }
  }
}

/// Scheduled notification or alarm attached to a task.
@immutable
class TaskReminder {
  const TaskReminder({
    required this.id,
    required this.taskId,
    required this.remindAt,
    required this.kind,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory TaskReminder.fromJson(Map<String, dynamic> json) {
    return TaskReminder(
      id: '${json['id'] ?? ''}',
      taskId: '${json['task_id'] ?? ''}',
      remindAt: '${json['remind_at'] ?? ''}',
      kind: ReminderKind.parse(json['kind'] as String?),
      status: ReminderStatus.parse(json['status'] as String?),
      createdAt: '${json['created_at'] ?? ''}',
      updatedAt: '${json['updated_at'] ?? ''}',
    );
  }

  final String id;
  final String taskId;
  final String remindAt;
  final ReminderKind kind;
  final ReminderStatus status;
  final String createdAt;
  final String updatedAt;
}

String? _optString(Object? value) {
  if (value == null) {
    return null;
  }
  final String text = '$value'.trim();
  return text.isEmpty ? null : text;
}

int? _optInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value);
  }
  return null;
}

List<int>? _optIntList(Object? value) {
  if (value is! List) {
    return null;
  }
  return List<int>.unmodifiable(
    value.map((Object? item) => _optInt(item) ?? 0),
  );
}

List<String>? _optStringList(Object? value) {
  if (value is! List) {
    return null;
  }
  return List<String>.unmodifiable(value.map((Object? item) => '$item'));
}
