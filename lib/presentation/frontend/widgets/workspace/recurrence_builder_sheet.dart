/// Flexible recurrence builder supporting None, Single Date, Interval
/// (`every N` days/weeks/months/semesters/years), explicit Custom Dates list,
/// and variable-gap Custom Cycles aligned with `RecurrenceEngine` (T2.19).
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../domain/models/schedule_models.dart';
import '../../../../domain/services/recurrence_engine.dart';
import '../../handlers/tasks_ui_formatters.dart';

/// Opens the [RecurrenceBuilderSheet] as a bounded modal dialog or sheet and
/// returns the saved [ScheduleSpec], or `null` when dismissed.
Future<ScheduleSpec?> showRecurrenceBuilderSheet(
  BuildContext context, {
  ScheduleSpec initialSpec = const ScheduleSpec.none(),
}) {
  return showDialog<ScheduleSpec>(
    context: context,
    builder: (BuildContext dialogContext) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(AsodyaSpacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AsodyaSpacing.formMaxWidth,
            maxHeight: 680,
          ),
          child: RecurrenceBuilderSheet(initialSpec: initialSpec),
        ),
      );
    },
  );
}

/// Interactive editor for building and previewing a [ScheduleSpec].
class RecurrenceBuilderSheet extends StatefulWidget {
  const RecurrenceBuilderSheet({
    super.key,
    this.initialSpec = const ScheduleSpec.none(),
    this.onSave,
  });

  static const Key customDateInputKey =
      ValueKey<String>('recurrence_custom_date_input');
  static const Key addCustomDateButtonKey =
      ValueKey<String>('recurrence_add_custom_date_button');
  static const Key saveButtonKey = ValueKey<String>('recurrence_save_button');
  static const Key everyNInputKey = ValueKey<String>('recurrence_every_n_input');
  static const Key cycleOffsetsInputKey =
      ValueKey<String>('recurrence_cycle_offsets_input');

  static Key modeChipKey(ScheduleMode mode) =>
      ValueKey<String>('recurrence_mode_${mode.value}');

  final ScheduleSpec initialSpec;
  final ValueChanged<ScheduleSpec>? onSave;

  @override
  State<RecurrenceBuilderSheet> createState() => _RecurrenceBuilderSheetState();
}

class _RecurrenceBuilderSheetState extends State<RecurrenceBuilderSheet> {
  late ScheduleMode _mode;
  late TextEditingController _singleDateController;
  late TextEditingController _everyNController;
  late TextEditingController _customDateInputController;
  late TextEditingController _cycleOffsetsController;

  late IntervalUnit _intervalUnit;
  late AdvanceMode _advanceMode;
  late LoopMode _loopMode;
  late bool _repeatYearly;
  late Set<int> _weekdays;
  late List<String> _customDates;

  @override
  void initState() {
    super.initState();
    final ScheduleSpec s = widget.initialSpec;
    _mode = s.mode;
    _singleDateController = TextEditingController(
      text: s.startAt != null
          ? formatShortIsoDate(s.startAt)
          : formatUtcDateYmd(DateTime.now().toUtc()),
    );
    _everyNController = TextEditingController(text: '${s.everyN ?? 1}');
    _customDateInputController = TextEditingController();
    _cycleOffsetsController = TextEditingController(
      text: (s.cycleOffsets ?? const <int>[1, 3, 7, 15, 30]).join(', '),
    );
    _intervalUnit = s.unit ?? IntervalUnit.day;
    _advanceMode = s.advanceMode ?? AdvanceMode.calendar;
    _loopMode = s.loopMode ?? LoopMode.restart;
    _repeatYearly = s.repeatYearly ?? false;
    _weekdays = Set<int>.from(s.weekdays ?? const <int>[]);
    _customDates = List<String>.from(s.customDates ?? const <String>[]);
  }

  @override
  void dispose() {
    _singleDateController.dispose();
    _everyNController.dispose();
    _customDateInputController.dispose();
    _cycleOffsetsController.dispose();
    super.dispose();
  }

  ScheduleSpec _buildSpec() {
    switch (_mode) {
      case ScheduleMode.none:
        return const ScheduleSpec.none();
      case ScheduleMode.single:
        return ScheduleSpec(
          mode: ScheduleMode.single,
          startAt: _singleDateController.text.trim(),
        );
      case ScheduleMode.interval:
        final int everyN = int.tryParse(_everyNController.text.trim()) ?? 0;
        final List<int> sortedWeekdays = _weekdays.toList()..sort();
        return ScheduleSpec(
          mode: ScheduleMode.interval,
          everyN: everyN,
          unit: _intervalUnit,
          weekdays: _intervalUnit == IntervalUnit.week &&
                  sortedWeekdays.isNotEmpty
              ? sortedWeekdays
              : null,
          advanceMode: _advanceMode,
        );
      case ScheduleMode.customDates:
        return ScheduleSpec(
          mode: ScheduleMode.customDates,
          customDates: List<String>.unmodifiable(_customDates),
          repeatYearly: _repeatYearly,
        );
      case ScheduleMode.customCycle:
        final List<int> offsets = _cycleOffsetsController.text
            .split(',')
            .map((String part) => int.tryParse(part.trim()))
            .whereType<int>()
            .toList();
        return ScheduleSpec(
          mode: ScheduleMode.customCycle,
          cycleOffsets: List<int>.unmodifiable(offsets),
          loopMode: _loopMode,
          advanceMode: _advanceMode,
        );
    }
  }

  Future<void> _pickDateForCustomList() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null && mounted) {
      _addCustomDateValue(formatUtcDateYmd(DateTime.utc(
        picked.year,
        picked.month,
        picked.day,
      )));
    }
  }

  void _addCustomDateValue(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return;
    }
    if (RecurrenceEngine.parseDateOrDateTime(trimmed) == null) {
      return;
    }
    if (!_customDates.contains(trimmed)) {
      setState(() {
        _customDates.add(trimmed);
        _customDates.sort();
        _customDateInputController.clear();
      });
    }
  }

  void _handleSave() {
    final ScheduleSpec spec = _buildSpec();
    final String? validation = RecurrenceEngine.validateSpec(spec);
    if (validation != null) {
      return;
    }
    if (widget.onSave != null) {
      widget.onSave!(spec);
    } else {
      Navigator.of(context).pop(spec);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ScheduleSpec currentSpec = _buildSpec();
    final String? validationError = RecurrenceEngine.validateSpec(currentSpec);
    final List<DateTime> previews = validationError == null
        ? RecurrenceEngine.previewOccurrences(
            currentSpec,
            from: DateTime.now().toUtc(),
            count: 5,
          )
        : const <DateTime>[];

    return AsodyaCard(
      maxWidth: AsodyaSpacing.formMaxWidth,
      accentEdge: AsodyaAccentEdge.top,
      accentColor: tokens.brandPurple,
      borderRadius: AsodyaRadius.modal,
      padding: const EdgeInsets.all(AsodyaSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              AsodyaIcon(
                AsodyaIcons.calendar,
                size: 20,
                color: tokens.brandPurple,
              ),
              const SizedBox(width: AsodyaSpacing.sm),
              Expanded(
                child: Text(
                  'Recurrence Builder',
                  style: textTheme.titleLarge?.copyWith(
                    color: tokens.inkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: AsodyaIcon(
                  AsodyaIcons.close,
                  size: 16,
                  color: tokens.inkMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.md),
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            children: <Widget>[
              for (final ScheduleMode m in ScheduleMode.values)
                AsodyaButton(
                  key: RecurrenceBuilderSheet.modeChipKey(m),
                  label: _modeLabel(m),
                  size: AsodyaButtonSize.small,
                  variant: _mode == m
                      ? AsodyaButtonVariant.primary
                      : AsodyaButtonVariant.secondary,
                  onPressed: () => setState(() => _mode = m),
                ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.md),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (_mode == ScheduleMode.single)
                    _buildSingleEditor(tokens),
                  if (_mode == ScheduleMode.interval)
                    _buildIntervalEditor(tokens, textTheme),
                  if (_mode == ScheduleMode.customDates)
                    _buildCustomDatesEditor(tokens, textTheme),
                  if (_mode == ScheduleMode.customCycle)
                    _buildCustomCycleEditor(tokens, textTheme),
                  const SizedBox(height: AsodyaSpacing.md),
                  if (validationError != null)
                    AsodyaBadge(
                      label: validationError,
                      tone: AsodyaBadgeTone.danger,
                      accentEdge: AsodyaAccentEdge.left,
                    )
                  else if (previews.isNotEmpty) ...<Widget>[
                    Text(
                      'Upcoming Occurrences',
                      style: textTheme.labelLarge?.copyWith(
                        color: tokens.inkPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AsodyaSpacing.xs),
                    Wrap(
                      spacing: AsodyaSpacing.xs,
                      runSpacing: AsodyaSpacing.xs,
                      children: <Widget>[
                        for (final DateTime dt in previews)
                          AsodyaBadge(
                            label: formatUtcDateYmd(dt),
                            tone: AsodyaBadgeTone.info,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AsodyaSpacing.lg),
          Divider(height: 1, color: tokens.border),
          const SizedBox(height: AsodyaSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              AsodyaButton(
                label: 'Cancel',
                variant: AsodyaButtonVariant.secondary,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              const SizedBox(width: AsodyaSpacing.sm),
              AsodyaButton(
                key: RecurrenceBuilderSheet.saveButtonKey,
                label: 'Save Schedule',
                onPressed: validationError == null ? _handleSave : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSingleEditor(AsodyaColorTokens tokens) {
    return TextField(
      controller: _singleDateController,
      decoration: const InputDecoration(
        labelText: 'Target date (YYYY-MM-DD)',
        hintText: '2027-01-20',
      ),
      onChanged: (_) => setState(() {}),
    );
  }

  Widget _buildIntervalEditor(
    AsodyaColorTokens tokens,
    TextTheme textTheme,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            SizedBox(
              width: 110,
              child: TextField(
                key: RecurrenceBuilderSheet.everyNInputKey,
                controller: _everyNController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Every N'),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: AsodyaSpacing.md),
            Expanded(
              child: DropdownButtonFormField<IntervalUnit>(
                initialValue: _intervalUnit,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Unit'),
                items: IntervalUnit.values
                    .map(
                      (IntervalUnit u) => DropdownMenuItem<IntervalUnit>(
                        value: u,
                        child: Text(u.value),
                      ),
                    )
                    .toList(),
                onChanged: (IntervalUnit? next) {
                  if (next != null) {
                    setState(() => _intervalUnit = next);
                  }
                },
              ),
            ),
          ],
        ),
        if (_intervalUnit == IntervalUnit.week) ...<Widget>[
          const SizedBox(height: AsodyaSpacing.md),
          Text(
            'Weekdays (optional)',
            style: textTheme.labelMedium?.copyWith(color: tokens.inkMuted),
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            children: <Widget>[
              for (final MapEntry<int, String> entry in isoWeekdayLabels.entries)
                AsodyaBadge(
                  label: entry.value,
                  tone: _weekdays.contains(entry.key)
                      ? AsodyaBadgeTone.info
                      : AsodyaBadgeTone.neutral,
                  onTap: () {
                    setState(() {
                      if (!_weekdays.remove(entry.key)) {
                        _weekdays.add(entry.key);
                      }
                    });
                  },
                ),
            ],
          ),
        ],
        const SizedBox(height: AsodyaSpacing.md),
        DropdownButtonFormField<AdvanceMode>(
          initialValue: _advanceMode,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Rollover Mode'),
          items: const <DropdownMenuItem<AdvanceMode>>[
            DropdownMenuItem<AdvanceMode>(
              value: AdvanceMode.calendar,
              child: Text('Follow calendar dates'),
            ),
            DropdownMenuItem<AdvanceMode>(
              value: AdvanceMode.afterCompletion,
              child: Text('Advance after completion'),
            ),
          ],
          onChanged: (AdvanceMode? next) {
            if (next != null) {
              setState(() => _advanceMode = next);
            }
          },
        ),
      ],
    );
  }

  Widget _buildCustomDatesEditor(
    AsodyaColorTokens tokens,
    TextTheme textTheme,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Add specific non-uniform dates (for example 2027-01-20, 2027-03-04, 2027-07-26).',
          style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
        ),
        const SizedBox(height: AsodyaSpacing.sm),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                key: RecurrenceBuilderSheet.customDateInputKey,
                controller: _customDateInputController,
                decoration: const InputDecoration(
                  labelText: 'Add date (YYYY-MM-DD)',
                  hintText: '2027-03-04',
                ),
                onSubmitted: _addCustomDateValue,
              ),
            ),
            const SizedBox(width: AsodyaSpacing.xs),
            AsodyaButton(
              key: RecurrenceBuilderSheet.addCustomDateButtonKey,
              label: 'Add',
              size: AsodyaButtonSize.small,
              onPressed: () =>
                  _addCustomDateValue(_customDateInputController.text),
            ),
            const SizedBox(width: AsodyaSpacing.xs),
            AsodyaButton(
              label: 'Pick',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              leading: const AsodyaIcon(AsodyaIcons.calendar, size: 14),
              onPressed: _pickDateForCustomList,
            ),
          ],
        ),
        const SizedBox(height: AsodyaSpacing.md),
        if (_customDates.isNotEmpty)
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            children: <Widget>[
              for (final String date in _customDates)
                AsodyaBadge(
                  label: '$date x',
                  tone: AsodyaBadgeTone.info,
                  onTap: () => setState(() => _customDates.remove(date)),
                ),
            ],
          ),
        const SizedBox(height: AsodyaSpacing.sm),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Repeat these dates every year'),
          value: _repeatYearly,
          onChanged: (bool value) => setState(() => _repeatYearly = value),
        ),
      ],
    );
  }

  Widget _buildCustomCycleEditor(
    AsodyaColorTokens tokens,
    TextTheme textTheme,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Define variable day gaps between occurrences (for example 1, 3, 7, 15, 30).',
          style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
        ),
        const SizedBox(height: AsodyaSpacing.sm),
        TextField(
          key: RecurrenceBuilderSheet.cycleOffsetsInputKey,
          controller: _cycleOffsetsController,
          decoration: const InputDecoration(
            labelText: 'Day offsets (comma separated)',
            hintText: '1, 3, 7, 15, 30',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AsodyaSpacing.md),
        DropdownButtonFormField<LoopMode>(
          initialValue: _loopMode,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'End of Cycle'),
          items: const <DropdownMenuItem<LoopMode>>[
            DropdownMenuItem<LoopMode>(
              value: LoopMode.restart,
              child: Text('Restart from first gap'),
            ),
            DropdownMenuItem<LoopMode>(
              value: LoopMode.holdLast,
              child: Text('Repeat last gap'),
            ),
          ],
          onChanged: (LoopMode? next) {
            if (next != null) {
              setState(() => _loopMode = next);
            }
          },
        ),
      ],
    );
  }

  String _modeLabel(ScheduleMode mode) {
    switch (mode) {
      case ScheduleMode.none:
        return 'None';
      case ScheduleMode.single:
        return 'Single Date';
      case ScheduleMode.interval:
        return 'Interval';
      case ScheduleMode.customDates:
        return 'Custom Dates';
      case ScheduleMode.customCycle:
        return 'Custom Cycle';
    }
  }
}
