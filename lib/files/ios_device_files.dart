import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'device_files.dart';
import 'linux_device_files.dart' show numberedName;

/// The iPhone's and the iPad's side of downloads (I0): the app's own
/// folders. The scratch folder is in the app's temporary directory, the
/// downloads go to `Delve` in its Documents. Opening a file in another app
/// and the share sheet come with I2 (Quick Look, `UIActivityViewController`),
/// as does showing the folder in the Files app; until then [open] says no
/// app can and [share] does nothing (`PlatformCaps.shareSheet` is off, so
/// nothing offers it).
class IosDeviceFiles implements DeviceFiles {
  IosDeviceFiles({
    Future<Directory> Function()? documents,
    Future<Directory> Function()? temporary,
  }) : _documents = documents ?? getApplicationDocumentsDirectory,
       _temporary = temporary ?? getTemporaryDirectory;

  final Future<Directory> Function() _documents;
  final Future<Directory> Function() _temporary;

  /// `<tmp>/delve/scratch`.
  @override
  Future<String> scratchDir() async {
    final dir = Directory('${(await _temporary()).path}/delve/scratch');
    await dir.create(recursive: true);
    return dir.path;
  }

  /// `<Documents>/Delve`.
  Future<Directory> _root() async =>
      Directory('${(await _documents()).path}/Delve');

  @override
  Future<String> publish(
    String path,
    String name,
    String mime, {
    String? folder,
  }) async {
    var dir = await _root();
    if (folder != null && folder.isNotEmpty) {
      dir = Directory('${dir.path}/$folder');
    }
    await dir.create(recursive: true);
    final target = await _freeFile(dir, name);
    try {
      await File(path).rename(target);
    } on FileSystemException {
      await File(path).copy(target);
      await File(path).delete();
    }
    return Uri.file(target).toString();
  }

  @override
  Future<String> freeFolder(String name) async {
    final root = await _root();
    for (var i = 1; ; i++) {
      final candidate = i == 1 ? name : '$name ($i)';
      if (!await Directory('${root.path}/$candidate').exists() &&
          !await File('${root.path}/$candidate').exists()) {
        return candidate;
      }
    }
  }

  /// No other app yet (I2).
  @override
  Future<bool> open(String uri, String mime) async => false;

  /// No share sheet yet (I2).
  @override
  Future<void> share(String uri, String mime) async {}

  static Future<String> _freeFile(Directory dir, String name) async {
    for (var i = 1; ; i++) {
      final candidate = '${dir.path}/${numberedName(name, i)}';
      if (!await File(candidate).exists() &&
          !await Directory(candidate).exists()) {
        return candidate;
      }
    }
  }
}
