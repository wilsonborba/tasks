/// AI Drafts Inbox (`ai_task_drafts`) with Carbon `AI OUTPUT` provenance badge,
/// inline item editing, selective apply, discard, and `AI07` capability gate.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../domain/models/draft_models.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../handlers/tasks_ui_formatters.dart';

/// Displays synchronized AI-extracted task drafts for user review.
class AiDraftsView extends StatefulWidget {
  const AiDraftsView({
    super.key,
    required this.workspaceId,
    required this.draftsController,
    required this.onDraftApplied,
    this.searchQuery = '',
    this.initialDraftId,
  });

  static const Key applyDraftButtonKey =
      ValueKey<String>('ai_drafts_apply_button');
  static const Key discardDraftButtonKey =
      ValueKey<String>('ai_drafts_discard_button');
  static const Key editItemButtonKey =
      ValueKey<String>('ai_drafts_edit_item_button');

  final String workspaceId;
  final DraftsController draftsController;
  final String searchQuery;
  final VoidCallback onDraftApplied;
  final String? initialDraftId;

  @override
  State<AiDraftsView> createState() => _AiDraftsViewState();
}

class _AiDraftsViewState extends State<AiDraftsView> {
  DraftStatus? _filterStatus = DraftStatus.pendingReview;
  final Set<int> _selectedIndices = <int>{};
  String? _loadedDetailId;
  String? _autoSyncedDraftId;
  bool _busy = false;
  String? _banner;
  bool _bannerIsError = false;

  @override
  void initState() {
    super.initState();
    _syncSelectedDetailFromController();
  }

  @override
  void didUpdateWidget(covariant AiDraftsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialDraftId != widget.initialDraftId) {
      _autoSyncedDraftId = null;
      _syncSelectedDetailFromController();
    }
  }

  void _syncSelectedDetailFromController() {
    final AiDraftDetail? detail = widget.draftsController.selectedDraft;
    final String? targetId = widget.initialDraftId?.trim();
    if (detail != null &&
        targetId != null &&
        targetId.isNotEmpty &&
        detail.summary.id == targetId &&
        _autoSyncedDraftId != targetId) {
      _autoSyncedDraftId = targetId;
      _loadedDetailId = detail.summary.id;
      _selectedIndices
        ..clear()
        ..addAll(List<int>.generate(detail.items.length, (int i) => i));
    }
  }

  Future<void> _openDraft(AiDraftSummary draft) async {
    setState(() {
      _busy = true;
      _banner = null;
      _bannerIsError = false;
    });
    try {
      final AiDraftDetail detail =
          await widget.draftsController.openDraft(draft.id);
      if (mounted) {
        setState(() {
          _loadedDetailId = detail.summary.id;
          _selectedIndices
            ..clear()
            ..addAll(List<int>.generate(detail.items.length, (int i) => i));
          _busy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _banner = 'Could not load draft details.';
          _bannerIsError = true;
        });
      }
    }
  }

  Future<void> _editDraftItem(AiDraftDetail detail, int index) async {
    final DraftTaskItem current = detail.items[index];
    String rawTitle = current.title;
    String rawDesc = current.description ?? '';
    String rawDue = formatShortIsoDate(current.suggestedDueDate);

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Edit Proposed Task'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextFormField(
                initialValue: rawTitle,
                decoration: const InputDecoration(labelText: 'Title'),
                autofocus: true,
                onChanged: (String v) => rawTitle = v,
              ),
              const SizedBox(height: AsodyaSpacing.md),
              TextFormField(
                initialValue: rawDesc,
                minLines: 2,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
                onChanged: (String v) => rawDesc = v,
              ),
              const SizedBox(height: AsodyaSpacing.md),
              TextFormField(
                initialValue: rawDue,
                decoration: const InputDecoration(
                  labelText: 'Suggested due date (YYYY-MM-DD)',
                ),
                onChanged: (String v) => rawDue = v,
              ),
            ],
          ),
        ),
        actions: <Widget>[
          AsodyaButton(
            label: 'Cancel',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          AsodyaButton(
            label: 'Save Item',
            size: AsodyaButtonSize.small,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    final String nextTitle = rawTitle.trim();
    final String nextDesc = rawDesc.trim();
    final String nextDue = rawDue.trim();

    if (ok == true && nextTitle.isNotEmpty) {
      final List<DraftTaskItem> updatedItems =
          List<DraftTaskItem>.from(detail.items);
      updatedItems[index] = DraftTaskItem(
        title: nextTitle,
        description: nextDesc.isEmpty ? null : nextDesc,
        suggestedStartDate: current.suggestedStartDate,
        suggestedDueDate: nextDue.isEmpty ? null : nextDue,
        sourceExcerpt: current.sourceExcerpt,
        confidence: current.confidence,
        priority: current.priority,
        isImportant: current.isImportant,
      );
      await widget.draftsController.updateDraft(
        detail.summary.id,
        UpdateDraftRequest(items: updatedItems),
      );
    }
  }

  Future<void> _applySelected(AiDraftDetail detail) async {
    if (_selectedIndices.isEmpty) {
      return;
    }
    setState(() => _busy = true);
    try {
      final List<int> indices = _selectedIndices.toList()..sort();
      final ApplyDraftResult res = await widget.draftsController.acceptDraft(
        detail.summary.id,
        workspaceId: widget.workspaceId,
        selectedIndices: indices,
      );
      if (mounted) {
        setState(() {
          _busy = false;
          _loadedDetailId = null;
          _banner =
              'Created ${res.createdTasks.length} task${res.createdTasks.length == 1 ? '' : 's'} from draft.';
          _bannerIsError = false;
        });
        widget.onDraftApplied();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _banner = 'Could not apply draft.';
          _bannerIsError = true;
        });
      }
    }
  }

  Future<void> _discard(String draftId) async {
    setState(() => _busy = true);
    try {
      await widget.draftsController.rejectDraft(draftId);
      if (mounted) {
        setState(() {
          _busy = false;
          _loadedDetailId = null;
          _banner = 'Draft discarded.';
          _bannerIsError = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _banner = 'Could not discard draft.';
          _bannerIsError = true;
        });
      }
    }
  }

  Future<void> _refreshDrafts() async {
    final DraftsController ctrl = widget.draftsController;
    if (ctrl.isLoading) {
      return;
    }
    setState(() {
      _banner = null;
      _bannerIsError = false;
    });
    await ctrl.loadDrafts();
    if (!mounted) {
      return;
    }
    final DateTime now = DateTime.now();
    final String hh = now.hour.toString().padLeft(2, '0');
    final String mm = now.minute.toString().padLeft(2, '0');
    final String ss = now.second.toString().padLeft(2, '0');
    final String stamp = '$hh:$mm:$ss';

    if (ctrl.errorMessage != null && ctrl.errorMessage!.trim().isNotEmpty) {
      final String err = ctrl.errorMessage!.trim();
      setState(() {
        _banner = '$err ($stamp)';
        _bannerIsError = true;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    if (_loadedDetailId != null &&
        ctrl.drafts.any((AiDraftSummary d) => d.id == _loadedDetailId)) {
      await ctrl.openDraft(_loadedDetailId!);
    }
    if (!mounted) {
      return;
    }
    final int pendingCount = ctrl.pendingDrafts.length;
    final int totalCount = ctrl.drafts.length;
    final String msg = pendingCount > 0
        ? 'Drafts refreshed ($stamp): $pendingCount pending review ($totalCount total).'
        : (totalCount > 0
            ? 'Up to date ($stamp): 0 pending drafts ($totalCount in Applied/Discarded).'
            : 'Up to date ($stamp): 0 AI drafts found.');
    setState(() {
      _bannerIsError = false;
      _banner = msg;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          action: pendingCount == 0 && totalCount > 0 && _filterStatus != null
              ? SnackBarAction(
                  label: 'View All',
                  onPressed: () {
                    if (mounted) {
                      setState(() => _filterStatus = null);
                    }
                  },
                )
              : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: widget.draftsController,
      builder: (BuildContext context, Widget? _) {
        _syncSelectedDetailFromController();
        final DraftsController ctrl = widget.draftsController;
        final String q = widget.searchQuery.trim().toLowerCase();
        final List<AiDraftSummary> filtered = ctrl.drafts
            .where((AiDraftSummary d) {
              if (_filterStatus != null && d.status != _filterStatus) {
                return false;
              }
              if (q.isNotEmpty) {
                final String hay =
                    '${d.sourceNoteId ?? ''} ${d.ownerAppId} ${d.status.value}'
                        .toLowerCase();
                if (!hay.contains(q)) {
                  return false;
                }
              }
              return true;
            })
            .toList();
        final AiDraftDetail? activeDetail =
            ctrl.selectedDraft?.summary.id == _loadedDetailId
                ? ctrl.selectedDraft
                : null;
        final double viewportWidth = MediaQuery.sizeOf(context).width;

        return RefreshIndicator(
          onRefresh: _refreshDrafts,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(
              AsodyaSpacing.isMobile(viewportWidth)
                  ? AsodyaSpacing.md
                  : AsodyaSpacing.lg,
            ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AsodyaSpacing.contentMaxWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  AsodyaWorkspaceHeader(
                    title: 'AI Drafts Inbox',
                    subtitle:
                        'Review, edit, apply, or discard tasks extracted from your notes before they enter your workspace.',
                    countLabel: '${filtered.length} drafts',
                    countTone: AsodyaBadgeTone.info,
                    bottomSpacing: AsodyaSpacing.md,
                    actions: <Widget>[
                      AsodyaButton(
                        label: ctrl.isLoading ? 'Refreshing...' : 'Refresh',
                        size: AsodyaButtonSize.small,
                        variant: AsodyaButtonVariant.secondary,
                        loading: ctrl.isLoading,
                        leading: const AsodyaIcon(AsodyaIcons.refresh, size: 14),
                        onPressed: ctrl.isLoading ? null : _refreshDrafts,
                      ),
                    ],
                    toolbar: AsodyaFilterBar<DraftStatus?>(
                      options: <AsodyaFilterOption<DraftStatus?>>[
                        const AsodyaFilterOption<DraftStatus?>(
                          value: DraftStatus.pendingReview,
                          label: 'Pending Review',
                        ),
                        const AsodyaFilterOption<DraftStatus?>(
                          value: DraftStatus.applied,
                          label: 'Applied',
                        ),
                        const AsodyaFilterOption<DraftStatus?>(
                          value: DraftStatus.discarded,
                          label: 'Discarded',
                        ),
                        const AsodyaFilterOption<DraftStatus?>(
                          value: null,
                          label: 'All',
                        ),
                      ],
                      selectedValue: _filterStatus,
                      onSelected:
                          (DraftStatus? next) =>
                              setState(() => _filterStatus = next),
                    ),
                  ),
                  const SizedBox(height: AsodyaSpacing.md),
                  // Explicit AI07 capability gate notice for complex generation.
                  AsodyaCard(
                    maxWidth: 760,
                    padding: const EdgeInsets.all(AsodyaSpacing.md),
                    child: Row(
                      children: <Widget>[
                        const AsodyaBadge(
                          label: 'AI OUTPUT',
                          tone: AsodyaBadgeTone.info,
                          uppercase: true,
                        ),
                        const SizedBox(width: AsodyaSpacing.md),
                        Expanded(
                          child: Text(
                            'Simple To-Do extraction is active. Complex project and milestone generation stays gated.',
                            style: textTheme.bodySmall?.copyWith(
                              color: tokens.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_banner != null || ctrl.errorMessage != null) ...<Widget>[
                    const SizedBox(height: AsodyaSpacing.md),
                    AsodyaBadge(
                      label: _banner ?? ctrl.errorMessage!,
                      tone: (_bannerIsError ||
                              (_banner == null && ctrl.errorMessage != null))
                          ? AsodyaBadgeTone.danger
                          : AsodyaBadgeTone.info,
                      accentEdge: (_bannerIsError ||
                              (_banner == null && ctrl.errorMessage != null))
                          ? AsodyaAccentEdge.left
                          : null,
                    ),
                  ],
                  const SizedBox(height: AsodyaSpacing.lg),
                  if (ctrl.isLoading && ctrl.drafts.isEmpty && _banner == null)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AsodyaSpacing.xxl),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (filtered.isEmpty)
                    AsodyaEmptyState(
                      state: AsodyaVisualState.emptyTasks,
                      title: 'AI Drafts inbox is clear',
                      body: _filterStatus == DraftStatus.pendingReview &&
                              ctrl.drafts.isNotEmpty
                          ? 'No pending drafts right now. ${ctrl.drafts.length} previous draft(s) are in Applied or Discarded.'
                          : 'Select text in Annotations to generate task drafts for review here.',
                      primaryActionLabel:
                          ctrl.isLoading ? 'Refreshing...' : 'Refresh Drafts',
                      onPrimaryAction: ctrl.isLoading ? null : _refreshDrafts,
                      secondaryActionLabel:
                          _filterStatus == DraftStatus.pendingReview &&
                                  ctrl.drafts.isNotEmpty
                              ? 'View All (${ctrl.drafts.length})'
                              : null,
                      onSecondaryAction:
                          _filterStatus == DraftStatus.pendingReview &&
                                  ctrl.drafts.isNotEmpty
                              ? () => setState(() => _filterStatus = null)
                              : null,
                    )
                  else
                    LayoutBuilder(
                      builder:
                          (BuildContext context, BoxConstraints constraints) {
                        final bool isDesktop = AsodyaSpacing.isDesktop(
                          constraints.maxWidth.isFinite
                              ? constraints.maxWidth
                              : MediaQuery.sizeOf(context).width,
                        );
                        final Widget listCol = Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            for (final AiDraftSummary draft in filtered) ...<Widget>[
                              _buildDraftSummaryCard(
                                context,
                                tokens,
                                textTheme,
                                draft,
                                selected: _loadedDetailId == draft.id,
                              ),
                              const SizedBox(height: AsodyaSpacing.sm),
                            ],
                          ],
                        );

                        if (activeDetail == null) {
                          return listCol;
                        }

                        final Widget detailPane = _buildDraftDetailPane(
                          context,
                          tokens,
                          textTheme,
                          activeDetail,
                        );

                        return isDesktop
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Expanded(flex: 2, child: listCol),
                                  const SizedBox(width: AsodyaSpacing.lg),
                                  Expanded(flex: 3, child: detailPane),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  listCol,
                                  const SizedBox(height: AsodyaSpacing.lg),
                                  detailPane,
                                ],
                              );
                      },
                    ),
                ],
              ),
            ),
          ),
          ),
        );
      },
    );
  }

  Widget _buildDraftSummaryCard(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    AiDraftSummary draft, {
    required bool selected,
  }) {
    final AsodyaBadgeTone statusTone = switch (draft.status) {
      DraftStatus.pendingReview => AsodyaBadgeTone.caution,
      DraftStatus.applied => AsodyaBadgeTone.success,
      DraftStatus.discarded => AsodyaBadgeTone.neutral,
      DraftStatus.expired => AsodyaBadgeTone.danger,
    };

    return AsodyaCard(
      maxWidth: 560,
      accentEdge: selected ? AsodyaAccentEdge.left : null,
      accentColor: selected ? tokens.brandPurple : null,
      borderColor: selected ? tokens.brandPurple : tokens.border,
      padding: const EdgeInsets.all(AsodyaSpacing.md),
      onTap: () => _openDraft(draft),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            children: <Widget>[
              const AsodyaBadge(
                label: 'AI OUTPUT',
                tone: AsodyaBadgeTone.info,
                uppercase: true,
              ),
              AsodyaBadge(label: draft.status.value, tone: statusTone),
              AsodyaBadge(
                label: draft.ownerAppId,
                tone: AsodyaBadgeTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.sm),
          Text(
            draft.sourceNoteId != null
                ? 'Draft from note ${draft.sourceNoteId}'
                : 'Extracted task proposal',
            style: textTheme.titleSmall?.copyWith(
              color: tokens.inkPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          Text(
            'Expires ${formatShortIsoDate(draft.expiresAt)}',
            style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildDraftDetailPane(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    AiDraftDetail detail,
  ) {
    final bool editable = detail.summary.status.isEditable;

    return AsodyaCard(
      maxWidth: 680,
      padding: const EdgeInsets.all(AsodyaSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const AsodyaBadge(
                label: 'AI OUTPUT',
                tone: AsodyaBadgeTone.info,
                uppercase: true,
              ),
              const SizedBox(width: AsodyaSpacing.sm),
              Expanded(
                child: Text(
                  '${detail.items.length} proposed item${detail.items.length == 1 ? '' : 's'}',
                  style: textTheme.titleMedium?.copyWith(
                    color: tokens.inkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (detail.sourceExcerpt != null &&
              detail.sourceExcerpt!.isNotEmpty) ...<Widget>[
            const SizedBox(height: AsodyaSpacing.md),
            Container(
              padding: const EdgeInsets.all(AsodyaSpacing.md),
              decoration: BoxDecoration(
                color: tokens.surfaceL2,
                borderRadius: AsodyaRadius.controlBorder,
                border: Border.all(color: tokens.border),
              ),
              child: Text(
                detail.sourceExcerpt!,
                style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
              ),
            ),
          ],
          const SizedBox(height: AsodyaSpacing.md),
          for (int i = 0; i < detail.items.length; i++) ...<Widget>[
            _buildDraftItemRow(
              context,
              tokens,
              textTheme,
              detail,
              i,
              editable: editable,
            ),
            const SizedBox(height: AsodyaSpacing.xs),
          ],
          if (editable) ...<Widget>[
            const SizedBox(height: AsodyaSpacing.lg),
            Divider(height: 1, color: tokens.border),
            const SizedBox(height: AsodyaSpacing.md),
            Wrap(
              spacing: AsodyaSpacing.sm,
              runSpacing: AsodyaSpacing.sm,
              alignment: WrapAlignment.end,
              children: <Widget>[
                AsodyaButton(
                  key: AiDraftsView.discardDraftButtonKey,
                  label: 'Discard Draft',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.danger,
                  loading: _busy,
                  onPressed: () => _discard(detail.summary.id),
                ),
                AsodyaButton(
                  key: AiDraftsView.applyDraftButtonKey,
                  label: 'Apply Selected (${_selectedIndices.length})',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.limeConfirm,
                  loading: _busy,
                  onPressed: _selectedIndices.isEmpty
                      ? null
                      : () => _applySelected(detail),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDraftItemRow(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    AiDraftDetail detail,
    int index, {
    required bool editable,
  }) {
    final DraftTaskItem item = detail.items[index];
    final bool checked = _selectedIndices.contains(index);

    return Container(
      padding: const EdgeInsets.all(AsodyaSpacing.sm),
      decoration: BoxDecoration(
        color: tokens.surfaceL2,
        borderRadius: AsodyaRadius.controlBorder,
        border: Border.all(color: tokens.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Checkbox(
            value: checked,
            onChanged: editable
                ? (bool? next) {
                    setState(() {
                      if (next == true) {
                        _selectedIndices.add(index);
                      } else {
                        _selectedIndices.remove(index);
                      }
                    });
                  }
                : null,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  item.title,
                  style: textTheme.titleSmall?.copyWith(
                    color: tokens.inkPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (item.description != null &&
                    item.description!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AsodyaSpacing.xxs),
                  Text(
                    item.description!,
                    style: textTheme.bodySmall?.copyWith(
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
                if (item.suggestedDueDate != null) ...<Widget>[
                  const SizedBox(height: AsodyaSpacing.xs),
                  AsodyaBadge(
                    label: 'Due ${formatShortIsoDate(item.suggestedDueDate)}',
                    tone: AsodyaBadgeTone.info,
                  ),
                ],
              ],
            ),
          ),
          if (editable)
            IconButton(
              key: index == 0 ? AiDraftsView.editItemButtonKey : null,
              tooltip: 'Edit proposed task',
              visualDensity: VisualDensity.compact,
              onPressed: () => _editDraftItem(detail, index),
              icon: AsodyaIcon(
                AsodyaIcons.edit,
                size: 14,
                color: tokens.inkMuted,
              ),
            ),
        ],
      ),
    );
  }
}
