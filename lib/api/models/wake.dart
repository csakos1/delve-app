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
