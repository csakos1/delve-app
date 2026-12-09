import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'device_files.dart';
import 'linux_device_files.dart' show numberedName;

/// The iPhone's and the iPad's side of downloads (I0, I2): the app's own
/// folders. The scratch folder is in the app's temporary directory, the
/// downloads go straight into its Documents – which the Files app shows as
/// On My iPhone › Delve (`UIFileSharingEnabled`, I2; the databases live in
/// Application Support, `db_location.dart`). Open is Quick Look (else the
/// Open in… menu) and Share the share sheet, both on the native side of the
/// `hu.csakos.delve/files` channel (`DelveFiles.swift`).
class IosDeviceFiles implements DeviceFiles {
  IosDeviceFiles({
    Future<Directory> Function()? documents,
    Future<Directory> Function()? temporary,
    MethodChannel? channel,
  }) : _documents = documents ?? getApplicationDocumentsDirectory,
       _temporary = temporary ?? getTemporaryDirectory,
       _channel = channel ?? const MethodChannel('hu.csakos.delve/files');

  final Future<Directory> Function() _documents;
  final Future<Directory> Function() _temporary;
  final MethodChannel _channel;

  /// `<tmp>/delve/scratch`.
  @override
  Future<String> scratchDir() async {
    final dir = Directory('${(await _temporary()).path}/delve/scratch');
    await dir.create(recursive: true);
    return dir.path;
  }

  /// `<Documents>`: the app's folder in the Files app. (The I0 and I1 builds
  /// put the downloads in `<Documents>/Delve`; that folder stays where it
  /// is, as a folder of the app's.)
  Future<Directory> _root() => _documents();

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

  /// Quick Look, or the Open in… menu for what it cannot show; false when
  /// neither can (or the file is gone).
  @override
  Future<bool> open(String uri, String mime) async {
    try {
      return await _channel.invokeMethod<bool>('open', {
            'uri': uri,
            'mime': mime,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false; // an engine without the channel
    }
  }

  /// The share sheet (on the iPad a popover in the middle of the screen).
  @override
  Future<void> share(String uri, String mime) async {
    try {
      await _channel.invokeMethod<void>('share', {'uri': uri, 'mime': mime});
    } on PlatformException {
      // nothing to share
    } on MissingPluginException {
      // an engine without the channel
    }
  }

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
