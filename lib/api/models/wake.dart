import 'package:flutter/foundation.dart';

/// `wake` shape (W1, API 33): the device that wakes the computer – its
/// tailnet address ([url], `https://<name>`) and its bearer key ([token]).
/// The server hands it over while the computer is up; the app keeps it in
/// secure storage for when the computer, and the server with it, is off.
@immutable
class WakeTarget {
  const WakeTarget({required this.url, required this.token});

  /// Throws on anything but an https address with a host and a key.
  factory WakeTarget.fromJson(Map<String, Object?> json) {
    final url = Uri.parse(json['url']! as String);
    final token = json['token']! as String;
    if (url.scheme != 'https' || url.host.isEmpty || token.isEmpty) {
      throw const FormatException('not a waking device');
    }
    return WakeTarget(url: url, token: token);
  }

  final Uri url;
  final String token;

  Map<String, Object?> toJson() => {'url': url.toString(), 'token': token};

  @override
  bool operator ==(Object other) =>
      other is WakeTarget && other.url == url && other.token == token;

  @override
  int get hashCode => Object.hash(url, token);

  @override
  String toString() => 'WakeTarget(${url.host})'; // no token
}

/// What the waking device's probe said (W2, delve-infra D-70) – or why
/// there is no answer.
enum ProbeStatus {
  /// The computer answers on the LAN (its sshd connected or refused).
  up,

  /// It does not (the connection timed out or the host is unreachable).
  down,

  /// The waking device has no probe set up (404): only W1's Wake.
  notConfigured,

  /// No answer from the waking device: the phone's network or Tailscale,
  /// or the device itself is off.
  unreachable,

  /// The device refused the key (401): it was set up again with a new one.
  refused,

  /// Anything else (a 5xx, an answer that is not one).
  failed;

  /// The waking device answered with the computer's state.
  bool get reached => this == up || this == down;
}

/// `GET <waker>/api/v1/power`: whether the computer answers on the home LAN
/// ([status]), when the device looked ([checkedAt], its clock, UTC) and when
/// it last sent a wake ([lastWakeAt], from any phone or widget; UTC).
@immutable
class PowerProbe {
  const PowerProbe(this.status, {this.how, this.checkedAt, this.lastWakeAt});

  factory PowerProbe.fromJson(Map<String, Object?> json) => PowerProbe(
    switch (json['machine']) {
      'up' => ProbeStatus.up,
      'down' => ProbeStatus.down,
      _ => ProbeStatus.failed,
    },
    how: switch (json['how']) {
      final String how => how,
      _ => null,
    },
    checkedAt: _utc(json['checked_at']),
    lastWakeAt: _utc(json['last_wake_at']),
  );

  final ProbeStatus status;

  /// `connected` | `refused` | `timeout` | `unreachable` (the probe's own
  /// word).
  final String? how;
  final DateTime? checkedAt;
  final DateTime? lastWakeAt;

  static DateTime? _utc(Object? v) =>
      v is String ? DateTime.tryParse(v)?.toUtc() : null;

  @override
  bool operator ==(Object other) =>
      other is PowerProbe &&
      other.status == status &&
      other.how == how &&
      other.checkedAt == checkedAt &&
      other.lastWakeAt == lastWakeAt;

  @override
  int get hashCode => Object.hash(status, how, checkedAt, lastWakeAt);

  @override
  String toString() => 'PowerProbe(${status.name}, $how)';
}
