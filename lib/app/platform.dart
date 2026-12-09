import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher, Size;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../terminal/terminal_providers.dart';
import 'session.dart';

/// What kind of device the app runs on: a phone (the phone layout, texts
/// say "this phone"), a tablet (the iPad, I0: the desktop layout from
/// 720 dp, as the computer) or a computer.
enum DeviceKind { phone, tablet, computer }

/// Where the Files tab's downloads and its scratch folder are: Android's
/// MediaStore (`Downloads/Delve`, the activity's channel), a plain folder
/// (the Linux app) or the iOS app's own folders (I0; its Documents show in
/// the Files app as On My iPhone › Delve since I2).
enum DeviceFilesKind { mediaStore, folder, appDocuments }

/// What this build of Delve can do where it runs (L1). The Android phone has
/// everything; the Linux desktop app has no push (yet – L3), no Android
/// services and no phone-only pages, and shows the SSH tools (Terminal,
/// Files, the desktop's clipboard) only when they are switched on: on the
/// desktop itself they would only reach the same machine. The iPhone and
/// the iPad (I0) have the phone's pages without its Android services:
/// no push yet (I3), no share target (I4), no assistant, mirroring or
/// keep-alive (iOS has none of them); since I2 the PDF pages, the share
/// sheet and, on the iPhone, the haptics (Core Haptics).
@immutable
class PlatformCaps {
  const PlatformCaps({
    required this.kind,
    required this.push,
    required this.desktopNotifications,
    required this.notificationMirror,
    required this.shareTarget,
    required this.shareSheet,
    required this.backgroundService,
    required this.terminalLock,
    required this.desktopToolsByDefault,
    required this.nativeImages,
    required this.pdfPreview,
    required this.camera,
    required this.assistant,
    required this.haptics,
    required this.wake,
    required this.deviceFiles,
    required this.deviceName,
    this.hideKeyboardKey = false,
    this.keyboardTapAway = false,
    this.homeIndicator = false,
  });

  /// The Android phone.
  static const android = PlatformCaps(
    kind: DeviceKind.phone,
    push: true,
    desktopNotifications: false,
    notificationMirror: true,
    shareTarget: true,
    shareSheet: true,
    backgroundService: true,
    terminalLock: true,
    desktopToolsByDefault: true,
    nativeImages: true,
    pdfPreview: true,
    camera: true,
    assistant: true,
    haptics: true,
    wake: true,
    deviceFiles: DeviceFilesKind.mediaStore,
    deviceName: kDeviceName,
  );

  /// The Linux desktop app.
  static PlatformCaps linux({String? host}) => PlatformCaps(
    kind: DeviceKind.computer,
    push: false,
    desktopNotifications: true,
    notificationMirror: false,
    shareTarget: false,
    shareSheet: false,
    backgroundService: false,
    terminalLock: false,
    desktopToolsByDefault: false,
    nativeImages: false,
    pdfPreview: false,
    camera: false,
    assistant: false,
    haptics: false,
    wake: false,
    deviceFiles: DeviceFilesKind.folder,
    deviceName: linuxDeviceName(host ?? _hostname()),
  );

  /// The iPhone, or with [tablet] the iPad (I0). Terminal, Files and the
  /// clipboard show as on the phone; the terminal's lock is Face ID. The
  /// iPad has no Taptic Engine: no haptics there (I2).
  static PlatformCaps ios({required bool tablet}) => PlatformCaps(
    kind: tablet ? DeviceKind.tablet : DeviceKind.phone,
    push: false,
    desktopNotifications: false,
    notificationMirror: false,
    shareTarget: false,
    shareSheet: true,
    backgroundService: false,
    terminalLock: true,
    desktopToolsByDefault: true,
    nativeImages: true,
    pdfPreview: true,
    camera: true,
    assistant: false,
    haptics: !tablet,
    wake: true,
    deviceFiles: DeviceFilesKind.appDocuments,
    deviceName: tablet ? 'ipad' : 'iphone',
    hideKeyboardKey: true,
    keyboardTapAway: true,
    homeIndicator: true,
  );

  /// The platform this runs on. Widget tests see Android (the framework's
  /// default target platform there) unless they say otherwise.
  static PlatformCaps current() => switch (defaultTargetPlatform) {
    TargetPlatform.linux when !kIsWeb => linux(),
    TargetPlatform.iOS when !kIsWeb => ios(tablet: _tablet()),
    _ => android,
  };

  /// The iPad: the screen's shorter side is 600 dp or more (the largest
  /// iPhone has 440, the smallest iPad 744). Measured once, at the start.
  @visibleForTesting
  static bool tabletScreen(Size logical) => logical.shortestSide >= 600;

  static bool _tablet() {
    try {
      final dispatcher = PlatformDispatcher.instance;
      final view =
          dispatcher.implicitView ??
          (dispatcher.views.isEmpty ? null : dispatcher.views.first);
      final screen = view?.display;
      if (screen == null || screen.devicePixelRatio == 0) return false;
      return tabletScreen(screen.size / screen.devicePixelRatio);
    } on Object {
      return false; // no screen to measure (a test): the phone
    }
  }

  /// What kind of device this is.
  final DeviceKind kind;

  /// A phone (texts say "this phone", the phone layout); false: a tablet or
  /// a computer.
  bool get phone => kind == DeviceKind.phone;

  /// Firebase push (the background handler, the FCM token).
  final bool push;

  /// The same pushes on the WebSocket while the app runs, shown as desktop
  /// notifications when the window is not focused (L3, API 21).
  final bool desktopNotifications;

  /// Any notifications: Settings → Notifications shows.
  bool get notifications => push || desktopNotifications;

  /// This phone's notifications to the desktop (DA2b, More → Mirroring).
  final bool notificationMirror;

  /// Share to Delve from other apps.
  final bool shareTarget;

  /// The system share sheet (General export's Share; elsewhere the folder).
  final bool shareSheet;

  /// Android foreground services: the terminal's "Keep connected in
  /// background", the transfers' notification.
  final bool backgroundService;

  /// The terminal's fingerprint lock (design 22f).
  final bool terminalLock;

  /// Terminal, Files and the desktop's clipboard show without a switch.
  final bool desktopToolsByDefault;

  /// flutter_image_compress (else the pure Dart encoder).
  final bool nativeImages;

  /// The Files preview's PDF pages (Android's PdfRenderer; iOS: Core
  /// Graphics, I2).
  final bool pdfPreview;

  /// "+" → Camera.
  final bool camera;

  /// Settings → Assistant (the Android assistant role, V1b).
  final bool assistant;

  /// The haptic recipes and Settings → Haptics (Android's composition
  /// primitives, H0; the iPhone plays them with Core Haptics, I2).
  final bool haptics;

  /// Wake the computer (W1): every device that is not the computer itself.
  final bool wake;

  /// Where the Files tab's downloads and scratch folder are.
  final DeviceFilesKind deviceFiles;

  /// Sent once, when pairing.
  final String deviceName;

  /// The terminal's extra keys end with a key that puts the on-screen
  /// keyboard away (I1, iOS): Android's back gesture does it there, iOS has
  /// none, and the keyboard covers the nav bar.
  final bool hideKeyboardKey;

  /// A touch outside a text field puts the keyboard away, and so does a drag
  /// on the chat (I1c, iOS: the native way; Android keeps its back gesture
  /// and the field's focus).
  final bool keyboardTapAway;

  /// The bottom inset is iOS's: the home indicator, 5 high and 8 above the
  /// screen's edge, in a 34-dp area – the nav bar floats over the indicator,
  /// not over the whole area (I1c).
  final bool homeIndicator;

  static String _hostname() {
    try {
      return Platform.localHostname;
    } on Object {
      return '';
    }
  }
}

/// `linux-archlinux`: the host name, cut to what the server takes.
@visibleForTesting
String linuxDeviceName(String host) {
  final h = host.trim().replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '');
  final name = h.isEmpty ? 'linux' : 'linux-$h';
  return name.length <= 64 ? name : name.substring(0, 64);
}

final platformCapsProvider = Provider<PlatformCaps>(
  (ref) => PlatformCaps.current(),
);

/// Settings → Desktop tools (Linux): the switch's key in the terminal's
/// store (the keyring on Linux).
const kDesktopToolsKey = 'delve.desktopTools.v1';

/// Whether Terminal, Files and the desktop's clipboard show. Always on the
/// phone; on Linux a switch, off until it is turned on (read once from the
/// store – until then off).
class DesktopTools extends Notifier<bool> {
  bool _set = false;

  @override
  bool build() {
    if (ref.watch(platformCapsProvider).desktopToolsByDefault) return true;
    unawaited(_load());
    return false;
  }

  Future<void> _load() async {
    String? stored;
    try {
      stored = await ref.read(terminalStoreProvider).read(kDesktopToolsKey);
    } on Object {
      stored = null; // the store failed: the tools stay hidden
    }
    if (ref.mounted && !_set) state = stored == '1';
  }

  /// Settings → Desktop tools; no-op where the tools always show.
  Future<void> set({required bool on}) async {
    if (ref.read(platformCapsProvider).desktopToolsByDefault) return;
    _set = true;
    state = on;
    await ref
        .read(terminalStoreProvider)
        .write(kDesktopToolsKey, on ? '1' : '0');
  }
}

final desktopToolsProvider = NotifierProvider<DesktopTools, bool>(
  DesktopTools.new,
);
