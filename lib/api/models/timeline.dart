import 'package:flutter/foundation.dart';

import 'alerts.dart';

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
int? _int(Object? v) => v is num ? v.round() : null;
String? _string(Object? v) => v is String ? v : null;
List<T> _list<T>(Object? v, T Function(Map<String, Object?>) f) => [
  if (v is List<Object?>)
    for (final e in v)
      if (e is Map<String, Object?>) f(e),
];

/// How much a row of the timeline matters (C2, API 27), in rising order;
/// the backend decides. A word this build does not know is [info].
enum TimelineSeverity {
  info,
  warn,
  alert;

  static TimelineSeverity of(Object? value) => switch (value) {
    'warn' => warn,
    'alert' => alert,
    _ => info,
  };
}

/// The categories the timeline can be narrowed to (`?category=`).
enum TimelineCategory {
  system,
  llama,
  runs,
  packages,
  incidents,

  /// The alerts' rows (C3, API 28): one when an alert fires or gets worse,
  /// one when it is over.
  alerts;

  static TimelineCategory? of(Object? value) {
    for (final c in values) {
      if (c.name == value) return c;
    }
    return null;
  }
}

/// `timeline` shape (`GET /timeline`): the rows newest first by when the
/// thing happened; [more]: older rows follow (asked with `before`, the id
/// of the last one here).
@immutable
class TimelinePage {
  const TimelinePage({
    required this.events,
    required this.more,
    this.updatedAt,
  });

  factory TimelinePage.fromJson(Map<String, Object?> json) => TimelinePage(
    events: _list(json['data'], TimelineEvent.fromJson),
    more: json['more'] == true,
    updatedAt: _date(json['updated_at']),
  );

  final List<TimelineEvent> events;
  final bool more;
  final DateTime? updatedAt;

  Map<String, Object?> toJson() => {
    'data': [for (final e in events) e.toJson()],
    'more': more,
    'updated_at': updatedAt?.toIso8601String(),
  };
}

/// `timeline_event` shape: one thing that happened on the machine. [title]
/// and [subtitle] are English text the backend wrote, so a [kind] this
/// build does not know still shows; [detail] is the kind's own object (the
/// list leaves a transaction's package names out, `GET /timeline/{id}` has
/// them).
@immutable
class TimelineEvent {
  const TimelineEvent({
    required this.id,
    required this.at,
    required this.kind,
    required this.category,
    required this.severity,
    required this.title,
    this.subtitle,
    this.detail = const {},
  });

  factory TimelineEvent.fromJson(Map<String, Object?> json) => TimelineEvent(
    id: _int(json['id'])!,
    at: DateTime.parse(json['at']! as String),
    kind: _string(json['kind']) ?? '',
    category: _string(json['category']) ?? '',
    severity: TimelineSeverity.of(json['severity']),
    title: _string(json['title']) ?? '',
    subtitle: _string(json['subtitle']),
    detail: switch (json['detail']) {
      final Map<String, Object?> d => d,
      _ => const {},
    },
  );

  final int id;

  /// When it happened (not when it was written): a missed schedule stands
  /// before the boot that found it.
  final DateTime at;

  /// `boot`, `backend_start`, `unit_down`, `unit_up`, `unit_failed`,
  /// `llama_stop`, `llama_start`, `llama_switch`, `llama_switch_failed`,
  /// `run_failed`, `schedule_missed`, `packages`, `incident_opened`,
  /// `incident_closed`, `alert_firing`, `alert_resolved` (API 28), `action`,
  /// `boot_report` (API 32) – or one a newer server added.
  final String kind;

  /// `system`, `llama`, `runs`, `packages`, `incidents`, `alerts`.
  final String category;
  final TimelineSeverity severity;
  final String title;
  final String? subtitle;
  final Map<String, Object?> detail;

  /// A pacman transaction: its row opens the package list.
  bool get isPackages => kind == 'packages';

  /// The chat of a failed run (null for any other row).
  String? get conversationId =>
      kind == 'run_failed' ? _string(detail['conversation_id']) : null;

  /// [detail] read as an alert's (an `alert_firing` / `alert_resolved`
  /// row, C3); null for any other row.
  TimelineAlert? get alert => kind == 'alert_firing' || kind == 'alert_resolved'
      ? TimelineAlert.fromJson(detail)
      : null;

  /// [detail] read as a quick action's (an `action` row, C4); null for any
  /// other row.
  TimelineAction? get action =>
      kind == 'action' ? TimelineAction.fromJson(detail) : null;

  /// [detail] read as how the computer came up (a `boot_report` row, C4);
  /// null for any other row.
  TimelineBootReport? get bootReport =>
      kind == 'boot_report' ? TimelineBootReport.fromJson(detail) : null;

  /// [detail] read as a transaction (a `packages` row).
  TimelinePackages get packages => TimelinePackages.fromJson(detail);

  Map<String, Object?> toJson() => {
    'id': id,
    'at': at.toIso8601String(),
    'kind': kind,
    'category': category,
    'severity': severity.name,
    'title': title,
    'subtitle': subtitle,
    'detail': detail,
  };
}

/// `timeline_boot` shape: the detail of a `boot` row.
@immutable
class TimelineBoot {
  const TimelineBoot({this.bootId});

  factory TimelineBoot.fromJson(Map<String, Object?> json) =>
      TimelineBoot(bootId: _string(json['boot_id']));

  final String? bootId;

  Map<String, Object?> toJson() => {'boot_id': bootId};
}

/// `timeline_backend_start` shape: the detail of a `backend_start` row.
@immutable
class TimelineBackendStart {
  const TimelineBackendStart({this.version, this.revision});

  factory TimelineBackendStart.fromJson(Map<String, Object?> json) =>
      TimelineBackendStart(
        version: _string(json['version']),
        revision: _string(json['revision']),
      );

  final String? version;
  final String? revision;

  Map<String, Object?> toJson() => {'version': version, 'revision': revision};
}

/// `timeline_unit` shape: the detail of `unit_down`, `unit_up` and
/// `unit_failed` – the unit, its manager and systemd's words for its state.
@immutable
class TimelineUnit {
  const TimelineUnit({
    this.scope,
    this.unit,
    this.active,
    this.sub,
    this.result,
    this.description,
    this.downS,
  });

  factory TimelineUnit.fromJson(Map<String, Object?> json) => TimelineUnit(
    scope: _string(json['scope']),
    unit: _string(json['unit']),
    active: _string(json['active']),
    sub: _string(json['sub']),
    result: _string(json['result']),
    description: _string(json['description']),
    downS: _int(json['down_s']),
  );

  /// `system`, `operator`, `agent`.
  final String? scope;
  final String? unit;
  final String? active;
  final String? sub;
  final String? result;

  /// Of a failed unit nobody watches.
  final String? description;

  /// `unit_up`: how long it was down.
  final int? downS;

  Map<String, Object?> toJson() => {
    'scope': scope,
    'unit': unit,
    'active': active,
    'sub': sub,
    'result': result,
    'description': description,
    'down_s': downS,
  };
}

/// `timeline_llama` shape: the detail of the `llama_*` rows – who asked
/// ([by], the device's name), the models as shown, and why a switch failed.
@immutable
class TimelineLlama {
  const TimelineLlama({
    this.by,
    this.model,
    this.previous,
    this.error,
    this.down = false,
    this.elapsedS,
  });

  factory TimelineLlama.fromJson(Map<String, Object?> json) => TimelineLlama(
    by: _string(json['by']),
    model: _string(json['model']),
    previous: _string(json['previous']),
    error: _string(json['error']),
    down: json['down'] == true,
    elapsedS: _int(json['elapsed_s']),
  );

  final String? by;
  final String? model;
  final String? previous;

  /// `exited` or `timeout` (`llama_switch_failed`).
  final String? error;

  /// The model before did not come back either.
  final bool down;
  final int? elapsedS;

  Map<String, Object?> toJson() => {
    'by': by,
    'model': model,
    'previous': previous,
    'error': error,
    'down': down,
    'elapsed_s': elapsedS,
  };
}

/// `timeline_run` shape: the detail of a `run_failed` row.
@immutable
class TimelineRun {
  const TimelineRun({this.runId, this.conversationId, this.error, this.origin});

  factory TimelineRun.fromJson(Map<String, Object?> json) => TimelineRun(
    runId: _string(json['run_id']),
    conversationId: _string(json['conversation_id']),
    error: _string(json['error']),
    origin: _string(json['origin']),
  );

  final String? runId;
  final String? conversationId;
  final String? error;

  /// `app`, `late_approval`, `schedule`, `system`.
  final String? origin;

  Map<String, Object?> toJson() => {
    'run_id': runId,
    'conversation_id': conversationId,
    'error': error,
    'origin': origin,
  };
}

/// `timeline_schedule` shape: the detail of a `schedule_missed` row.
@immutable
class TimelineSchedule {
  const TimelineSchedule({
    this.scheduleId,
    this.name,
    this.kind,
    this.missedAt,
    this.nextRunAt,
  });

  factory TimelineSchedule.fromJson(Map<String, Object?> json) =>
      TimelineSchedule(
        scheduleId: _string(json['schedule_id']),
        name: _string(json['name']),
        kind: _string(json['kind']),
        missedAt: _date(json['missed_at']),
        nextRunAt: _date(json['next_run_at']),
      );

  final String? scheduleId;
  final String? name;
  final String? kind;
  final DateTime? missedAt;
  final DateTime? nextRunAt;

  Map<String, Object?> toJson() => {
    'schedule_id': scheduleId,
    'name': name,
    'kind': kind,
    'missed_at': missedAt?.toIso8601String(),
    'next_run_at': nextRunAt?.toIso8601String(),
  };
}

/// `timeline_packages` shape: the detail of a `packages` row – one pacman
/// transaction. The five counts are whole even where [packagesTruncated]
/// says that not every package is named; [packages] is empty in the list
/// (the single row has them).
@immutable
class TimelinePackages {
  const TimelinePackages({
    required this.result,
    this.command,
    this.startedAt,
    this.endedAt,
    this.upgraded = 0,
    this.installed = 0,
    this.removed = 0,
    this.reinstalled = 0,
    this.downgraded = 0,
    this.warnings = 0,
    this.pacnew = 0,
    this.packages = const [],
    this.hasPackages = false,
    this.packagesTruncated = false,
  });

  factory TimelinePackages.fromJson(Map<String, Object?> json) =>
      TimelinePackages(
        result: _string(json['result']) ?? '',
        command: _string(json['command']),
        startedAt: _date(json['started_at']),
        endedAt: _date(json['ended_at']),
        upgraded: _int(json['upgraded']) ?? 0,
        installed: _int(json['installed']) ?? 0,
        removed: _int(json['removed']) ?? 0,
        reinstalled: _int(json['reinstalled']) ?? 0,
        downgraded: _int(json['downgraded']) ?? 0,
        warnings: _int(json['warnings']) ?? 0,
        pacnew: _int(json['pacnew']) ?? 0,
        packages: _list(json['packages'], TimelinePackage.fromJson),
        hasPackages: json['packages'] is List<Object?>,
        packagesTruncated: json['packages_truncated'] == true,
      );

  /// `completed`, `failed`, `interrupted`, `unfinished`.
  final String result;

  /// What pacman logged before it (`pacman -Syu`); null for a transaction
  /// of another program (pamac).
  final String? command;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final int upgraded;
  final int installed;
  final int removed;
  final int reinstalled;
  final int downgraded;
  final int warnings;

  /// How many `.pacnew` files it left.
  final int pacnew;
  final List<TimelinePackage> packages;

  /// The row came with its package list (the single row, not the list's).
  final bool hasPackages;
  final bool packagesTruncated;

  /// Packages the transaction touched.
  int get total => upgraded + installed + removed + reinstalled + downgraded;

  Map<String, Object?> toJson() => {
    'result': result,
    'command': command,
    'started_at': startedAt?.toIso8601String(),
    'ended_at': endedAt?.toIso8601String(),
    'upgraded': upgraded,
    'installed': installed,
    'removed': removed,
    'reinstalled': reinstalled,
    'downgraded': downgraded,
    'warnings': warnings,
    'pacnew': pacnew,
    if (hasPackages) 'packages': [for (final p in packages) p.toJson()],
    'packages_truncated': packagesTruncated,
  };
}

/// `timeline_package` shape: one package of a transaction. [oldVersion] is
/// null for an installed one, [newVersion] for a removed one.
@immutable
class TimelinePackage {
  const TimelinePackage({
    required this.action,
    required this.name,
    this.oldVersion,
    this.newVersion,
  });

  factory TimelinePackage.fromJson(Map<String, Object?> json) =>
      TimelinePackage(
        action: _string(json['action']) ?? '',
        name: _string(json['name']) ?? '',
        oldVersion: _string(json['old']),
        newVersion: _string(json['new']),
      );

  /// `upgraded`, `installed`, `removed`, `reinstalled`, `downgraded`.
  final String action;
  final String name;
  final String? oldVersion;
  final String? newVersion;

  Map<String, Object?> toJson() => {
    'action': action,
    'name': name,
    'old': oldVersion,
    'new': newVersion,
  };
}

/// `timeline_incident` shape: the detail of `incident_opened` and
/// `incident_closed` – one of the agent's cron incidents.
@immutable
class TimelineIncident {
  const TimelineIncident({
    this.id,
    this.job,
    this.state,
    this.type,
    this.error,
    this.firstSeen,
    this.lastSeen,
  });

  factory TimelineIncident.fromJson(Map<String, Object?> json) =>
      TimelineIncident(
        id: _string(json['id']),
        job: _string(json['job']),
        state: _string(json['state']),
        type: _string(json['type']),
        error: _string(json['error']),
        firstSeen: _string(json['first_seen']),
        lastSeen: _string(json['last_seen']),
      );

  final String? id;
  final String? job;

  /// `detected`, `alerted`, `resolved`, `closed`.
  final String? state;
  final String? type;
  final String? error;
  final String? firstSeen;
  final String? lastSeen;

  Map<String, Object?> toJson() => {
    'id': id,
    'job': job,
    'state': state,
    'type': type,
    'error': error,
    'first_seen': firstSeen,
    'last_seen': lastSeen,
  };
}

/// `timeline_action` shape: the detail of an `action` row (C4, API 32) –
/// which one, who asked, how it went; the action's own fields follow
/// (pacman_cache: removed, bytes, left; reboot: in_s, …) and stay in
/// [fields].
@immutable
class TimelineAction {
  const TimelineAction({
    this.action,
    this.by,
    this.result,
    this.error,
    this.fields = const {},
  });

  factory TimelineAction.fromJson(Map<String, Object?> json) => TimelineAction(
    action: _string(json['action']),
    by: _string(json['by']),
    result: _string(json['result']),
    error: _string(json['error']),
    fields: {
      for (final e in json.entries)
        if (!_actionKeys.contains(e.key)) e.key: e.value,
    },
  );

  static const _actionKeys = {'action', 'by', 'result', 'error'};

  final String? action;
  final String? by;

  /// `ok`, `started`, `failed`.
  final String? result;
  final String? error;
  final Map<String, Object?> fields;

  Map<String, Object?> toJson() => {
    'action': action,
    'by': by,
    'result': result,
    'error': error,
    ...fields,
  };
}

/// `timeline_boot_report` shape: the detail of a `boot_report` row (C4, API
/// 32) – in how many seconds after the boot the server saw llama-server and
/// Hermes answer (null: not within [waitedS]), the units failed by then, and
/// the device that asked for the reboot.
@immutable
class TimelineBootReport {
  const TimelineBootReport({
    this.bootId,
    this.bootedAt,
    this.llamaS,
    this.llamaWanted = true,
    this.hermesS,
    this.failed = const [],
    this.askedBy,
    this.askedAt,
    this.wokenAt,
    this.wokenBy,
    this.waitedS,
  });

  factory TimelineBootReport.fromJson(Map<String, Object?> json) =>
      TimelineBootReport(
        bootId: _string(json['boot_id']),
        bootedAt: _date(json['booted_at']),
        llamaS: _int(json['llama_s']),
        llamaWanted: json['llama_wanted'] != false,
        hermesS: _int(json['hermes_s']),
        failed: [
          if (json['failed'] case final List<Object?> units)
            for (final u in units)
              if (u is String) u,
        ],
        askedBy: _string(json['asked_by']),
        askedAt: _date(json['asked_at']),
        wokenAt: _date(json['woken_at']),
        wokenBy: _string(json['woken_by']),
        waitedS: _int(json['waited_s']),
      );

  final String? bootId;
  final DateTime? bootedAt;
  final int? llamaS;

  /// False when llama-server was stopped on purpose (not waited for).
  final bool llamaWanted;
  final int? hermesS;
  final List<String> failed;
  final String? askedBy;
  final DateTime? askedAt;

  /// W2 (API 34): when the waking device sent the wake this boot followed,
  /// and the Tailscale login that asked for it (one per person, not per
  /// device); null when it was not woken, or a reboot from the app explains
  /// the boot.
  final DateTime? wokenAt;
  final String? wokenBy;
  final int? waitedS;

  Map<String, Object?> toJson() => {
    'boot_id': bootId,
    'booted_at': bootedAt?.toIso8601String(),
    'llama_s': llamaS,
    'llama_wanted': llamaWanted,
    'hermes_s': hermesS,
    'failed': failed,
    'asked_by': askedBy,
    'asked_at': askedAt?.toIso8601String(),
    'woken_at': wokenAt?.toIso8601String(),
    'woken_by': wokenBy,
    'waited_s': waitedS,
  };
}
