import 'package:flutter_test/flutter_test.dart';
import 'package:tasks/core/api_envelope.dart';
import 'package:tasks/domain/models/auth_models.dart';
import 'package:tasks/domain/models/draft_models.dart';
import 'package:tasks/domain/models/planning_models.dart';
import 'package:tasks/domain/models/schedule_models.dart';
import 'package:tasks/domain/models/task_models.dart';
import 'package:tasks/domain/models/workspace_models.dart';
import 'package:tasks/domain/services/recurrence_engine.dart';

void main() {
  group('Domain models JSON parsing and serialization', () {
    test('parses Workspace, TaskDetail, PublicTaskView, and TaskVisibilityState', () {
      final Workspace ws = Workspace.fromJson(<String, dynamic>{
        'id': 'ws-1',
        'slug': 'annotations',
        'name': 'Annotations',
        'kind': 'app',
        'owner_app_id': 'annotations',
        'owner_user_uuid_id': null,
        'allow_tasks_app_writes': true,
        'allow_public_task_sharing': false,
        'visibility': 'private',
        'created_at': '2026-12-27T01:00:00Z',
        'updated_at': '2026-12-27T01:00:00Z',
      });
      expect(ws.isAppBinding, isTrue);
      expect(ws.allowTasksAppWrites, isTrue);
      expect(ws.allowPublicTaskSharing, isFalse);

      final TaskDetail detail = TaskDetail.fromJson(<String, dynamic>{
        'id': 'task-1',
        'workspace_id': 'ws-1',
        'project_id': 'proj-1',
        'list_id': 'list-1',
        'parent_task_id': null,
        'task_key': 'TSK-42',
        'title': 'Ship core models',
        'owner_app_id': 'tasks',
        'created_via_app_id': 'tasks',
        'actor_type': 'human',
        'actor_id': 'u-1',
        'on_behalf_of_user_uuid_id': null,
        'task_kind': 'work_item',
        'status': 'in_progress',
        'workflow_flag_id': 'wf-1',
        'priority': 2,
        'is_important': true,
        'my_day_date': '2026-12-27',
        'horizon': 'semester',
        'horizon_key': '2026-H2',
        'start_date': '2026-12-26',
        'due_date': '2026-12-30',
        'next_due_at': '2026-12-30T09:00:00+07:00',
        'position': 10,
        'visibility': 'private',
        'revision': 3,
        'has_body': true,
        'schema_name': 'task_payload',
        'schema_version': 2,
        'completed_at': null,
        'created_at': '2026-12-26T00:00:00Z',
        'updated_at': '2026-12-27T00:00:00Z',
        'description': 'Implement canonical DDD core',
        'checklist': <Map<String, dynamic>>[
          <String, dynamic>{'id': 'c1', 'title': 'DAL', 'completed': true},
        ],
        'custom_fields': <String, dynamic>{'story_points': 5},
      });
      expect(detail.summary.taskKind, TaskKind.workItem);
      expect(detail.summary.status, TaskStatus.inProgress);
      expect(detail.summary.horizon, TaskHorizon.semester);
      expect(detail.checklist.single.completed, isTrue);
      expect(detail.customFields?['story_points'], 5);

      final UpdateTaskRequest patch = UpdateTaskRequest(
        title: 'Updated title',
        dueDate: const PatchValue<String>.clear(),
        horizon: const PatchValue<TaskHorizon>.value(TaskHorizon.month),
        revision: 3,
      );
      final Map<String, dynamic> patchJson = patch.toJson();
      expect(patchJson['title'], 'Updated title');
      expect(patchJson.containsKey('due_date'), isTrue);
      expect(patchJson['due_date'], isNull);
      expect(patchJson['horizon'], 'month');
      expect(patchJson['revision'], 3);
      expect(patchJson.containsKey('start_date'), isFalse);

      final TaskVisibilityState vis = TaskVisibilityState.fromJson(<String, dynamic>{
        'task_id': 'task-1',
        'visibility': 'public',
        'public_share_id': 'pub_abc123',
        'public_include_description': true,
        'public_include_subtasks': true,
        'public_view': <String, dynamic>{
          'public_share_id': 'pub_abc123',
          'title': 'Ship core models',
          'status': 'in_progress',
          'updated_at': '2026-12-27T00:00:00Z',
          'description': 'Sanitized text',
          'subtasks': <Map<String, dynamic>>[
            <String, dynamic>{
              'title': 'Unit tests',
              'status': 'completed',
              'is_completed': true,
            },
          ],
        },
      });
      expect(vis.isPublic, isTrue);
      expect(vis.publicView?.subtasks?.single.isCompleted, isTrue);
    });

    test('parses GoalDetail, SavedViewExecution variants, AiDraftDetail, and LegalConsentState', () {
      final GoalDetail goal = GoalDetail.fromJson(<String, dynamic>{
        'id': 'g-1',
        'workspace_id': null,
        'owner_user_uuid_id': 'u-1',
        'parent_goal_id': null,
        'user_role_id': 'role-1',
        'title': 'Run marathon',
        'horizon': 'year',
        'horizon_key': '2027',
        'target_value': 42.2,
        'current_value': 21.1,
        'unit': 'km',
        'visibility': 'private',
        'has_body': true,
        'progress': <String, dynamic>{
          'progress_percent': 50.0,
          'linked_tasks_total': 10,
          'linked_tasks_completed': 5,
          'child_goals_count': 2,
        },
        'created_at': '2026-12-27T00:00:00Z',
        'updated_at': '2026-12-27T00:00:00Z',
        'vision': 'Build aerobic endurance',
        'milestones': <Map<String, dynamic>>[
          <String, dynamic>{
            'title': 'Half marathon',
            'target_date': '2027-06-01',
            'completed': true,
          },
        ],
      });
      expect(goal.summary.progress.progressPercent, 50.0);
      expect(goal.milestones.single.completed, isTrue);

      final SavedViewExecution board = SavedViewExecution.fromJson(<String, dynamic>{
        'view_type': 'board',
        'view_id': 'v-1',
        'workspace_id': 'ws-1',
        'name': 'Sprint Board',
        'total_count': 0,
        'group_by': 'status',
        'columns': <Map<String, dynamic>>[
          <String, dynamic>{
            'key': 'todo',
            'label': 'To Do',
            'count': 0,
            'items': <Object>[],
          },
        ],
      });
      expect(board, isA<BoardSavedViewExecution>());
      expect((board as BoardSavedViewExecution).columns.single.key, 'todo');

      final AiDraftDetail draft = AiDraftDetail.fromJson(<String, dynamic>{
        'id': 'd-1',
        'owner_app_id': 'annotations',
        'user_uuid_id': 'u-1',
        'source_note_id': 'note-9',
        'status': 'pending_review',
        'schema_name': 'ai_draft_payload',
        'schema_version': 2,
        'expires_at': '2027-01-03T00:00:00Z',
        'created_at': '2026-12-27T00:00:00Z',
        'updated_at': '2026-12-27T00:00:00Z',
        'draft_kind': 'simple_tasks',
        'model_id': 'cortex-t0',
        'items': <Map<String, dynamic>>[
          <String, dynamic>{'title': 'Review chapter 4', 'priority': 1},
        ],
      });
      expect(draft.summary.status.isEditable, isTrue);
      expect(draft.items.single.title, 'Review chapter 4');

      final LegalConsentState legal = LegalConsentState.fromJson(<String, dynamic>{
        'terms_of_service': <String, dynamic>{
          'accepted': true,
          'version': '2026-09-14',
          'accepted_at': '2026-12-01T00:00:00Z',
          'current_version': '2026-09-14',
        },
        'privacy_policy': <String, dynamic>{
          'accepted': false,
          'version': null,
          'accepted_at': null,
          'current_version': '2026-09-14',
        },
      });
      expect(legal.allAccepted, isFalse);
      expect(legal.pendingDocumentTypes, <String>['privacy_policy']);
    });
  });

  group('RecurrenceEngine schedules and horizons', () {
    test('validates specs across all schedule modes', () {
      expect(RecurrenceEngine.validateSpec(const ScheduleSpec.none()), isNull);
      expect(
        RecurrenceEngine.validateSpec(
          const ScheduleSpec(mode: ScheduleMode.single),
        ),
        isNotNull,
      );
      expect(
        RecurrenceEngine.validateSpec(
          const ScheduleSpec(
            mode: ScheduleMode.interval,
            everyN: 0,
            unit: IntervalUnit.day,
          ),
        ),
        isNotNull,
      );
      expect(
        RecurrenceEngine.validateSpec(
          const ScheduleSpec(
            mode: ScheduleMode.customDates,
            customDates: <String>['2027-01-20', '2027-03-04'],
          ),
        ),
        isNull,
      );
      expect(
        RecurrenceEngine.validateSpec(
          const ScheduleSpec(
            mode: ScheduleMode.customCycle,
            cycleOffsets: <int>[1, 3, 7, 15, 30],
            loopMode: LoopMode.restart,
          ),
        ),
        isNull,
      );
    });

    test('computes interval occurrences including semester and after_completion', () {
      const ScheduleSpec every15Days = ScheduleSpec(
        mode: ScheduleMode.interval,
        startAt: '2026-12-01T09:00:00Z',
        everyN: 15,
        unit: IntervalUnit.day,
        advanceMode: AdvanceMode.afterCompletion,
      );
      final DateTime? next = RecurrenceEngine.computeNextOccurrence(
        every15Days,
        anchor: DateTime.utc(2026, 12, 1, 9),
        completedAt: DateTime.utc(2026, 12, 5, 10),
      );
      expect(next, DateTime.utc(2026, 12, 20, 10));

      const ScheduleSpec semester = ScheduleSpec(
        mode: ScheduleMode.interval,
        startAt: '2026-01-31T09:00:00Z',
        everyN: 1,
        unit: IntervalUnit.semester,
      );
      final DateTime? nextSem = RecurrenceEngine.computeNextOccurrence(
        semester,
        anchor: DateTime.utc(2026, 1, 31, 9),
        completedAt: DateTime.utc(2026, 1, 31, 9),
      );
      expect(nextSem, DateTime.utc(2026, 7, 31, 9));

      const ScheduleSpec monthlyEnd = ScheduleSpec(
        mode: ScheduleMode.interval,
        startAt: '2026-01-31T09:00:00Z',
        everyN: 1,
        unit: IntervalUnit.month,
      );
      final DateTime? febClamped = RecurrenceEngine.computeNextOccurrence(
        monthlyEnd,
        anchor: DateTime.utc(2026, 1, 31, 9),
        completedAt: DateTime.utc(2026, 1, 31, 9),
      );
      expect(febClamped, DateTime.utc(2026, 2, 28, 9));

      const ScheduleSpec weekdays = ScheduleSpec(
        mode: ScheduleMode.interval,
        startAt: '2026-12-28T09:00:00Z', // Monday (1)
        everyN: 1,
        unit: IntervalUnit.week,
        weekdays: <int>[1, 3, 5],
      );
      final DateTime? nextWed = RecurrenceEngine.computeNextOccurrence(
        weekdays,
        anchor: DateTime.utc(2026, 12, 28, 9),
        completedAt: DateTime.utc(2026, 12, 28, 9),
      );
      expect(nextWed, DateTime.utc(2026, 12, 30, 9)); // Wednesday (3)
    });

    test('computes explicit custom_dates list with one-off and yearly repeat', () {
      const ScheduleSpec oneOff = ScheduleSpec(
        mode: ScheduleMode.customDates,
        customDates: <String>['2027-01-20', '2027-03-04', '2027-07-26'],
        repeatYearly: false,
      );
      final List<DateTime> preview = RecurrenceEngine.previewOccurrences(
        oneOff,
        from: DateTime.utc(2027, 1, 1),
        count: 5,
      );
      expect(preview, hasLength(3));
      expect(preview[0].month, 1);
      expect(preview[0].day, 20);
      expect(preview[1].month, 3);
      expect(preview[1].day, 4);
      expect(preview[2].month, 7);
      expect(preview[2].day, 26);

      const ScheduleSpec yearly = ScheduleSpec(
        mode: ScheduleMode.customDates,
        customDates: <String>['2027-01-20', '2027-07-26'],
        repeatYearly: true,
      );
      final DateTime? rolled = RecurrenceEngine.computeNextOccurrence(
        yearly,
        anchor: DateTime.utc(2027, 8, 1),
        completedAt: DateTime.utc(2027, 8, 1),
      );
      expect(rolled?.year, 2028);
      expect(rolled?.month, 1);
      expect(rolled?.day, 20);
    });

    test('computes variable-gap custom_cycle with restart and hold_last', () {
      const ScheduleSpec restartCycle = ScheduleSpec(
        mode: ScheduleMode.customCycle,
        cycleOffsets: <int>[1, 3, 7],
        loopMode: LoopMode.restart,
        cycleIndex: 0,
      );
      final List<DateTime> seq = RecurrenceEngine.previewOccurrences(
        restartCycle,
        from: DateTime.utc(2026, 12, 1),
        count: 4,
      );
      expect(seq[0], DateTime.utc(2026, 12, 2)); // +1
      expect(seq[1], DateTime.utc(2026, 12, 5)); // +3
      expect(seq[2], DateTime.utc(2026, 12, 12)); // +7
      expect(seq[3], DateTime.utc(2026, 12, 13)); // restart +1

      const ScheduleSpec holdCycle = ScheduleSpec(
        mode: ScheduleMode.customCycle,
        cycleOffsets: <int>[2, 10],
        loopMode: LoopMode.holdLast,
        cycleIndex: 1,
      );
      final DateTime? held = RecurrenceEngine.computeNextOccurrence(
        holdCycle,
        anchor: DateTime.utc(2026, 12, 10),
        completedAt: DateTime.utc(2026, 12, 10),
      );
      expect(held, DateTime.utc(2026, 12, 20));
    });

    test('computes canonical horizon keys and inclusive ranges', () {
      final DateTime sample = DateTime.utc(2026, 12, 27);
      expect(RecurrenceEngine.horizonKeyFor(TaskHorizon.day, sample), '2026-12-27');
      expect(RecurrenceEngine.horizonKeyFor(TaskHorizon.week, sample), '2026-W52');
      expect(RecurrenceEngine.horizonKeyFor(TaskHorizon.month, sample), '2026-12');
      expect(RecurrenceEngine.horizonKeyFor(TaskHorizon.quarter, sample), '2026-Q4');
      expect(RecurrenceEngine.horizonKeyFor(TaskHorizon.semester, sample), '2026-H2');
      expect(RecurrenceEngine.horizonKeyFor(TaskHorizon.year, sample), '2026');

      final HorizonDateRange h1 = RecurrenceEngine.dateRangeForHorizon(
        TaskHorizon.semester,
        DateTime.utc(2026, 3, 15),
      );
      expect(h1.horizonKey, '2026-H1');
      expect(h1.start, DateTime.utc(2026, 1, 1));
      expect(h1.end, DateTime.utc(2026, 6, 30, 23, 59, 59));
      expect(h1.contains(DateTime.utc(2026, 4, 1)), isTrue);
      expect(h1.contains(DateTime.utc(2026, 7, 1)), isFalse);
    });
  });
}
