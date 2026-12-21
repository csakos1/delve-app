import 'package:freezed_annotation/freezed_annotation.dart';

part 'run.freezed.dart';
part 'run.g.dart';

/// `run` shape. `status`: queued | starting | running | waiting_for_approval |
/// stopping | reconnecting | completed | cancelled | failed.
@freezed
abstract class Run with _$Run {
  const factory Run({
    required String runId,
    required String conversationId,
    required String status,
    required bool thinking,
    required String origin,
    required DateTime queuedAt,
    DateTime? startedAt,
    DateTime? endedAt,
    Map<String, Object?>? usage,
    Map<String, Object?>? perf,
    String? error,

    /// The local model that ran it ("Qwen3.8-27B · IQ4_XS"); null on old runs.
    String? model,

    /// That model's preset (API 36) – what a chat's model is told by.
    String? preset,

    /// What changed in the chat's project since its last run, as the run
    /// was told (API 36); null without a change.
    String? projectDelta,
  }) = _Run;

  factory Run.fromJson(Map<String, Object?> json) => _$RunFromJson(json);
}

/// `open_run` shape (`GET /runs/open`): a run plus its place in the global
/// queue (`position` = runs ahead of it; 0 = active or next).
@freezed
abstract class OpenRun with _$OpenRun {
  const factory OpenRun({
    required String runId,
    required String conversationId,
    required String status,
    required bool thinking,
    required String origin,
    required DateTime queuedAt,
    DateTime? startedAt,
    DateTime? endedAt,
    Map<String, Object?>? usage,
    Map<String, Object?>? perf,
    String? error,
    String? model,
    String? preset,
    String? projectDelta,
    required int position,
  }) = _OpenRun;

  factory OpenRun.fromJson(Map<String, Object?> json) =>
      _$OpenRunFromJson(json);
}

/// `schedule_run` shape (API 22, `GET /schedules/{id}/runs`): one run of a
/// prompt schedule with the title of its chat (null while it has none).
@freezed
abstract class ScheduleRunEntry with _$ScheduleRunEntry {
  const factory ScheduleRunEntry({
    required String runId,
    required String conversationId,
    required String status,
    required bool thinking,
    required String origin,
    required DateTime queuedAt,
    DateTime? startedAt,
    DateTime? endedAt,
    Map<String, Object?>? usage,
    Map<String, Object?>? perf,
    String? error,
    String? model,
    String? preset,
    String? projectDelta,
    String? conversationTitle,
  }) = _ScheduleRunEntry;

  factory ScheduleRunEntry.fromJson(Map<String, Object?> json) =>
      _$ScheduleRunEntryFromJson(json);
}

/// Run states in which a run still occupies the queue.
const Set<String> openRunStatuses = <String>{
  'queued',
  'starting',
  'running',
  'waiting_for_approval',
  'stopping',
  'reconnecting',
};
