import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// `--quick` among the program's arguments: the Linux build runs Quick ask
/// (Ú2), the small window of its own application, instead of the app.
bool isQuickLaunch(List<String> args) => args.contains('--quick');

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

/// The Linux runner's channel (`linux/runner/my_application.cc`): a running
/// app is told `openChat <id>` when a later launch asks for a chat.
const MethodChannel launchChannel = MethodChannel('delve/launch');

/// Hands what the runner says on [launchChannel] to [onChat]. Only the Linux
/// build has the channel.
void listenForLaunches(void Function(String id) onChat) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.linux) return;
  launchChannel.setMethodCallHandler((call) async {
    if (call.method == 'openChat' && call.arguments is String) {
      final id = (call.arguments as String).trim();
      if (id.isNotEmpty) onChat(id);
    }
    return null;
  });
}
