import 'package:flutter/foundation.dart';

/// A verdict of the machine's state (C1, API 26), in rising order: the
/// backend makes it, the app only shows it. [unknown] is “could not be
/// read” (the helper did not answer, a disk without SMART).
enum MachineState {
  ok,
  unknown,
  warn,
  alert;

  static MachineState of(Object? value) => switch (value) {
    'ok' => ok,
    'warn' => warn,
    'alert' => alert,
    _ => unknown,
  };
}

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
int? _int(Object? v) => v is num ? v.round() : null;
double? _double(Object? v) => v is num ? v.toDouble() : null;
List<String> _strings(Object? v) => [
  if (v is List<Object?>)
    for (final s in v)
      if (s is String) s,
];
List<T> _list<T>(Object? v, T Function(Map<String, Object?>) f) => [
  if (v is List<Object?>)
    for (final e in v)
      if (e is Map<String, Object?>) f(e),
];

/// `machine` shape (`GET /machine`): the units, the disks and the journal's
/// errors, each read at its own pace, with one verdict for the machine. A
/// disk that holds no mounted file system and the journal's errors never
/// change [state].
@immutable
class Machine {
  const Machine({
    required this.state,
    required this.units,
    required this.disks,
    required this.errors,
    this.checkedAt,
  });

  factory Machine.fromJson(Map<String, Object?> json) => Machine(
    checkedAt: _date(json['checked_at']),
    state: MachineState.of(json['state']),
    units: MachineUnits.fromJson(json['units']! as Map<String, Object?>),
    disks: MachineDisks.fromJson(json['disks']! as Map<String, Object?>),
    errors: MachineErrorSummary.fromJson(
      json['errors']! as Map<String, Object?>,
    ),
  );

  /// The newest of the three parts' readings.
  final DateTime? checkedAt;
  final MachineState state;
  final MachineUnits units;
  final MachineDisks disks;
  final MachineErrorSummary errors;

  Map<String, Object?> toJson() => {
    'checked_at': checkedAt?.toIso8601String(),
    'state': state.name,
    'units': units.toJson(),
    'disks': disks.toJson(),
    'errors': errors.toJson(),
  };
}

/// The units part: the failed units of the system and of the two user
/// managers, and the watched ones whatever their state. [error] when the
/// helper did not answer (`helper_unavailable`, `unknown_verb` …).
@immutable
class MachineUnits {
  const MachineUnits({
    required this.state,
    this.checkedAt,
    this.error,
    this.failed = 0,
    this.down = 0,
    this.scopes = const [],
  });

  factory MachineUnits.fromJson(Map<String, Object?> json) => MachineUnits(
    state: MachineState.of(json['state']),
    checkedAt: _date(json['checked_at']),
    error: json['error'] as String?,
    failed: _int(json['failed']) ?? 0,
    down: _int(json['down']) ?? 0,
    scopes: _list(json['scopes'], MachineScope.fromJson),
  );

  final MachineState state;
  final DateTime? checkedAt;
  final String? error;

  /// Failed units in all scopes.
  final int failed;

  /// Watched units that are not running.
  final int down;
  final List<MachineScope> scopes;

  /// How many units are watched, and how many of them run.
  int get watched => scopes.fold(0, (n, s) => n + s.watched.length);
  int get running => scopes.fold(
    0,
    (n, s) => n + s.watched.where((u) => u.state == MachineState.ok).length,
  );

  Map<String, Object?> toJson() => {
    'state': state.name,
    'checked_at': checkedAt?.toIso8601String(),
    'error': error,
    'failed': failed,
    'down': down,
    'scopes': [for (final s in scopes) s.toJson()],
  };
}

/// `machine_scope` shape: one systemd manager – `system`, `operator` (the
/// desktop's user) or `agent`. With an [error] that manager did not answer.
@immutable
class MachineScope {
  const MachineScope({
    required this.scope,
    required this.state,
    this.error,
    this.failed = const [],
    this.watched = const [],
  });

  factory MachineScope.fromJson(Map<String, Object?> json) => MachineScope(
    scope: json['scope'] as String? ?? 'system',
    state: MachineState.of(json['state']),
    error: json['error'] as String?,
    failed: _list(json['failed'], MachineFailedUnit.fromJson),
    watched: _list(json['watched'], MachineUnit.fromJson),
  );

  final String scope;
  final MachineState state;
  final String? error;
  final List<MachineFailedUnit> failed;
  final List<MachineUnit> watched;

  /// The failed units nobody watches (a watched one has its own row).
  List<MachineFailedUnit> get unwatchedFailed {
    final names = {for (final w in watched) w.unit};
    return [
      for (final f in failed)
        if (!names.contains(f.unit)) f,
    ];
  }

  Map<String, Object?> toJson() => {
    'scope': scope,
    'error': error,
    'state': state.name,
    'failed': [for (final f in failed) f.toJson()],
    'watched': [for (final w in watched) w.toJson()],
  };
}

/// `machine_unit` shape: a watched unit. [since]: active since then, or –
/// when it does not run – inactive since then. [restarts] in this boot.
@immutable
class MachineUnit {
  const MachineUnit({
    required this.unit,
    required this.state,
    this.load,
    this.active,
    this.sub,
    this.result,
    this.since,
    this.restarts,
  });

  factory MachineUnit.fromJson(Map<String, Object?> json) => MachineUnit(
    unit: json['unit'] as String? ?? '',
    state: MachineState.of(json['state']),
    load: json['load'] as String?,
    active: json['active'] as String?,
    sub: json['sub'] as String?,
    result: json['result'] as String?,
    since: _date(json['since']),
    restarts: _int(json['restarts']),
  );

  final String unit;
  final MachineState state;
  final String? load;
  final String? active;
  final String? sub;
  final String? result;
  final DateTime? since;
  final int? restarts;

  /// systemd's word for where it is: `running`, `listening`, `failed`,
  /// `dead`; `not-found` for a unit systemd does not know.
  String get word =>
      load == 'not-found' ? 'not-found' : sub ?? active ?? load ?? '';

  Map<String, Object?> toJson() => {
    'unit': unit,
    'load': load,
    'active': active,
    'sub': sub,
    'result': result,
    'since': since?.toIso8601String(),
    'restarts': restarts,
    'state': state.name,
  };
}

/// `machine_failed_unit` shape: a unit in the failed state.
@immutable
class MachineFailedUnit {
  const MachineFailedUnit({required this.unit, this.sub, this.description});

  factory MachineFailedUnit.fromJson(Map<String, Object?> json) =>
      MachineFailedUnit(
        unit: json['unit'] as String? ?? '',
        sub: json['sub'] as String?,
        description: json['description'] as String?,
      );

  final String unit;
  final String? sub;
  final String? description;

  Map<String, Object?> toJson() => {
    'unit': unit,
    'sub': sub,
    'description': description,
  };
}

/// The disks part: the mounted file systems and every physical disk.
/// [unusedAttention] counts the disks that need attention but hold no
/// mounted file system – listed with their own verdict, not part of
/// [state]. [smartAt]: when SMART was last read (every six hours).
@immutable
class MachineDisks {
  const MachineDisks({
    required this.state,
    this.checkedAt,
    this.error,
    this.smartAt,
    this.unusedAttention = 0,
    this.filesystems = const [],
    this.disks = const [],
  });

  factory MachineDisks.fromJson(Map<String, Object?> json) => MachineDisks(
    state: MachineState.of(json['state']),
    checkedAt: _date(json['checked_at']),
    error: json['error'] as String?,
    smartAt: _date(json['smart_at']),
    unusedAttention: _int(json['unused_attention']) ?? 0,
    filesystems: _list(json['filesystems'], MachineFilesystem.fromJson),
    disks: _list(json['disks'], MachineDisk.fromJson),
  );

  final MachineState state;
  final DateTime? checkedAt;
  final String? error;
  final DateTime? smartAt;
  final int unusedAttention;
  final List<MachineFilesystem> filesystems;
  final List<MachineDisk> disks;

  /// The root file system, if it is among them.
  MachineFilesystem? get root {
    for (final f in filesystems) {
      if (f.mount == '/') return f;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'state': state.name,
    'checked_at': checkedAt?.toIso8601String(),
    'error': error,
    'smart_at': smartAt?.toIso8601String(),
    'unused_attention': unusedAttention,
    'filesystems': [for (final f in filesystems) f.toJson()],
    'disks': [for (final d in disks) d.toJson()],
  };
}

/// `machine_filesystem` shape: one mounted file system, on its shortest
/// mount point ([mounts] has them all). [reasons]: `space_low`,
/// `space_critical`, `btrfs_errors`, `metadata_low`.
@immutable
class MachineFilesystem {
  const MachineFilesystem({
    required this.state,
    this.source,
    this.mount,
    this.mounts = const [],
    this.fstype,
    this.sizeBytes,
    this.usedBytes,
    this.availBytes,
    this.usedPct,
    this.btrfs,
    this.reasons = const [],
  });

  factory MachineFilesystem.fromJson(Map<String, Object?> json) =>
      MachineFilesystem(
        state: MachineState.of(json['state']),
        source: json['source'] as String?,
        mount: json['mount'] as String?,
        mounts: _strings(json['mounts']),
        fstype: json['fstype'] as String?,
        sizeBytes: _double(json['size_bytes']),
        usedBytes: _double(json['used_bytes']),
        availBytes: _double(json['avail_bytes']),
        usedPct: _double(json['used_pct']),
        btrfs: switch (json['btrfs']) {
          final Map<String, Object?> b => MachineBtrfs.fromJson(b),
          _ => null,
        },
        reasons: _strings(json['reasons']),
      );

  final MachineState state;
  final String? source;
  final String? mount;
  final List<String> mounts;
  final String? fstype;
  final double? sizeBytes;
  final double? usedBytes;
  final double? availBytes;
  final double? usedPct;

  /// btrfs' own counters; null for any other file system.
  final MachineBtrfs? btrfs;
  final List<String> reasons;

  Map<String, Object?> toJson() => {
    'source': source,
    'mount': mount,
    'mounts': mounts,
    'fstype': fstype,
    'size_bytes': sizeBytes,
    'used_bytes': usedBytes,
    'avail_bytes': availBytes,
    'used_pct': usedPct,
    'btrfs': btrfs?.toJson(),
    'state': state.name,
    'reasons': reasons,
  };
}

/// What btrfs says of itself: data and metadata (used of what is allocated
/// to them), what is not allocated yet, and the sum of its error counters.
@immutable
class MachineBtrfs {
  const MachineBtrfs({
    this.dataUsed,
    this.dataTotal,
    this.metadataUsed,
    this.metadataTotal,
    this.unallocatedBytes,
    this.errors,
  });

  factory MachineBtrfs.fromJson(Map<String, Object?> json) {
    Map<String, Object?> part(String key) => switch (json[key]) {
      final Map<String, Object?> m => m,
      _ => const {},
    };
    final data = part('data');
    final metadata = part('metadata');
    return MachineBtrfs(
      dataUsed: _double(data['used_bytes']),
      dataTotal: _double(data['total_bytes']),
      metadataUsed: _double(metadata['used_bytes']),
      metadataTotal: _double(metadata['total_bytes']),
      unallocatedBytes: _double(json['unallocated_bytes']),
      errors: _int(json['errors']),
    );
  }

  final double? dataUsed;
  final double? dataTotal;
  final double? metadataUsed;
  final double? metadataTotal;
  final double? unallocatedBytes;
  final int? errors;

  Map<String, Object?> toJson() => {
    'data': {'used_bytes': dataUsed, 'total_bytes': dataTotal},
    'metadata': {'used_bytes': metadataUsed, 'total_bytes': metadataTotal},
    'unallocated_bytes': unallocatedBytes,
    'errors': errors,
  };
}

/// `machine_disk` shape: a physical disk, whether anything on it is mounted
/// or not. [reasons] – alert: `dead`, `smart_failed`, `critical_warning`,
/// `spare_low`, `worn_out`, `pending_sectors`, `uncorrectable`; warn:
/// `reallocated`, `read_errors`, `wear_high`, `hot`, `unreadable`;
/// unknown: `no_smart`.
@immutable
class MachineDisk {
  const MachineDisk({
    required this.name,
    required this.state,
    this.model,
    this.transport,
    this.rotational,
    this.sizeBytes,
    this.mounted = false,
    this.tempC,
    this.reasons = const [],
    this.smart,
  });

  factory MachineDisk.fromJson(Map<String, Object?> json) => MachineDisk(
    name: json['name'] as String? ?? '',
    state: MachineState.of(json['state']),
    model: json['model'] as String?,
    transport: json['transport'] as String?,
    rotational: json['rotational'] as bool?,
    sizeBytes: _double(json['size_bytes']),
    mounted: json['mounted'] == true,
    tempC: _double(json['temp_c']),
    reasons: _strings(json['reasons']),
    smart: switch (json['smart']) {
      final Map<String, Object?> s => MachineSmart.fromJson(s),
      _ => null,
    },
  );

  final String name;
  final MachineState state;
  final String? model;

  /// `nvme`, `sata`, `usb` …
  final String? transport;
  final bool? rotational;
  final double? sizeBytes;

  /// A file system on it is mounted (only then it counts for the machine).
  final bool mounted;
  final double? tempC;
  final List<String> reasons;
  final MachineSmart? smart;

  Map<String, Object?> toJson() => {
    'name': name,
    'model': model,
    'transport': transport,
    'rotational': rotational,
    'size_bytes': sizeBytes,
    'mounted': mounted,
    'temp_c': tempC,
    'state': state.name,
    'reasons': reasons,
    'smart': smart?.toJson(),
  };
}

/// A disk's SMART summary, as `delve-smart` left it on the desktop: the
/// counters travel, the backend decides ([passed] alone says nothing). A
/// sleeping disk is not woken: [standby], with its last values.
@immutable
class MachineSmart {
  const MachineSmart({
    this.checkedAt,
    this.standby = false,
    this.passed,
    this.tempC,
    this.powerOnHours,
    this.powerCycles,
    this.percentUsed,
    this.sparePct,
    this.spareThresholdPct,
    this.criticalWarning,
    this.mediaErrors,
    this.errorLogEntries,
    this.unsafeShutdowns,
    this.reallocated,
    this.pending,
    this.offlineUncorrectable,
    this.reportedUncorrectable,
    this.crcErrors,
    this.firmware,
    this.rotationRpm,
    this.error,
  });

  factory MachineSmart.fromJson(Map<String, Object?> json) => MachineSmart(
    checkedAt: _date(json['checked_at']),
    standby: json['standby'] == true,
    passed: json['passed'] as bool?,
    tempC: _double(json['temp_c']),
    powerOnHours: _int(json['power_on_hours']),
    powerCycles: _int(json['power_cycles']),
    percentUsed: _int(json['percent_used']),
    sparePct: _int(json['spare_pct']),
    spareThresholdPct: _int(json['spare_threshold_pct']),
    criticalWarning: _int(json['critical_warning']),
    mediaErrors: _int(json['media_errors']),
    errorLogEntries: _int(json['error_log_entries']),
    unsafeShutdowns: _int(json['unsafe_shutdowns']),
    reallocated: _int(json['reallocated']),
    pending: _int(json['pending']),
    offlineUncorrectable: _int(json['offline_uncorrectable']),
    reportedUncorrectable: _int(json['reported_uncorrectable']),
    crcErrors: _int(json['crc_errors']),
    firmware: json['firmware'] as String?,
    rotationRpm: _int(json['rotation_rpm']),
    error: json['error'] as String?,
  );

  final DateTime? checkedAt;
  final bool standby;
  final bool? passed;
  final double? tempC;
  final int? powerOnHours;
  final int? powerCycles;

  /// NVMe: wear, percent of the rated life.
  final int? percentUsed;
  final int? sparePct;
  final int? spareThresholdPct;
  final int? criticalWarning;
  final int? mediaErrors;
  final int? errorLogEntries;
  final int? unsafeShutdowns;

  /// SATA attributes 5, 197, 198, 187 and 199.
  final int? reallocated;
  final int? pending;
  final int? offlineUncorrectable;
  final int? reportedUncorrectable;
  final int? crcErrors;
  final String? firmware;
  final int? rotationRpm;

  /// smartctl could not read the disk: its message.
  final String? error;

  Map<String, Object?> toJson() => {
    'checked_at': checkedAt?.toIso8601String(),
    'standby': standby,
    'passed': passed,
    'temp_c': tempC,
    'power_on_hours': powerOnHours,
    'power_cycles': powerCycles,
    'percent_used': percentUsed,
    'spare_pct': sparePct,
    'spare_threshold_pct': spareThresholdPct,
    'critical_warning': criticalWarning,
    'media_errors': mediaErrors,
    'error_log_entries': errorLogEntries,
    'unsafe_shutdowns': unsafeShutdowns,
    'reallocated': reallocated,
    'pending': pending,
    'offline_uncorrectable': offlineUncorrectable,
    'reported_uncorrectable': reportedUncorrectable,
    'crc_errors': crcErrors,
    'firmware': firmware,
    'rotation_rpm': rotationRpm,
    'error': error,
  };
}

/// The errors part of the machine view: a day of the journal at priority
/// err and worse, counted – [entries] lines from [sources] places, the
/// three busiest in [top]. [truncated]: the day had more than was read.
@immutable
class MachineErrorSummary {
  const MachineErrorSummary({
    this.checkedAt,
    this.error,
    this.hours = 24,
    this.entries,
    this.sources,
    this.truncated = false,
    this.top = const [],
  });

  factory MachineErrorSummary.fromJson(Map<String, Object?> json) =>
      MachineErrorSummary(
        checkedAt: _date(json['checked_at']),
        error: json['error'] as String?,
        hours: _int(json['hours']) ?? 24,
        entries: _int(json['entries']),
        sources: _int(json['sources']),
        truncated: json['truncated'] == true,
        top: _list(json['top'], MachineErrorTop.fromJson),
      );

  final DateTime? checkedAt;
  final String? error;
  final int hours;

  /// Null until the journal was read.
  final int? entries;
  final int? sources;
  final bool truncated;
  final List<MachineErrorTop> top;

  Map<String, Object?> toJson() => {
    'checked_at': checkedAt?.toIso8601String(),
    'error': error,
    'hours': hours,
    'entries': entries,
    'sources': sources,
    'truncated': truncated,
    'top': [for (final t in top) t.toJson()],
  };
}

/// `machine_error_top` shape: one of the busiest sources of errors.
@immutable
class MachineErrorTop {
  const MachineErrorTop({required this.source, this.scope, this.count = 0});

  factory MachineErrorTop.fromJson(Map<String, Object?> json) =>
      MachineErrorTop(
        source: json['source'] as String? ?? '',
        scope: json['scope'] as String?,
        count: _int(json['count']) ?? 0,
      );

  final String source;
  final String? scope;
  final int count;

  Map<String, Object?> toJson() => {
    'scope': scope,
    'source': source,
    'count': count,
  };
}

/// `machine_errors` shape (`GET /machine/errors`): the day's errors grouped
/// by where they came from, the latest first.
@immutable
class MachineErrors {
  const MachineErrors({
    this.checkedAt,
    this.error,
    this.hours = 24,
    this.entries,
    this.sources,
    this.truncated = false,
    this.groups = const [],
  });

  factory MachineErrors.fromJson(Map<String, Object?> json) => MachineErrors(
    checkedAt: _date(json['checked_at']),
    error: json['error'] as String?,
    hours: _int(json['hours']) ?? 24,
    entries: _int(json['entries']),
    sources: _int(json['sources']),
    truncated: json['truncated'] == true,
    groups: _list(json['data'], MachineError.fromJson),
  );

  final DateTime? checkedAt;
  final String? error;
  final int hours;
  final int? entries;
  final int? sources;
  final bool truncated;
  final List<MachineError> groups;

  Map<String, Object?> toJson() => {
    'checked_at': checkedAt?.toIso8601String(),
    'error': error,
    'hours': hours,
    'entries': entries,
    'sources': sources,
    'truncated': truncated,
    'data': [for (final g in groups) g.toJson()],
  };
}

/// `machine_error` shape: the errors of one source – a unit, or the
/// program's name for what ran outside one. [scope]: `system`, `operator`,
/// `agent`, or `uid N`. [priority]: the worst of them (syslog: 3 err,
/// 2 crit, 1 alert, 0 emerg). [lastMessage] is cut at 200 characters.
@immutable
class MachineError {
  const MachineError({
    required this.source,
    this.scope,
    this.count = 0,
    this.priority,
    this.lastAt,
    this.lastMessage,
  });

  factory MachineError.fromJson(Map<String, Object?> json) => MachineError(
    source: json['source'] as String? ?? '',
    scope: json['scope'] as String?,
    count: _int(json['count']) ?? 0,
    priority: _int(json['priority']),
    lastAt: _date(json['last_at']),
    lastMessage: json['last_message'] as String?,
  );

  final String source;
  final String? scope;
  final int count;
  final int? priority;
  final DateTime? lastAt;
  final String? lastMessage;

  Map<String, Object?> toJson() => {
    'scope': scope,
    'source': source,
    'count': count,
    'priority': priority,
    'last_at': lastAt?.toIso8601String(),
    'last_message': lastMessage,
  };
}

/// `machine_log` shape (`GET /machine/logs`): the last lines of one unit's
/// journal, the oldest first.
@immutable
class MachineLog {
  const MachineLog({this.scope, this.unit, this.lines = const []});

  factory MachineLog.fromJson(Map<String, Object?> json) => MachineLog(
    scope: json['scope'] as String?,
    unit: json['unit'] as String?,
    lines: _list(json['lines'], MachineLogLine.fromJson),
  );

  final String? scope;
  final String? unit;
  final List<MachineLogLine> lines;

  Map<String, Object?> toJson() => {
    'scope': scope,
    'unit': unit,
    'lines': [for (final l in lines) l.toJson()],
  };
}

/// `machine_log_line` shape: one journal line ([priority] as in syslog).
@immutable
class MachineLogLine {
  const MachineLogLine({required this.message, this.at, this.priority});

  factory MachineLogLine.fromJson(Map<String, Object?> json) => MachineLogLine(
    message: json['message'] as String? ?? '',
    at: _date(json['at']),
    priority: _int(json['priority']),
  );

  final String message;
  final DateTime? at;
  final int? priority;

  Map<String, Object?> toJson() => {
    'at': at?.toIso8601String(),
    'priority': priority,
    'message': message,
  };
}
