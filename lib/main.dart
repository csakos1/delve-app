import 'dart:async';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/launch.dart';
import 'app/power.dart';
import 'app/power_widget.dart';
import 'app/providers.dart';
import 'app/router.dart';
import 'assist/assist_app.dart';
import 'data/db/database.dart';
import 'haptics/probe.dart';
import 'quick/quick_app.dart';

void main(List<String> args) {
  // H5a-1: the lab's binding times a frame's phases while it measures
  ProbeBinding.ensureInitialized();
  // Quick ask (Ú2, the Linux build's `--quick`): the small window beside the
  // app, with a database of its own in memory - the chat is on the server,
  // the app's own database is never opened twice
  if (isQuickLaunch(args)) {
    runApp(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) {
            final db = AppDatabase(DatabaseConnection(NativeDatabase.memory()));
            ref.onDispose(db.close);
            return db;
          }),
        ],
        child: QuickApp(startWithRegion: isRegionLaunch(args)),
      ),
    );
    return;
  }
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      // iOS: light status bar text on the dark app (I0)
      statusBarBrightness: Brightness.dark,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  // the assistant (V, Android's `--assist`): the surface over another app,
  // in an engine of its own, with a database of its own in memory – like
  // Quick ask, the chat is on the server
  if (isAssistLaunch(args)) {
    runApp(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) {
            final db = AppDatabase(DatabaseConnection(NativeDatabase.memory()));
            ref.onDispose(db.close);
            return db;
          }),
        ],
        child: const AssistApp(),
      ),
    );
    return;
  }
  // the home-screen widget (W2d, Android): its tap, its 15-minute check, the
  // app's own state while it is in front, and the pages its tile opens
  unawaited(setUpPowerWidget());
  final container = ProviderContainer(
    overrides: [
      powerWidgetSinkProvider.overrideWithValue(
        (view) => unawaited(syncPowerWidget(view)),
      ),
    ],
  );
  listenForWidgetLaunches(
    (place) =>
        container.read(launchPageProvider.notifier).request(switch (place) {
          PowerWidgetPlace.more => Routes.more,
          PowerWidgetPlace.connectionLog => Routes.connectionLog,
        }),
  );
  // a chat asked for from outside (Ú2): at the start, or later from the
  // Linux runner
  if (openChatArg(args) case final id?) {
    container.read(launchChatProvider.notifier).request(id);
  }
  listenForLaunches(
    (id) => container.read(launchChatProvider.notifier).request(id),
  );
  // Android: started by the assistant's Continue in Delve
  unawaited(
    takeLaunchChat().then((id) {
      if (id != null) container.read(launchChatProvider.notifier).request(id);
    }),
  );
  runApp(
    UncontrolledProviderScope(container: container, child: const DelveApp()),
  );
}
