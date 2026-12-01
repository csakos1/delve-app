import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Cutting out a region of the screen failed (`slurp` or `grim` is missing
/// or ended with an error); [message] is what it said.
class RegionFailed implements Exception {
  const RegionFailed(this.message);
  final String message;

  @override
  String toString() => 'RegionFailed: $message';
}

/// A region of the screen as an image (Ú2b, Quick ask's Region). Tests
/// replace it.
abstract class RegionCapture {
  /// The PNG of the region the user chose; null when the choice was
  /// cancelled (Esc). Throws [RegionFailed].
  Future<Uint8List?> capture();
}

/// Wayland: `slurp` chooses the region, `grim -g` takes it (both are on the
/// desktop; Quick ask's window is hidden meanwhile).
class SlurpGrimCapture implements RegionCapture {
  const SlurpGrimCapture();

  @override
  Future<Uint8List?> capture() async {
    // the window's closing animation and the dimming are gone first
    await Future<void>.delayed(const Duration(milliseconds: 150));
    try {
      final chosen = await Process.run('slurp', const []);
      // slurp ends with an error when the choice is cancelled
      if (chosen.exitCode != 0) return null;
      final geometry = '${chosen.stdout}'.trim();
      if (geometry.isEmpty) return null;
      final shot = await Process.run('grim', [
        '-g',
        geometry,
        '-',
      ], stdoutEncoding: null).timeout(const Duration(seconds: 10));
      if (shot.exitCode != 0) throw RegionFailed('${shot.stderr}'.trim());
      final out = shot.stdout;
      if (out is! List<int> || out.isEmpty) {
        throw const RegionFailed('grim gave no image');
      }
      return Uint8List.fromList(out);
    } on ProcessException catch (e) {
      throw RegionFailed(e.message);
    } on TimeoutException {
      throw const RegionFailed('grim did not answer');
    }
  }
}

final regionCaptureProvider = Provider<RegionCapture>(
  (ref) => const SlurpGrimCapture(),
);
