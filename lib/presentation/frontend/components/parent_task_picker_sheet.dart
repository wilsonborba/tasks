/// Reusable On-Demand Paginated / Full-Screen Parent Task Picker.
///
/// Desktop & tablet render a constrained search dialog (`maxWidth: 620`);
/// mobile renders a full-screen search modal (`Dialog.fullscreen`).
/// Supports live debounced search, workspace scope filter chips, optional
/// pinned semantic parent suggestions (Option 4B, never auto-attached),
/// 25/page cursor pagination, breadcrumb context, `Clear parent`, and
/// subtree cycle exclusion via `exclude_task_id`.
library;

import 'dart:async';

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../domain/models/draft_models.dart';
import '../../../domain/models/task_models.dart';
import '../../../domain/models/workspace_models.dart';
import '../../../domain/services/tasks_state_controller.dart';
import '../handlers/tasks_ui_formatters.dart';

/// Selected existing parent task returned by [showParentTaskPicker].
@immutable
class ParentTaskSelection {
  const ParentTaskSelection({
    required this.taskId,
    required this.title,
    required this.workspaceId,
    this.projectId,
    this.listId,
    this.breadcrumb = '',
  });

  final String taskId;
  final String title;
  final String workspaceId;
  final String? projectId;
  final String? listId;
  final String breadcrumb;
}

/// Outcome of [showParentTaskPicker]: either cleared (`cleared == true`)
/// or picked (`selection != null`). `null` means the user dismissed without
/// changing anything.
@immutable
class ParentTaskPickerResult {
  const ParentTaskPickerResult.cleared()
      : cleared = true,
        selection = null;

  const ParentTaskPickerResult.selected(ParentTaskSelection this.selection)
      : cleared = false;

  final bool cleared;
  final ParentTaskSelection? selection;
}

/// Opens the reusable On-Demand Parent Task Picker dialog (desktop/tablet)
/// or full-screen modal (mobile).
Future<ParentTaskPickerResult?> showParentTaskPicker(
  BuildContext context, {
  required TasksController tasksController,
  WorkspacesController? workspacesController,
  String? initialWorkspaceId,
  String? selectedParentId,
  String? excludeTaskId,
  List<DraftLinkCandidate> suggestedParents = const <DraftLinkCandidate>[],
  String title = 'Select Parent Task',
  int pageSize = 25,
}) {
  return showDialog<ParentTaskPickerResult>(
    context: context,
    builder: (BuildContext dialogContext) {
      final double width = MediaQuery.sizeOf(dialogContext).width;
      final bool isMobile = AsodyaSpacing.isMobile(width);
      final Widget body = ParentTaskPickerSheet(
        tasksController: tasksController,
        workspacesController: workspacesController,
        initialWorkspaceId: initialWorkspaceId,
        selectedParentId: selectedParentId,
        excludeTaskId: excludeTaskId,
        suggestedParents: suggestedParents,
        title: title,
        pageSize: pageSize,
        fullScreen: isMobile,
      );
      if (isMobile) {
        return Dialog.fullscreen(child: body);
      }
      return Dialog(
        insetPadding: const EdgeInsets.all(AsodyaSpacing.lg),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 620,
            maxHeight: 680,
          ),
          child: body,
        ),
      );
    },
  );
}

/// Searchable, paginated parent-task selector body.
class ParentTaskPickerSheet extends StatefulWidget {
  const ParentTaskPickerSheet({
    super.key,
    required this.tasksController,
    this.workspacesController,
    this.initialWorkspaceId,
    this.selectedParentId,
    this.excludeTaskId,
    this.suggestedParents = const <DraftLinkCandidate>[],
    this.title = 'Select Parent Task',
    this.pageSize = 25,
    this.fullScreen = false,
  });

  static const Key sheetKey = ValueKey<String>('parent_task_picker_sheet');
  static const Key searchFieldKey = ValueKey<String>('parent_task_picker_search');
  static const Key clearParentOptionKey =
      ValueKey<String>('parent_task_picker_clear_option');
  static const Key loadMoreButtonKey =
      ValueKey<String>('parent_task_picker_load_more');

  final TasksController tasksController;
  final WorkspacesController? workspacesController;
  final String? initialWorkspaceId;
  final String? selectedParentId;
  final String? excludeTaskId;
  final List<DraftLinkCandidate> suggestedParents;
  final String title;
  final int pageSize;
  final bool fullScreen;

  @override
  State<ParentTaskPickerSheet> createState() => _ParentTaskPickerSheetState();
}

class _ParentTaskPickerSheetState extends State<ParentTaskPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  String? _workspaceFilterId;
  List<TaskSearchItem> _items = const <TaskSearchItem>[];
  String? _nextCursor;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _requestSeq = 0;

  @override
  void initState() {
    super.initState();
    _workspaceFilterId = widget.initialWorkspaceId;
    _fetch(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Map<String, String> get _workspaceNames => <String, String>{
        for (final Workspace w
            in widget.workspacesController?.workspaces ?? const <Workspace>[])
          w.id: w.name,
      };

  Map<String, String> get _projectNames => <String, String>{
        for (final Project p
            in widget.workspacesController?.allProjects ?? const <Project>[])
          p.id: p.name,
      };

  Map<String, String> get _listNames => <String, String>{
        for (final TaskList l
            in widget.workspacesController?.allLists ?? const <TaskList>[])
          l.id: l.name,
      };

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () {
      if (mounted) {
        _fetch(reset: true);
      }
    });
  }

  Future<void> _fetch({required bool reset}) async {
    final int seq = ++_requestSeq;
    setState(() {
      if (reset) {
        _loading = true;
        _error = null;
      } else {
        _loadingMore = true;
      }
    });
    try {
      final TaskSearchPage page = await widget.tasksController.searchTasks(
        query: _searchController.text.trim(),
        workspaceId: _workspaceFilterId,
        excludeTaskId: widget.excludeTaskId,
        limit: widget.pageSize,
        cursor: reset ? null : _nextCursor,
        workspaceNames: _workspaceNames,
        projectNames: _projectNames,
        listNames: _listNames,
      );
      if (!mounted || seq != _requestSeq) {
        return;
      }
      setState(() {
        _items = reset
            ? page.items
            : <TaskSearchItem>[..._items, ...page.items];
        _nextCursor = page.nextCursor;
        _hasMore = page.hasMore;
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted || seq != _requestSeq) {
        return;
      }
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = 'Could not load tasks. Check your connection and retry.';
      });
    }
  }

  void _selectItem(TaskSearchItem item) {
    Navigator.of(context).pop(
      ParentTaskPickerResult.selected(
        ParentTaskSelection(
          taskId: item.id,
          title: item.title,
          workspaceId: item.workspaceId,
          projectId: item.projectId,
          listId: item.listId,
          breadcrumb: item.breadcrumb,
        ),
      ),
    );
  }

  void _selectCandidate(DraftLinkCandidate candidate) {
    Navigator.of(context).pop(
      ParentTaskPickerResult.selected(
        ParentTaskSelection(
          taskId: candidate.entityId,
          title: candidate.label,
          workspaceId: candidate.workspaceId ??
              widget.initialWorkspaceId ??
              widget.workspacesController?.activeWorkspaceId ??
              '',
          projectId: candidate.projectId,
          breadcrumb: candidate.workspaceId != null
              ? (_workspaceNames[candidate.workspaceId!] ?? '')
              : '',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<Workspace> workspaces =
        widget.workspacesController?.workspaces ?? const <Workspace>[];
    final List<DraftLinkCandidate> visibleSuggestions = widget.suggestedParents
        .where((DraftLinkCandidate c) => c.entityId != widget.excludeTaskId)
        .take(3)
        .toList(growable: false);

    return Material(
      key: ParentTaskPickerSheet.sheetKey,
      color: tokens.surfaceL1,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Top bar
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AsodyaSpacing.md,
                vertical: AsodyaSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: tokens.surfaceL2,
                border: Border(bottom: BorderSide(color: tokens.border)),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          widget.title,
                          style: textTheme.titleMedium?.copyWith(
                            color: tokens.inkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Search across workspaces without loading every task upfront.',
                          style: textTheme.labelSmall?.copyWith(
                            color: tokens.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(null),
                    icon: AsodyaIcon(
                      AsodyaIcons.close,
                      size: 16,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),

            // Search input + workspace scope chips
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AsodyaSpacing.md,
                AsodyaSpacing.md,
                AsodyaSpacing.md,
                AsodyaSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TextField(
                    key: ParentTaskPickerSheet.searchFieldKey,
                    controller: _searchController,
                    autofocus: !widget.fullScreen,
                    textInputAction: TextInputAction.search,
                    onChanged: _onSearchChanged,
                    onSubmitted: (_) => _fetch(reset: true),
                    decoration: InputDecoration(
                      labelText: 'Search parent tasks',
                      hintText: 'Type part of a task title...',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                _fetch(reset: true);
                              },
                              icon: const Icon(Icons.clear, size: 16),
                            )
                          : null,
                    ),
                  ),
                  if (workspaces.length > 1) ...<Widget>[
                    const SizedBox(height: AsodyaSpacing.sm),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          ChoiceChip(
                            label: const Text('All Workspaces'),
                            selected: _workspaceFilterId == null,
                            onSelected: (_) {
                              setState(() => _workspaceFilterId = null);
                              _fetch(reset: true);
                            },
                          ),
                          const SizedBox(width: AsodyaSpacing.xs),
                          for (final Workspace ws in workspaces) ...<Widget>[
                            ChoiceChip(
                              label: Text(ws.name),
                              selected: _workspaceFilterId == ws.id,
                              onSelected: (_) {
                                setState(() => _workspaceFilterId = ws.id);
                                _fetch(reset: true);
                              },
                            ),
                            const SizedBox(width: AsodyaSpacing.xs),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Optional 4B semantic parent suggestions (never auto-attached)
            if (visibleSuggestions.isNotEmpty &&
                _searchController.text.trim().isEmpty) ...<Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AsodyaSpacing.md,
                  0,
                  AsodyaSpacing.md,
                  AsodyaSpacing.sm,
                ),
                child: Container(
                  padding: const EdgeInsets.all(AsodyaSpacing.sm),
                  decoration: BoxDecoration(
                    color: tokens.surfaceL2,
                    borderRadius: AsodyaRadius.controlBorder,
                    border: Border.all(color: tokens.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Suggested parents (optional, manual pick)',
                        style: textTheme.labelSmall?.copyWith(
                          color: tokens.inkMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AsodyaSpacing.xs),
                      Wrap(
                        spacing: AsodyaSpacing.xs,
                        runSpacing: AsodyaSpacing.xs,
                        children: <Widget>[
                          for (final DraftLinkCandidate cand
                              in visibleSuggestions)
                            ActionChip(
                              key: ValueKey<String>(
                                'parent_picker_suggestion_${cand.entityId}',
                              ),
                              avatar: const Icon(Icons.auto_awesome, size: 14),
                              label: Text(
                                '${cand.label} (${cand.scorePercent}%)',
                              ),
                              onPressed: () => _selectCandidate(cand),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],

            Divider(height: 1, color: tokens.border),

            // Results list
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AsodyaSpacing.lg),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: tokens.semantic.danger.restInk,
                                  ),
                                ),
                                const SizedBox(height: AsodyaSpacing.sm),
                                AsodyaButton(
                                  label: 'Retry',
                                  size: AsodyaButtonSize.small,
                                  variant: AsodyaButtonVariant.secondary,
                                  onPressed: () => _fetch(reset: true),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(
                            vertical: AsodyaSpacing.xs,
                          ),
                          itemCount: _items.length + 1 + (_hasMore ? 1 : 0),
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: tokens.border.withValues(alpha: 0.5),
                          ),
                          itemBuilder: (BuildContext context, int index) {
                            if (index == 0) {
                              final bool isTopLevel =
                                  widget.selectedParentId == null ||
                                      widget.selectedParentId!.isEmpty;
                              return ListTile(
                                key: ParentTaskPickerSheet.clearParentOptionKey,
                                dense: true,
                                leading: Icon(
                                  Icons.layers_clear_outlined,
                                  size: 18,
                                  color: tokens.inkMuted,
                                ),
                                title: Text(
                                  'None (top-level task)',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: tokens.inkPrimary,
                                    fontWeight: isTopLevel
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                                trailing: isTopLevel
                                    ? AsodyaIcon(
                                        AsodyaIcons.check,
                                        size: 16,
                                        color: tokens.brandPurple,
                                      )
                                    : null,
                                onTap: () => Navigator.of(context).pop(
                                  const ParentTaskPickerResult.cleared(),
                                ),
                              );
                            }

                            final int itemIndex = index - 1;
                            if (itemIndex >= _items.length) {
                              return Padding(
                                padding: const EdgeInsets.all(AsodyaSpacing.md),
                                child: Center(
                                  child: AsodyaButton(
                                    key: ParentTaskPickerSheet.loadMoreButtonKey,
                                    label: _loadingMore
                                        ? 'Loading more...'
                                        : 'Load more',
                                    size: AsodyaButtonSize.small,
                                    variant: AsodyaButtonVariant.secondary,
                                    loading: _loadingMore,
                                    onPressed: _loadingMore
                                        ? null
                                        : () => _fetch(reset: false),
                                  ),
                                ),
                              );
                            }

                            final TaskSearchItem item = _items[itemIndex];
                            final bool selected =
                                widget.selectedParentId == item.id;
                            final String breadcrumb = item.breadcrumb;
                            final String? due = item.dueDate != null
                                ? formatShortIsoDate(item.dueDate)
                                : null;

                            return ListTile(
                              key: ValueKey<String>(
                                'parent_picker_item_${item.id}',
                              ),
                              dense: true,
                              selected: selected,
                              leading: AsodyaIcon(
                                item.status == TaskStatus.completed
                                    ? AsodyaIcons.checkCircle
                                    : AsodyaIcons.checkBox,
                                size: 16,
                                color: selected
                                    ? tokens.brandPurple
                                    : tokens.inkMuted,
                              ),
                              title: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: tokens.inkPrimary,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                              subtitle: (breadcrumb.isNotEmpty ||
                                      (due != null && due.isNotEmpty))
                                  ? Text(
                                      <String>[
                                        if (breadcrumb.isNotEmpty) breadcrumb,
                                        if (due != null && due.isNotEmpty)
                                          'Due $due',
                                      ].join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: tokens.inkMuted,
                                      ),
                                    )
                                  : null,
                              trailing: selected
                                  ? AsodyaIcon(
                                      AsodyaIcons.check,
                                      size: 16,
                                      color: tokens.brandPurple,
                                    )
                                  : null,
                              onTap: () => _selectItem(item),
                            );
                          },
                        ),
            ),

            if (!_loading && _error == null && _items.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AsodyaSpacing.md,
                  0,
                  AsodyaSpacing.md,
                  AsodyaSpacing.md,
                ),
                child: Text(
                  'No matching tasks found.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
