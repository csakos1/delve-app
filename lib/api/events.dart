// WebSocket frames from the server (delve-backend README, "WebSocket").
//
// Broadcast events arrive as `{type, seq, data}` and become a [ServerEvent];
// replies on one socket (`hello.ok`, `ack`, `error`, `pong`, `keepalive`,
// and `push` for a device without FCM – the desktop app) arrive without `seq` and become a [ConnectionFrame]. An event type this
// build does not know is kept as [UnknownEvent] (additive server changes must
// not break an older app); a known type with a malformed payload throws
// [FormatException].

import 'models/models.dart';

typedef Json = Map<String, Object?>;

/// Any frame the server sends.
sealed class IncomingFrame {
  const IncomingFrame();

  static IncomingFrame parse(Json frame) {
    final type = frame['type'];
    if (type is! String) throw const FormatException('frame without type');
    final raw = frame['data'];
    final Json data = switch (raw) {
      null => const <String, Object?>{},
      final Map<String, Object?> m => m,
      final Map<Object?, Object?> m => Map<String, Object?>.from(m),
      _ => throw FormatException('frame $type: data is not an object'),
    };
    final seq = frame['seq'];
    if (seq is int) return ServerEvent.fromData(type, seq, data);
    final id = frame['id'];
    final ref = id is String ? id : null;
    return switch (type) {
      'hello.ok' => HelloOkFrame(HelloOk.fromJson(data)),
      'ack' => AckFrame(ref, data),
      'error' => ErrorReply(
        ref,
        _str(data, 'code'),
        _strOrNull(data, 'message'),
      ),
      'pong' => PongFrame(ref),
      'keepalive' => const KeepaliveFrame(),
      'push' => PushFrame(data),
      _ => UnknownFrame(type, data),
    };
  }
}

// ---------------------------------------------------------------------------
// connection frames (no seq, never replayed)

sealed class ConnectionFrame extends IncomingFrame {
  const ConnectionFrame();
}

final class HelloOkFrame extends ConnectionFrame {
  const HelloOkFrame(this.hello);
  final HelloOk hello;
}

/// Reply to a client frame; [data] depends on the request (see README table).
final class AckFrame extends ConnectionFrame {
  const AckFrame(this.id, this.data);
  final String? id;
  final Json data;
}

final class ErrorReply extends ConnectionFrame {
  const ErrorReply(this.id, this.code, this.message);
  final String? id;
  final String code;
  final String? message;
}

final class PongFrame extends ConnectionFrame {
  const PongFrame(this.id);
  final String? id;
}

final class KeepaliveFrame extends ConnectionFrame {
  const KeepaliveFrame();
}

/// A push's data on the socket (API 21): the backend sends it to a device
/// without an FCM token – the desktop app – instead of FCM.
final class PushFrame extends ConnectionFrame {
  const PushFrame(this.data);
  final Json data;
}

final class UnknownFrame extends ConnectionFrame {
  const UnknownFrame(this.type, this.data);
  final String type;
  final Json data;
}

// ---------------------------------------------------------------------------
// server events (global seq)

sealed class ServerEvent extends IncomingFrame {
  const ServerEvent(this.seq);

  final int seq;

  /// Event types this build understands; `test/contract_test.dart` checks it
  /// against the backend contract.
  static const Set<String> knownTypes = <String>{
    'conversation.created',
    'conversation.updated',
    'message.created',
    'message.updated',
    'message.delta',
    'message.interim',
    'run.queued',
    'run.started',
    'run.updated',
    'run.finished',
    'tool.started',
    'tool.completed',
    'approval.request',
    'approval.updated',
    'reasoning.final',
    'context.updated',
    'health.status',
    'card.new',
    'system.updated',
    'schedule.updated',
    'schedule.deleted',
    'watch.updated',
    'watch.item',
    'news.updated',
    'inbox.updated',
    'jobs.updated',
    'machine.updated',
    'timeline.updated',
    'alerts.updated',
    'actions.updated',
    'notes.updated',
    'projects.updated',
    'handoffs.updated',
    'error',
  };

  static ServerEvent fromData(String type, int seq, Json d) => switch (type) {
    'conversation.created' => ConversationCreated(
      seq,
      Conversation.fromJson(d),
    ),
    'conversation.updated' => ConversationUpdated(
      seq,
      Conversation.fromJson(d),
    ),
    'message.created' => MessageCreated(
      seq,
      _str(d, 'conversation_id'),
      Message.fromJson(_obj(d, 'message')),
    ),
    'message.updated' => MessageUpdated(
      seq,
      _str(d, 'conversation_id'),
      Message.fromJson(_obj(d, 'message')),
    ),
    'message.delta' => MessageDelta(
      seq,
      conversationId: _str(d, 'conversation_id'),
      runId: _str(d, 'run_id'),
      messageId: _int(d, 'message_id'),
      delta: _str(d, 'delta'),
    ),
    'message.interim' => MessageInterim(
      seq,
      conversationId: _str(d, 'conversation_id'),
      runId: _str(d, 'run_id'),
      messageId: _int(d, 'message_id'),
      text: _str(d, 'text'),
    ),
    'run.queued' => RunQueued(
      seq,
      conversationId: _str(d, 'conversation_id'),
      runId: _str(d, 'run_id'),
      position: _int(d, 'position'),
      thinking: _bool(d, 'thinking'),
      origin: _str(d, 'origin'),
    ),
    'run.started' => RunStarted(
      seq,
      conversationId: _str(d, 'conversation_id'),
      runId: _str(d, 'run_id'),
      queuedId: _strOrNull(d, 'queued_id'),
      thinking: _bool(d, 'thinking'),
    ),
    'run.updated' => RunUpdated(
      seq,
      conversationId: _str(d, 'conversation_id'),
      runId: _str(d, 'run_id'),
      status: _str(d, 'status'),
    ),
    'run.finished' => RunFinished(
      seq,
      conversationId: _str(d, 'conversation_id'),
      runId: _str(d, 'run_id'),
      status: _str(d, 'status'),
      usage: _objOrNull(d, 'usage'),
      error: _strOrNull(d, 'error'),
    ),
    'tool.started' => ToolStarted(
      seq,
      conversationId: _str(d, 'conversation_id'),
      runId: _str(d, 'run_id'),
      step: ToolStep.fromJson(_obj(d, 'step')),
    ),
    'tool.completed' => ToolCompleted(
      seq,
      conversationId: _str(d, 'conversation_id'),
      runId: _str(d, 'run_id'),
      step: ToolStep.fromJson(_obj(d, 'step')),
    ),
    'approval.request' => ApprovalRequested(
      seq,
      Approval.fromJson(d),
      stepId: _intOrNull(d, 'step_id'),
    ),
    'approval.updated' => ApprovalUpdated(seq, Approval.fromJson(d)),
    'reasoning.final' => ReasoningFinal(
      seq,
      conversationId: _str(d, 'conversation_id'),
      runId: _str(d, 'run_id'),
      messageId: _int(d, 'message_id'),
      text: _str(d, 'text'),
    ),
    'context.updated' => ContextUpdated(
      seq,
      conversationId: _str(d, 'conversation_id'),
      runId: _str(d, 'run_id'),
      tokens: _intOrNull(d, 'tokens'),
      max: _intOrNull(d, 'max'),
      pct: _doubleOrNull(d, 'pct'),
      warn: _bool(d, 'warn'),
      source: _str(d, 'source'),
      measuredAt: _date(d, 'measured_at'),
      isFinal: _bool(d, 'final'),
    ),
    'health.status' => HealthStatus(
      seq,
      hermes: _strOrNull(d, 'hermes'),
      hermesVersion: _strOrNull(d, 'hermes_version'),
    ),
    'card.new' => CardNew(seq, AgentCard.fromJson(d)),
    'system.updated' => SystemUpdated(seq, SystemInfo.fromJson(d)),
    'schedule.updated' => ScheduleUpdated(seq, Schedule.fromJson(d)),
    'schedule.deleted' => ScheduleDeleted(seq, _str(d, 'id')),
    'watch.updated' => WatchUpdated(seq, Watch.fromJson(d)),
    'watch.item' => WatchItemSeen(seq, WatchItem.fromJson(d)),
    'news.updated' => NewsUpdated(
      seq,
      fresh: _int(d, 'new'),
      texts: _int(d, 'texts'),
    ),
    'inbox.updated' => InboxUpdated(seq, open: _int(d, 'open')),
    'jobs.updated' => JobsUpdated(seq, running: _int(d, 'running')),
    'machine.updated' => MachineUpdated(seq, state: _str(d, 'state')),
    'timeline.updated' => TimelineUpdated(
      seq,
      latestId: _intOrNull(d, 'latest_id'),
    ),
    'alerts.updated' => AlertsUpdated(
      seq,
      firing: _int(d, 'firing'),
      unacked: _int(d, 'unacked'),
      severity: _str(d, 'severity'),
    ),
    'actions.updated' => ActionsUpdated(seq, name: _str(d, 'name')),
    'notes.updated' => NotesUpdated(
      seq,
      cursor: _int(d, 'seq'),
      by: _str(d, 'by'),
    ),
    'projects.updated' => ProjectsUpdated(
      seq,
      projectId: _strOrNull(d, 'project_id'),
      what: _str(d, 'what'),
      by: _str(d, 'by'),
    ),
    'handoffs.updated' => HandoffsUpdated(
      seq,
      id: _str(d, 'id'),
      conversationId: _str(d, 'conversation_id'),
      projectId: _strOrNull(d, 'project_id'),
      status: _str(d, 'status'),
      step: _int(d, 'step'),
      steps: _int(d, 'steps'),
    ),
    'error' => ServerError(
      seq,
      code: _str(d, 'code'),
      message: _strOrNull(d, 'message'),
      refId: _strOrNull(d, 'ref_id'),
    ),
    _ => UnknownEvent(seq, type, d),
  };
}

final class ConversationCreated extends ServerEvent {
  const ConversationCreated(super.seq, this.conversation);
  final Conversation conversation;
}

final class ConversationUpdated extends ServerEvent {
  const ConversationUpdated(super.seq, this.conversation);
  final Conversation conversation;
}

final class MessageCreated extends ServerEvent {
  const MessageCreated(super.seq, this.conversationId, this.message);
  final String conversationId;
  final Message message;
}

final class MessageUpdated extends ServerEvent {
  const MessageUpdated(super.seq, this.conversationId, this.message);
  final String conversationId;
  final Message message;
}

final class MessageDelta extends ServerEvent {
  const MessageDelta(
    super.seq, {
    required this.conversationId,
    required this.runId,
    required this.messageId,
    required this.delta,
  });
  final String conversationId;
  final String runId;
  final int messageId;
  final String delta;
}

final class MessageInterim extends ServerEvent {
  const MessageInterim(
    super.seq, {
    required this.conversationId,
    required this.runId,
    required this.messageId,
    required this.text,
  });
  final String conversationId;
  final String runId;
  final int messageId;
  final String text;
}

final class RunQueued extends ServerEvent {
  const RunQueued(
    super.seq, {
    required this.conversationId,
    required this.runId,
    required this.position,
    required this.thinking,
    required this.origin,
  });
  final String conversationId;
  final String runId;
  final int position;
  final bool thinking;
  final String origin;
}

/// The queue id (`q_…`) becomes the Hermes id (`run_…`).
final class RunStarted extends ServerEvent {
  const RunStarted(
    super.seq, {
    required this.conversationId,
    required this.runId,
    required this.queuedId,
    required this.thinking,
  });
  final String conversationId;
  final String runId;
  final String? queuedId;
  final bool thinking;
}

final class RunUpdated extends ServerEvent {
  const RunUpdated(
    super.seq, {
    required this.conversationId,
    required this.runId,
    required this.status,
  });
  final String conversationId;
  final String runId;
  final String status;
}

final class RunFinished extends ServerEvent {
  const RunFinished(
    super.seq, {
    required this.conversationId,
    required this.runId,
    required this.status,
    required this.usage,
    required this.error,
  });
  final String conversationId;
  final String runId;
  final String status;
  final Json? usage;
  final String? error;
}

final class ToolStarted extends ServerEvent {
  const ToolStarted(
    super.seq, {
    required this.conversationId,
    required this.runId,
    required this.step,
  });
  final String conversationId;
  final String runId;
  final ToolStep step;
}

final class ToolCompleted extends ServerEvent {
  const ToolCompleted(
    super.seq, {
    required this.conversationId,
    required this.runId,
    required this.step,
  });
  final String conversationId;
  final String runId;
  final ToolStep step;
}

final class ApprovalRequested extends ServerEvent {
  const ApprovalRequested(super.seq, this.approval, {required this.stepId});
  final Approval approval;
  final int? stepId;
}

final class ApprovalUpdated extends ServerEvent {
  const ApprovalUpdated(super.seq, this.approval);
  final Approval approval;
}

final class ReasoningFinal extends ServerEvent {
  const ReasoningFinal(
    super.seq, {
    required this.conversationId,
    required this.runId,
    required this.messageId,
    required this.text,
  });
  final String conversationId;
  final String runId;
  final int messageId;
  final String text;
}

/// `source`: sample | final_read | usage.
final class ContextUpdated extends ServerEvent {
  const ContextUpdated(
    super.seq, {
    required this.conversationId,
    required this.runId,
    required this.tokens,
    required this.max,
    required this.pct,
    required this.warn,
    required this.source,
    required this.measuredAt,
    required this.isFinal,
  });
  final String conversationId;
  final String runId;
  final int? tokens;
  final int? max;
  final double? pct;
  final bool warn;
  final String source;
  final DateTime measuredAt;
  final bool isFinal;
}

/// `hermes`: ok | down.
final class HealthStatus extends ServerEvent {
  const HealthStatus(
    super.seq, {
    required this.hermes,
    required this.hermesVersion,
  });
  final String? hermes;
  final String? hermesVersion;
}

/// Broadcast error, e.g. `thinking_route_not_applied` (ref_id = run id).
final class ServerError extends ServerEvent {
  const ServerError(
    super.seq, {
    required this.code,
    required this.message,
    required this.refId,
  });
  final String code;
  final String? message;
  final String? refId;
}

/// A new dashboard card.
final class CardNew extends ServerEvent {
  const CardNew(super.seq, this.card);
  final AgentCard card;
}

/// The system view changed (llama-server stopped, started, ready again).
final class SystemUpdated extends ServerEvent {
  const SystemUpdated(super.seq, this.system);
  final SystemInfo system;
}

/// A change of the schedule list (B4); kept in memory like the system view.
sealed class ScheduleChange extends ServerEvent {
  const ScheduleChange(super.seq);
}

/// A schedule was created, changed or fired.
final class ScheduleUpdated extends ScheduleChange {
  const ScheduleUpdated(super.seq, this.schedule);
  final Schedule schedule;
}

final class ScheduleDeleted extends ScheduleChange {
  const ScheduleDeleted(super.seq, this.id);
  final String id;
}

/// A change of a watch or its items (W2); kept in memory like schedules.
sealed class WatchChange extends ServerEvent {
  const WatchChange(super.seq);
}

/// A watch was defined, checked, paused, resumed or deleted.
final class WatchUpdated extends WatchChange {
  const WatchUpdated(super.seq, this.watch);
  final Watch watch;
}

/// A listing was seen, judged, sent or freed from hold.
final class WatchItemSeen extends WatchChange {
  const WatchItemSeen(super.seq, this.item);
  final WatchItem item;
}

/// News (N1): a collector round brought [fresh] new stories and / or
/// [texts] article texts; the app reloads what it shows.
final class NewsUpdated extends ServerEvent {
  const NewsUpdated(super.seq, {required this.fresh, required this.texts});
  final int fresh;
  final int texts;
}

/// The Inbox (I0): an item was cleared or a clearing taken back, on any
/// device; [open] items are left. What enters or leaves by itself comes
/// with its own event (an approval, a watcher's listing, News, the system
/// view, a schedule).
final class InboxUpdated extends ServerEvent {
  const InboxUpdated(super.seq, {required this.open});
  final int open;
}

/// The commands running in the desktop's terminals changed (T6): one
/// appeared, ended or said how far it is; [running] are shown now. The list
/// itself is read over REST – the event carries nothing of a command.
final class JobsUpdated extends ServerEvent {
  const JobsUpdated(super.seq, {required this.running});
  final int running;
}

/// The machine's picture changed (C1): a verdict, a count, a file system's
/// whole percent, a disk's reasons or the number of errors. [state] is the
/// machine's verdict (`ok`, `unknown`, `warn`, `alert`); the view itself is
/// read over REST.
final class MachineUpdated extends ServerEvent {
  const MachineUpdated(super.seq, {required this.state});
  final String state;
}

/// Rows were added to the timeline (C2); [latestId] is the newest of them.
/// The rows themselves are read over REST.
final class TimelineUpdated extends ServerEvent {
  const TimelineUpdated(super.seq, {this.latestId});
  final int? latestId;
}

/// The firing alerts changed (C3): how many fire, how many nobody
/// acknowledged, the worst one's severity (`ok`, `warn`, `alert`). The
/// alerts themselves are read over REST.
final class AlertsUpdated extends ServerEvent {
  const AlertsUpdated(
    super.seq, {
    required this.firing,
    required this.unacked,
    required this.severity,
  });
  final int firing;
  final int unacked;
  final String severity;
}

/// A quick action started, ended or changed its last row (C4, API 32);
/// [name] is the action. The list is read over REST.
final class ActionsUpdated extends ServerEvent {
  const ActionsUpdated(super.seq, {required this.name});
  final String name;
}

/// Notes or folders changed (J1, API 35), on any device, by the agent or
/// by the Trash's cleanup ([by]); [cursor] is the newest change's `seq`. The
/// rows themselves are downloaded (`GET /notes/changes`).
final class NotesUpdated extends ServerEvent {
  const NotesUpdated(super.seq, {required this.cursor, required this.by});
  final int cursor;
  final String by;
}

/// A project changed (PR1, API 36), on any device, by the agent or by a
/// handoff ([by]): [what] is `project`, `memory` or `files`; [projectId] is
/// null when it is not about one project (the order). The rows themselves
/// are read again (`GET /projects…`).
final class ProjectsUpdated extends ServerEvent {
  const ProjectsUpdated(
    super.seq, {
    required this.projectId,
    required this.what,
    required this.by,
  });
  final String? projectId;
  final String what;
  final String by;
}

/// A handoff moved on (AT1, API 37): queued, a step further, done, failed
/// or cancelled. The handoff itself is read again (`GET /handoffs/{id}`).
final class HandoffsUpdated extends ServerEvent {
  const HandoffsUpdated(
    super.seq, {
    required this.id,
    required this.conversationId,
    required this.projectId,
    required this.status,
    required this.step,
    required this.steps,
  });
  final String id;
  final String conversationId;
  final String? projectId;
  final String status;
  final int step;
  final int steps;
}

final class UnknownEvent extends ServerEvent {
  const UnknownEvent(super.seq, this.type, this.data);
  final String type;
  final Json data;
}

// ---------------------------------------------------------------------------
// strict field readers

Never _bad(Json d, String key, String want) =>
    throw FormatException('field "$key": expected $want, got ${d[key]}');

String _str(Json d, String key) {
  final v = d[key];
  return v is String ? v : _bad(d, key, 'string');
}

String? _strOrNull(Json d, String key) {
  final v = d[key];
  return v == null || v is String ? v as String? : _bad(d, key, 'string?');
}

int _int(Json d, String key) {
  final v = d[key];
  return v is int ? v : _bad(d, key, 'int');
}

int? _intOrNull(Json d, String key) {
  final v = d[key];
  return v == null || v is int ? v as int? : _bad(d, key, 'int?');
}

double? _doubleOrNull(Json d, String key) {
  final v = d[key];
  if (v == null) return null;
  return v is num ? v.toDouble() : _bad(d, key, 'num?');
}

bool _bool(Json d, String key) {
  final v = d[key];
  return v is bool ? v : _bad(d, key, 'bool');
}

Json _obj(Json d, String key) {
  final v = d[key];
  return v is Map<String, Object?> ? v : _bad(d, key, 'object');
}

Json? _objOrNull(Json d, String key) {
  final v = d[key];
  return v == null || v is Map<String, Object?>
      ? v as Json?
      : _bad(d, key, 'object?');
}

DateTime _date(Json d, String key) {
  final v = d[key];
  final parsed = v is String ? DateTime.tryParse(v) : null;
  return parsed ?? _bad(d, key, 'ISO-8601 date');
}
