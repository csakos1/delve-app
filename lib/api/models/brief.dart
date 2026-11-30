import 'package:freezed_annotation/freezed_annotation.dart';

part 'brief.freezed.dart';
part 'brief.g.dart';

/// The `payload` of a `brief` card (B4): written by the backend each morning
/// without the model. A source it could not read is null and named in
/// [missing] (`host`, `incidents`, `updates`, `water`, `system`,
/// `machine`).
@freezed
abstract class Brief with _$Brief {
  const factory Brief({
    /// Local date, `YYYY-MM-DD`.
    required String date,
    int? uptimeS,
    DateTime? bootedAt,
    int? openIncidents,
    @Default(<BriefIncident>[]) List<BriefIncident> incidents,
    int? updatesCount,
    DateTime? updatesCheckedAt,
    BriefWater? water,
    String? llamaState,
    String? hermesState,
    @Default(<String>[]) List<String> missing,

    /// Written this long after its time: the desktop was off then (N74).
    int? lateByS,

    /// The machine's own state (C1, API 26); null from an older server and
    /// when the desktop's helper did not answer.
    BriefMachine? machine,

    /// The alerts firing when it was written (C3, API 28); null from an
    /// older server and with alerts off.
    BriefAlerts? alerts,
  }) = _Brief;

  factory Brief.fromJson(Map<String, Object?> json) => _$BriefFromJson(json);
}

/// An agent cron incident that is still open (not acknowledged).
@freezed
abstract class BriefIncident with _$BriefIncident {
  const factory BriefIncident({
    required String id,

    /// `detected` | `alerted` | `resolved`.
    required String state,
    String? job,
    String? error,
    String? lastSeen,
  }) = _BriefIncident;

  factory BriefIncident.fromJson(Map<String, Object?> json) =>
      _$BriefIncidentFromJson(json);
}

/// The latest scheduled water reading the brief was written with.
@freezed
abstract class BriefWater with _$BriefWater {
  const factory BriefWater({
    String? station,
    double? levelCm,
    double? lakeAvgCm,
    @JsonKey(name: 'trend_cm_24h') double? trendCm24h,
    @JsonKey(name: 'lake_avg_trend_cm_24h') double? lakeAvgTrendCm24h,
    String? measuredAt,
  }) = _BriefWater;

  factory BriefWater.fromJson(Map<String, Object?> json) =>
      _$BriefWaterFromJson(json);
}

/// What the brief says of the machine (C1): the verdict (`ok`, `unknown`,
/// `warn`, `alert`), names and counts – never journal text.
@freezed
abstract class BriefMachine with _$BriefMachine {
  const factory BriefMachine({
    required String state,

    /// Watched units that were not running.
    @Default(<String>[]) List<String> unitsDown,

    /// Failed units nobody watches.
    @Default(<String>[]) List<String> unitsFailed,
    double? rootUsedPct,

    /// The disks that need attention, mounted or not.
    @Default(<BriefDisk>[]) List<BriefDisk> disks,
    @JsonKey(name: 'errors_24h') int? errors24h,
    @Default(<String>[]) List<String> errorSources,
  }) = _BriefMachine;

  factory BriefMachine.fromJson(Map<String, Object?> json) =>
      _$BriefMachineFromJson(json);
}

/// `brief_disk` shape: a disk the brief names, with why (`machine_disk`'s
/// reasons).
@freezed
abstract class BriefDisk with _$BriefDisk {
  const factory BriefDisk({
    @Default('') String name,
    required String state,
    String? model,
    @Default(false) bool mounted,
    @Default(<String>[]) List<String> reasons,
  }) = _BriefDisk;

  factory BriefDisk.fromJson(Map<String, Object?> json) =>
      _$BriefDiskFromJson(json);
}

/// What the brief says of the alerts (C3): how many fire, and the first
/// few of them (alerts before warnings).
@freezed
abstract class BriefAlerts with _$BriefAlerts {
  const factory BriefAlerts({
    @Default(0) int firing,
    @Default(<BriefAlert>[]) List<BriefAlert> items,
  }) = _BriefAlerts;

  factory BriefAlerts.fromJson(Map<String, Object?> json) =>
      _$BriefAlertsFromJson(json);
}

/// `brief_alert` shape: one firing alert as the brief names it.
@freezed
abstract class BriefAlert with _$BriefAlert {
  const factory BriefAlert({
    @Default('') String rule,

    /// `warn` | `alert`.
    @Default('warn') String severity,
    @Default('') String title,
  }) = _BriefAlert;

  factory BriefAlert.fromJson(Map<String, Object?> json) =>
      _$BriefAlertFromJson(json);
}
