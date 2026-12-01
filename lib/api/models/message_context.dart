import 'package:flutter/foundation.dart';

/// `message_context` (API 29, V2b): what went with a user message besides
/// its text – the phone screen the assistant saw when it was called over
/// another app: the app, the page when the phone was sure it was the one
/// shown, the text on the screen (only what was inside the window, no
/// passwords), the time of the call. The run got it before the question; the
/// chat shows it as a tag, the text one tap away.
@immutable
class MessageContext {
  const MessageContext({
    this.kind = screen,
    this.text = '',
    this.truncated = false,
    this.app,
    this.package,
    this.url,
    this.at,
  });

  factory MessageContext.fromJson(Map<String, Object?> json) => MessageContext(
    kind: json['kind'] as String? ?? screen,
    text: json['text'] as String? ?? '',
    truncated: json['truncated'] as bool? ?? false,
    app: json['app'] as String?,
    package: json['package'] as String?,
    url: json['url'] as String?,
    at: json['at'] as String?,
  );

  /// The only kind so far.
  static const String screen = 'screen';

  final String kind;
  final String text;

  /// The screen had more text than what was sent.
  final bool truncated;
  final String? app;
  final String? package;
  final String? url;

  /// ISO 8601, as the phone sent it (with its offset).
  final String? at;

  /// The page's site, without `www.` (null: no address).
  String? get site {
    final host = url == null ? null : Uri.tryParse(url!)?.host;
    if (host == null || host.isEmpty) return null;
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  /// When the screen was seen, in local time (null: not sent or unreadable).
  DateTime? get seenAt => at == null ? null : DateTime.tryParse(at!)?.toLocal();

  Map<String, Object?> toJson() => {
    'kind': kind,
    'text': text,
    'truncated': truncated,
    'app': app,
    'package': package,
    'url': url,
    'at': at,
  };

  @override
  bool operator ==(Object other) =>
      other is MessageContext &&
      other.kind == kind &&
      other.text == text &&
      other.truncated == truncated &&
      other.app == app &&
      other.package == package &&
      other.url == url &&
      other.at == at;

  @override
  int get hashCode => Object.hash(kind, text, truncated, app, package, url, at);
}
