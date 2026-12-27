/// Presentation helpers for labels, semantic tones, colors, and formatting.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/version_info.dart';
import '../../../domain/models/auth_models.dart';
import '../../../domain/models/schedule_models.dart';
import '../../../domain/models/task_models.dart';
import '../../../domain/models/workspace_models.dart';

/// Fallback Rule 29 version info used before `version.json` finishes loading.
final AppVersionInfo fallbackAppVersionInfo = AppVersionInfo(
  appName: 'tasks',
  version: '1.5.2',
  buildNumber: '10',
  packageName: 'tasks',
  deployedAt: DateTime.parse('2026-12-28T00:40:00+07:00'),
);

/// Maps a domain [AuthSessionUser] into `asodya_ui`'s [AsodyaUserProfile].
AsodyaUserProfile toAsodyaUserProfile(
  AuthSessionUser user, {
  String? avatarUrlOverride,
}) {
  return AsodyaUserProfile(
    userUuidId: user.userUuidId,
    displayName: user.displayName,
    email: user.email,
    accessLevel: user.accessLevel,
    avatarUrlOverride: avatarUrlOverride ?? user.avatarUrl,
  );
}

/// Human-readable label for each fixed 5-state [TaskStatus].
String taskStatusLabel(TaskStatus status) {
  switch (status) {
    case TaskStatus.idea:
      return 'Idea';
    case TaskStatus.todo:
      return 'To Do';
    case TaskStatus.inProgress:
      return 'In Progress';
    case TaskStatus.completed:
      return 'Completed';
    case TaskStatus.cancelled:
      return 'Cancelled';
  }
}

/// Semantic badge tone for a fixed [TaskStatus].
AsodyaSemanticTone taskStatusTone(TaskStatus status) {
  switch (status) {
    case TaskStatus.idea:
      return AsodyaSemanticTone.neutral;
    case TaskStatus.todo:
      return AsodyaSemanticTone.info;
    case TaskStatus.inProgress:
      return AsodyaSemanticTone.caution;
    case TaskStatus.completed:
      return AsodyaSemanticTone.success;
    case TaskStatus.cancelled:
      return AsodyaSemanticTone.danger;
  }
}

/// Brand-safe accent stripe color for a task card (strictly Purple, Cyan,
/// Green, or Neutral from [AsodyaColorTokens]; zero Orange brand accent).
Color taskStatusAccentColor(TaskStatus status, AsodyaColorTokens tokens) {
  switch (status) {
    case TaskStatus.idea:
      return tokens.border;
    case TaskStatus.todo:
      return tokens.brandPurple;
    case TaskStatus.inProgress:
      return tokens.brandCyan;
    case TaskStatus.completed:
      return tokens.brandGreen;
    case TaskStatus.cancelled:
      return tokens.semantic.danger.accent;
  }
}

/// Adobe Spectrum 2 icon for a fixed [TaskStatus].
AsodyaIconData taskStatusIcon(TaskStatus status) {
  switch (status) {
    case TaskStatus.idea:
      return AsodyaIcons.spark;
    case TaskStatus.todo:
      return AsodyaIcons.checkBox;
    case TaskStatus.inProgress:
      return AsodyaIcons.clock;
    case TaskStatus.completed:
      return AsodyaIcons.checkCircle;
    case TaskStatus.cancelled:
      return AsodyaIcons.closeCircle;
  }
}

/// Human-readable label for [TaskHorizon].
String taskHorizonLabel(TaskHorizon horizon) {
  switch (horizon) {
    case TaskHorizon.day:
      return 'Today';
    case TaskHorizon.week:
      return 'This Week';
    case TaskHorizon.month:
      return 'This Month';
    case TaskHorizon.quarter:
      return 'Quarter';
    case TaskHorizon.semester:
      return 'Semester';
    case TaskHorizon.year:
      return 'This Year';
  }
}

/// Human-readable label for [SmartView].
String smartViewLabel(SmartView view) {
  switch (view) {
    case SmartView.all:
      return 'All Tasks';
    case SmartView.myDay:
      return 'My Day';
    case SmartView.important:
      return 'Important';
    case SmartView.planned:
      return 'Planned';
    case SmartView.assignedToMe:
      return 'Assigned';
    case SmartView.inbox:
      return 'Inbox';
    case SmartView.completed:
      return 'Completed';
  }
}

/// Human-readable label for numeric priority (`0` none to `4` urgent).
String taskPriorityLabel(int priority) {
  switch (priority) {
    case 4:
      return 'Urgent';
    case 3:
      return 'High';
    case 2:
      return 'Medium';
    case 1:
      return 'Low';
    default:
      return 'Normal';
  }
}

/// Semantic tone for numeric task priority.
AsodyaSemanticTone taskPriorityTone(int priority) {
  switch (priority) {
    case 4:
      return AsodyaSemanticTone.danger;
    case 3:
      return AsodyaSemanticTone.warning;
    case 2:
      return AsodyaSemanticTone.info;
    case 1:
      return AsodyaSemanticTone.neutral;
    default:
      return AsodyaSemanticTone.neutral;
  }
}

/// Human-readable label for [WorkspaceKind].
String workspaceKindLabel(WorkspaceKind kind) {
  switch (kind) {
    case WorkspaceKind.personal:
      return 'Personal';
    case WorkspaceKind.app:
      return 'App';
    case WorkspaceKind.team:
      return 'Team';
  }
}

/// Human-readable label for [DownloadPlatform].
String downloadPlatformTitle(DownloadPlatform platform) {
  switch (platform) {
    case DownloadPlatform.linux:
      return 'Linux';
    case DownloadPlatform.macos:
      return 'macOS';
    case DownloadPlatform.android:
      return 'Android';
    case DownloadPlatform.ios:
      return 'iOS';
  }
}

/// Concise package format label for [DownloadPlatform].
String downloadPlatformPackageHint(DownloadPlatform platform) {
  switch (platform) {
    case DownloadPlatform.linux:
      return 'x64 archive (.tar.gz) or install script';
    case DownloadPlatform.macos:
      return 'Disk image installer (.dmg)';
    case DownloadPlatform.android:
      return 'Direct install package (.apk)';
    case DownloadPlatform.ios:
      return 'Direct package (.ipa) and App Store track';
  }
}

/// Formats a byte count into a clean human-readable string.
String formatByteSize(int bytes) {
  if (bytes <= 0) {
    return '0 B';
  }
  const List<String> units = <String>['B', 'KB', 'MB', 'GB'];
  double value = bytes.toDouble();
  int unitIndex = 0;
  while (value >= 1024 && unitIndex < units.length - 1) {
    value /= 1024;
    unitIndex++;
  }
  final String formatted =
      unitIndex == 0 ? value.toInt().toString() : value.toStringAsFixed(1);
  return '$formatted ${units[unitIndex]}';
}

/// Formats an ISO date or RFC 3339 string into `YYYY-MM-DD`.
String formatShortIsoDate(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return '';
  }
  final String trimmed = raw.trim();
  if (trimmed.length >= 10 && RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(trimmed)) {
    return trimmed.substring(0, 10);
  }
  final DateTime? parsed = DateTime.tryParse(trimmed);
  if (parsed == null) {
    return trimmed;
  }
  return formatUtcDateYmd(parsed);
}

/// Formats a [DateTime] into `YYYY-MM-DD`.
String formatUtcDateYmd(DateTime dt) {
  final DateTime u = dt.toUtc();
  final String y = u.year.toString().padLeft(4, '0');
  final String m = u.month.toString().padLeft(2, '0');
  final String d = u.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Concise ASD-STE100 description of a [ScheduleSpec].
String describeScheduleSpec(ScheduleSpec spec) {
  switch (spec.mode) {
    case ScheduleMode.none:
      return 'No recurrence set';
    case ScheduleMode.single:
      final String date = formatShortIsoDate(spec.startAt);
      return date.isEmpty ? 'Single scheduled date' : 'Once on $date';
    case ScheduleMode.interval:
      final int n = spec.everyN ?? 1;
      final String unit = spec.unit?.value ?? 'day';
      final String plural = n == 1 ? unit : '${unit}s';
      final String suffix = spec.advanceMode == AdvanceMode.afterCompletion
          ? ' after completion'
          : '';
      return 'Every $n $plural$suffix';
    case ScheduleMode.customDates:
      final int count = spec.customDates?.length ?? 0;
      final String repeat = spec.repeatYearly == true ? ', repeats yearly' : '';
      return '$count custom date${count == 1 ? '' : 's'}$repeat';
    case ScheduleMode.customCycle:
      final List<int> offsets = spec.cycleOffsets ?? const <int>[];
      final String joined = offsets.join(', ');
      final String loop = spec.loopMode == LoopMode.holdLast
          ? 'hold last'
          : 'restart';
      return 'Cycle [$joined] days ($loop)';
  }
}

/// Weekday short labels mapped to ISO weekday numbers (1 = Mon .. 7 = Sun).
const Map<int, String> isoWeekdayLabels = <int, String>{
  1: 'Mon',
  2: 'Tue',
  3: 'Wed',
  4: 'Thu',
  5: 'Fri',
  6: 'Sat',
  7: 'Sun',
};
