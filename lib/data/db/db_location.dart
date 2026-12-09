import 'dart:io';

import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Where drift keeps the database [name] (I2). Android and Linux: drift's
/// own default, unchanged (null). iOS: Application Support – the app's
/// Documents folder shows in the Files app (where the downloads are), and
/// the databases have no business there.
DriftNativeOptions? databaseOptions(String name) =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
    ? DriftNativeOptions(databaseDirectory: () => iosDatabaseFolder(name))
    : null;

/// The files of one SQLite database: the database and its journals.
const _sqliteSuffixes = ['', '-wal', '-shm', '-journal'];

/// iOS: Application Support. A database the I0 / I1 builds left in
/// Documents (drift's default) moves there first, with its journals – only
/// while Application Support has none of that name yet.
@visibleForTesting
Future<Directory> iosDatabaseFolder(
  String name, {
  Future<Directory> Function()? documents,
  Future<Directory> Function()? support,
}) async {
  final dir = await (support ?? getApplicationSupportDirectory)();
  await dir.create(recursive: true);
  final from =
      '${(await (documents ?? getApplicationDocumentsDirectory)()).path}/$name.sqlite';
  final to = '${dir.path}/$name.sqlite';
  if (!await File(to).exists() && await File(from).exists()) {
    for (final suffix in _sqliteSuffixes) {
      final file = File('$from$suffix');
      if (await file.exists()) await file.rename('$to$suffix');
    }
  }
  return dir;
}
