import 'package:flutter/foundation.dart';

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
int? _int(Object? v) => v is num ? v.round() : null;
String? _string(Object? v) => v is String ? v : null;
List<T> _list<T>(Object? v, T Function(Map<String, Object?>) f) => [
  if (v is List<Object?>)
    for (final e in v)
      if (e is Map<String, Object?>) f(e),
];

/// How bad an alert is (C3, API 28): a warning or an alert. A word this
/// build does not know is [warn].
enum AlertSeverity {
  warn,
  alert;

  static AlertSeverity of(Object? value) => value == 'alert' ? alert : warn;
}

/// Where an alert opens in the app (the backend decides): the Machine
/// screen, System, the Timeline or Settings. A word this build does not
/// know opens the Machine screen.
enum AlertTarget {
  machine,
  system,
  timeline,
  settings;

  static AlertTarget of(Object? value) {
    for (final t in values) {
      if (t.name == value) return t;
    }
    return machine;
  }
}

/// `alert` shape: something wrong on the machine that a rule of the backend
/// found, firing from [startedAt] until [resolvedAt]. [title] and
/// [subtitle] are English text the backend wrote and keeps current while it
/// fires, so a [rule] this build does not know still shows; [detail] is the
/// rule's own object.
@immutable
class Alert {
  const Alert({
    required this.id,
    required this.rule,
    required this.key,
    required this.severity,
    required this.firing,
    required this.target,
    required this.title,
    required this.startedAt,
    this.subtitle,
    this.resolvedAt,
    this.ackedAt,
    this.ackedBy,
    this.detail = const {},
  });

  factory Alert.fromJson(Map<String, Object?> json) => Alert(
    id: _int(json['id'])!,
    rule: _string(json['rule']) ?? '',
    key: _string(json['key']) ?? '',
    severity: AlertSeverity.of(json['severity']),
    firing: json['state'] != 'resolved',
    target: AlertTarget.of(json['target']),
    title: _string(json['title']) ?? '',
    subtitle: _string(json['subtitle']),
    startedAt: DateTime.parse(json['started_at']! as String),
    resolvedAt: _date(json['resolved_at']),
    ackedAt: _date(json['acked_at']),
    ackedBy: _string(json['acked_by']),
    detail: switch (json['detail']) {
      final Map<String, Object?> d => d,
      _ => const {},
    },
  );

  final int id;

  /// `disk_space`, `fs_health`, `disk_health`, `unit_down`, `unit_failed`,
  /// `llama_down`, `hermes_down`, `gpu_hot`, `incident_open`,
  /// `runs_failing`, `push_failing` – or one a newer server added.
  final String rule;

  /// What it is about, within its rule (a mount, a unit, a GPU's index).
  final String key;
  final AlertSeverity severity;

  /// Still firing (`state: firing`); false once it is over.
  final bool firing;
  final AlertTarget target;
  final String title;
  final String? subtitle;

  /// When the rule first found it.
  final DateTime startedAt;
  final DateTime? resolvedAt;

  /// Acknowledged on some device: it is off the Dashboard and is said again
  /// only when it gets worse.
  final DateTime? ackedAt;

  /// The device that acknowledged it.
  final String? ackedBy;
  final Map<String, Object?> detail;

  bool get acked => ackedAt != null;

  Map<String, Object?> toJson() => {
    'id': id,
    'rule': rule,
    'key': key,
    'severity': severity.name,
    'state': firing ? 'firing' : 'resolved',
    'target': target.name,
    'title': title,
    'subtitle': subtitle,
    'started_at': startedAt.toIso8601String(),
    'resolved_at': resolvedAt?.toIso8601String(),
    'acked_at': ackedAt?.toIso8601String(),
    'acked_by': ackedBy,
    'detail': detail,
  };
}

/// `alerts` shape (`GET /alerts`): the alerts firing now, alerts before
/// warnings, the newest first – acknowledged ones too; [severity] is the
/// worst of them (`ok`, `warn`, `alert`).
@immutable
class AlertList {
  const AlertList({
    this.alerts = const [],
    this.firing = 0,
    this.unacked = 0,
    this.severity = 'ok',
    this.updatedAt,
  });

  factory AlertList.fromJson(Map<String, Object?> json) => AlertList(
    alerts: _list(json['data'], Alert.fromJson),
    firing: _int(json['firing']) ?? 0,
    unacked: _int(json['unacked']) ?? 0,
    severity: _string(json['severity']) ?? 'ok',
    updatedAt: _date(json['updated_at']),
  );

  final List<Alert> alerts;
  final int firing;
  final int unacked;
  final String severity;
  final DateTime? updatedAt;

  /// The firing alerts nobody acknowledged yet, in the server's order.
  List<Alert> get open => [
    for (final a in alerts)
      if (a.firing && !a.acked) a,
  ];

  Map<String, Object?> toJson() => {
    'data': [for (final a in alerts) a.toJson()],
    'firing': firing,
    'unacked': unacked,
    'severity': severity,
    'updated_at': updatedAt?.toIso8601String(),
  };
}

/// `timeline_alert` shape: the `detail` of an `alert_firing` /
/// `alert_resolved` row of the timeline (API 28). [resolvedAt] and
/// [durationS] only on `alert_resolved`.
@immutable
class TimelineAlert {
  const TimelineAlert({
    required this.alertId,
    required this.rule,
    required this.key,
    required this.target,
    this.startedAt,
    this.resolvedAt,
    this.durationS,
  });

  factory TimelineAlert.fromJson(Map<String, Object?> json) => TimelineAlert(
    alertId: _int(json['alert_id']) ?? 0,
    rule: _string(json['rule']) ?? '',
    key: _string(json['key']) ?? '',
    target: AlertTarget.of(json['target']),
    startedAt: _date(json['started_at']),
    resolvedAt: _date(json['resolved_at']),
    durationS: _int(json['duration_s']),
  );

  final int alertId;
  final String rule;
  final String key;
  final AlertTarget target;
  final DateTime? startedAt;
  final DateTime? resolvedAt;
  final int? durationS;

  Map<String, Object?> toJson() => {
    'alert_id': alertId,
    'rule': rule,
    'key': key,
    'target': target.name,
    'started_at': startedAt?.toIso8601String(),
    'resolved_at': resolvedAt?.toIso8601String(),
    'duration_s': durationS,
  };
}
