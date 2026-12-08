import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/models/wake.dart';

/// Where the phone keeps the waking device (W1): next to the credentials,
/// in secure storage – its key wakes the computer. Cleared with them when
/// the app is unpaired.
abstract interface class WakeStore {
  Future<WakeTarget?> read();
  Future<void> write(WakeTarget target);
  Future<void> clear();
}

/// Android Keystore-backed storage (flutter_secure_storage).
class SecureWakeStore implements WakeStore {
  SecureWakeStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'delve.wake.v1';
  final FlutterSecureStorage _storage;

  @override
  Future<WakeTarget?> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return null;
    try {
      return WakeTarget.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } on Object {
      await _storage.delete(key: _key); // unreadable: the server gives it again
      return null;
    }
  }

  @override
  Future<void> write(WakeTarget target) =>
      _storage.write(key: _key, value: jsonEncode(target.toJson()));

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// For tests and previews.
class MemoryWakeStore implements WakeStore {
  MemoryWakeStore([this.value]);
  WakeTarget? value;

  @override
  Future<WakeTarget?> read() async => value;

  @override
  Future<void> write(WakeTarget target) async => value = target;

  @override
  Future<void> clear() async => value = null;
}

final wakeStoreProvider = Provider<WakeStore>((ref) => SecureWakeStore());
