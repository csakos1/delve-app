import 'package:flutter/foundation.dart';

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
int? _int(Object? v) => v is num ? v.round() : null;
String? _string(Object? v) => v is String ? v : null;
Map<String, Object?> _map(Object? v) =>
    v is Map<String, Object?> ? v : const <String, Object?>{};

/// The quick actions (C4, API 32; the power-off W2, API 34), in the
/// server's order. A name this build does not know is listed by the server
/// but not shown.
enum ActionName {
  hermesRestart('hermes_restart'),
  smartRefresh('smart_refresh'),
  pacmanCache('pacman_cache'),
  updatesCheck('updates_check'),
  waterLevel('water_level'),
  reboot('reboot'),
  poweroff('poweroff');

  const ActionName(this.wire);

  /// The name in the API (`/actions/{name}`).
  final String wire;

  static ActionName? of(Object? value) {
    for (final a in values) {
      if (a.wire == value) return a;
    }
    return null;
  }

  /// Ends an active run: the server refuses it (409 `run_active`) unless
  /// asked with `force`.
  bool get endsARun => this == hermesRestart || goesDown;

  /// Takes the computer down ten seconds later: held, not tapped; the two
  /// refuse each other while one is on its way (409 `going_down`).
  bool get goesDown => this == reboot || this == poweroff;
}

/// How an action ended the last time: done ([ok]), still under way on the
/// computer ([started]: a cron job, a SMART check until its summary is new),
/// or [failed]. A word this build does not know reads as [ok].
enum ActionResult {
  ok,
  started,
  failed;

  static ActionResult of(Object? value) => switch (value) {
    'started' => started,
    'failed' => failed,
    _ => ok,
  };
}

/// `action_last` shape: what an action did the last time, who asked ([by],
/// the device's name) and – [failed] – the helper's message. [detail] is
/// the action's own object; the getters read the parts the app shows.
@immutable
class ActionLast {
  const ActionLast({
    required this.at,
    required this.result,
    this.by,
    this.error,
    this.detail = const {},
  });

  factory ActionLast.fromJson(Map<String, Object?> json) => ActionLast(
    at: _date(json['at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    by: _string(json['by']),
    result: ActionResult.of(json['result']),
    error: _string(json['error']),
    detail: _map(json['detail']),
  );

  final DateTime at;
  final String? by;
  final ActionResult result;
  final String? error;
  final Map<String, Object?> detail;

  /// pacman_cache: the packages removed and the bytes freed.
  int? get removed => _int(detail['removed']);
  int? get bytes => _int(detail['bytes']);

  /// smart_refresh: when the new SMART summary was written (once [ok]).
  DateTime? get smartAt => _date(detail['smart_at']);

  /// reboot, poweroff: in how many seconds; [already]: one was on its way.
  int? get inS => _int(detail['in_s']);
  bool get already => detail['already'] == true;

  /// poweroff (W2): whether the waking device stopped the follow-ups of a
  /// recent wake first – `ok`, `failed` (a wake of the last 2 minutes may
  /// start the computer again), null without a waking device – and how many
  /// it stopped.
  String? get wakeCancel => _string(detail['wake_cancel']);
  int? get cancelled => _int(detail['cancelled']);

  Map<String, Object?> toJson() => {
    'at': at.toIso8601String(),
    'by': by,
    'result': result.name,
    'error': error,
    'detail': detail,
  };
}

/// `action` shape: one quick action as `GET /actions` lists it and
/// `POST /actions/{name}` answers; [running]: one is under way now.
@immutable
class ActionRow {
  const ActionRow({required this.name, this.running = false, this.last});

  factory ActionRow.fromJson(Map<String, Object?> json) => ActionRow(
    name: _string(json['name']) ?? '',
    running: json['running'] == true,
    last: switch (json['last']) {
      final Map<String, Object?> m => ActionLast.fromJson(m),
      _ => null,
    },
  );

  /// The name as the server says it ([action]: as this build knows it).
  final String name;
  final bool running;

  /// Null until it was done once.
  final ActionLast? last;

  ActionName? get action => ActionName.of(name);

  Map<String, Object?> toJson() => {
    'name': name,
    'running': running,
    'last': last?.toJson(),
  };
}

/// `action_preview` shape: what the package cache cleanup would remove now
/// (a dry run of `paccache -rk2`): [keep] versions of each package stay;
/// [busy]: pacman runs, the cleanup would be refused.
@immutable
class ActionPreview {
  const ActionPreview({
    required this.packages,
    required this.bytes,
    this.keep,
    this.busy = false,
  });

  factory ActionPreview.fromJson(Map<String, Object?> json) => ActionPreview(
    packages: _int(json['packages']) ?? 0,
    bytes: _int(json['bytes']) ?? 0,
    keep: _int(json['keep']),
    busy: json['busy'] == true,
  );

  final int packages;
  final int bytes;
  final int? keep;
  final bool busy;

  Map<String, Object?> toJson() => {
    'packages': packages,
    'bytes': bytes,
    'keep': keep,
    'busy': busy,
  };
}

/// `action_one` shape (`GET /actions/{name}`): the row and its [preview] –
/// the cache cleanup's dry run; null for the others, and when the computer
/// could not say.
@immutable
class ActionDetail {
  const ActionDetail({required this.row, this.preview});

  factory ActionDetail.fromJson(Map<String, Object?> json) => ActionDetail(
    row: ActionRow.fromJson(json),
    preview: switch (json['preview']) {
      final Map<String, Object?> m => ActionPreview.fromJson(m),
      _ => null,
    },
  );

  final ActionRow row;
  final ActionPreview? preview;

  Map<String, Object?> toJson() => {
    ...row.toJson(),
    'preview': preview?.toJson(),
  };
}

/// `actions` shape (`GET /actions`): every quick action in the server's
/// order; [activeRuns] and [queuedRuns] – what a Hermes restart or a reboot
/// ends –, and [jobs]: the terminal commands running now (a reboot ends
/// them too).
@immutable
class ActionList {
  const ActionList({
    required this.actions,
    this.activeRuns = 0,
    this.queuedRuns = 0,
    this.jobs = 0,
    this.updatedAt,
  });

  factory ActionList.fromJson(Map<String, Object?> json) {
    final runs = _map(json['runs']);
    return ActionList(
      actions: [
        if (json['data'] case final List<Object?> rows)
          for (final r in rows)
            if (r is Map<String, Object?>) ActionRow.fromJson(r),
      ],
      activeRuns: _int(runs['active']) ?? 0,
      queuedRuns: _int(runs['queued']) ?? 0,
      jobs: _int(json['jobs']) ?? 0,
      updatedAt: _date(json['updated_at']),
    );
  }

  final List<ActionRow> actions;
  final int activeRuns;
  final int queuedRuns;
  final int jobs;
  final DateTime? updatedAt;

  /// The row of [name], if the server listed it.
  ActionRow? of(ActionName name) {
    for (final a in actions) {
      if (a.name == name.wire) return a;
    }
    return null;
  }

  /// The list with [row] in place of the one of its name.
  ActionList withRow(ActionRow row) => ActionList(
    actions: [for (final a in actions) a.name == row.name ? row : a],
    activeRuns: activeRuns,
    queuedRuns: queuedRuns,
    jobs: jobs,
    updatedAt: updatedAt,
  );

  /// The action done most recently (null when none was ever done).
  ActionRow? get latest {
    ActionRow? best;
    for (final a in actions) {
      final at = a.last?.at;
      if (at == null || a.action == null) continue;
      if (best == null || at.isAfter(best.last!.at)) best = a;
    }
    return best;
  }

  Map<String, Object?> toJson() => {
    'data': [for (final a in actions) a.toJson()],
    'runs': {'active': activeRuns, 'queued': queuedRuns},
    'jobs': jobs,
    'updated_at': updatedAt?.toIso8601String(),
  };
}
