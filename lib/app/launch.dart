import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// `--quick` among the program's arguments: the Linux build runs Quick ask
/// (Ú2), the small window of its own application, instead of the app.
bool isQuickLaunch(List<String> args) => args.contains('--quick');

/// `--assist`: the Android build's assistant (V) – the surface over another
/// app, started by `AssistActivity` with its own engine, instead of the app.
bool isAssistLaunch(List<String> args) => args.contains('--assist');

/// `--quick --region`: Quick ask starts by cutting out a region of the
/// screen (Ú2b); its window shows once the region is attached.
bool isRegionLaunch(List<String> args) =>
    isQuickLaunch(args) && args.contains('--region');

/// The chat of `--open-chat <id>` among the program's arguments (Ú2: Quick
/// ask's Continue in Delve started the app); null without one.
String? openChatArg(List<String> args) {
  final i = args.indexOf('--open-chat');
  if (i < 0 || i + 1 >= args.length) return null;
  final id = args[i + 1].trim();
  return id.isEmpty || id.startsWith('--') ? null : id;
}

/// A chat the app was asked from outside to open (Ú2): the start argument,
/// or a later `delve --open-chat <id>` that the Linux runner passed on over
/// [launchChannel]. [DelveApp] opens it once paired and clears it.
class LaunchChat extends Notifier<String?> {
  @override
  String? build() => null;

  void request(String id) => state = id;

  void done() => state = null;
}

final launchChatProvider = NotifierProvider<LaunchChat, String?>(
  LaunchChat.new,
);

/// A page the home-screen widget's tile asked for (W2d: More, the Connection
/// log) – a route. [DelveApp] opens it once paired and clears it.
class LaunchPage extends Notifier<String?> {
  @override
  String? build() => null;

  void request(String route) => state = route;

  void done() => state = null;
}

final launchPageProvider = NotifierProvider<LaunchPage, String?>(
  LaunchPage.new,
);

/// J6: the assistant's saved card asks for a note's page ([notes] is
/// `Routes.notes`; the page is `$notes/<id>`): the note's id when [target]
/// is one, else null (a chat's id, as before).
String? launchedNote(String target, {required String notes}) {
  final prefix = '$notes/';
  if (!target.startsWith(prefix)) return null;
  final id = target.substring(prefix.length);
  return RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id) ? id : null;
}

/// The Linux runner's channel (`linux/runner/my_application.cc`) and the
/// Android `MainActivity`'s: a running app is told `openChat <id>` when a
/// later launch asks for a chat (Quick ask's or the assistant's Continue in
/// Delve).
const MethodChannel launchChannel = MethodChannel('delve/launch');

bool get _launchesHere =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.android);

/// Hands what the runner (Linux) or the activity (Android) says on
/// [launchChannel] to [onChat].
void listenForLaunches(void Function(String id) onChat) {
  if (!_launchesHere) return;
  launchChannel.setMethodCallHandler((call) async {
    if (call.method == 'openChat' && call.arguments is String) {
      final id = (call.arguments as String).trim();
      if (id.isNotEmpty) onChat(id);
    }
    return null;
  });
}

/// Android: the chat the app was started with from outside (the assistant's
/// Continue in Delve started it); null: none. The activity keeps it until
/// asked once.
Future<String?> takeLaunchChat() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  try {
    final id = (await launchChannel.invokeMethod<String>('take'))?.trim();
    return id == null || id.isEmpty ? null : id;
  } on Object {
    return null;
  }
}
