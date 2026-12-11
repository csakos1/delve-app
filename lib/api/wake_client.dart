import 'package:dio/dio.dart';

import 'api_error.dart';
import 'models/wake.dart';

/// Why a wake-up did not go out.
enum WakeFailure {
  /// No answer from the waking device either: the phone's network or
  /// Tailscale, or the device itself is off.
  unreachable,

  /// The device refused the key (401): it was set up again with a new one.
  refused,

  /// The device answered but could not send (502 `send_failed`), or
  /// answered something else.
  failed,
}

class WakeError implements Exception {
  const WakeError(this.failure);
  final WakeFailure failure;

  @override
  String toString() => 'WakeError(${failure.name})';
}

/// What the waking device did: [sentAt] (its clock, UTC); [repeated] – it
/// had sent one less than ten seconds before and sent nothing now.
class WakeSent {
  const WakeSent({required this.sentAt, required this.repeated});

  factory WakeSent.fromJson(Map<String, Object?> json) => WakeSent(
    sentAt: DateTime.tryParse(json['sent_at'] as String? ?? '')?.toUtc(),
    repeated: json['repeated'] == true,
  );

  final DateTime? sentAt;
  final bool repeated;
}

/// The waking device's calls: `POST /api/v1/wake` (delve-infra D-69) and,
/// since W2, `GET /api/v1/power` (D-70), with its own key – never the
/// server's token, and a 401 here is not the session's (the app stays
/// paired).
class WakeClient {
  WakeClient(
    this.target, {
    HttpClientAdapter? adapter,
    Duration connectTimeout = const Duration(seconds: 8),
    Duration receiveTimeout = const Duration(seconds: 15),
  }) : _dio = Dio(
         BaseOptions(
           baseUrl: target.url.toString(),
           connectTimeout: connectTimeout,
           receiveTimeout: receiveTimeout,
           sendTimeout: receiveTimeout,
           responseType: ResponseType.json,
           headers: {'Authorization': 'Bearer ${target.token}'},
           validateStatus: (s) => s != null && s >= 200 && s < 300,
         ),
       ) {
    if (adapter != null) _dio.httpClientAdapter = adapter;
  }

  static const String path = '/api/v1/wake';
  static const String powerPath = '/api/v1/power';

  final WakeTarget target;
  final Dio _dio;

  void close() => _dio.close(force: true);

  /// Asks the device to send the magic packets; throws [WakeError].
  Future<WakeSent> wake() async {
    try {
      final res = await _dio.post<Object?>(
        path,
        data: const <String, Object?>{},
      );
      final data = res.data;
      if (data is Map<String, Object?>) return WakeSent.fromJson(data);
      if (data is Map<Object?, Object?>) {
        return WakeSent.fromJson(Map<String, Object?>.from(data));
      }
      return const WakeSent(sentAt: null, repeated: false);
    } on DioException catch (e) {
      throw WakeError(switch (ApiError.fromDio(e)) {
        ApiUnreachable() => WakeFailure.unreachable,
        ApiUnauthorized() => WakeFailure.refused,
        _ => WakeFailure.failed,
      });
    }
  }

  /// Whether the computer answers on the home LAN – the waking device's
  /// probe (it keeps an answer 3 s). Never throws: what went wrong is the
  /// probe's [ProbeStatus]. A 404 is a device without a probe set up, or
  /// one older than W2.
  Future<PowerProbe> power() async {
    try {
      final res = await _dio.get<Object?>(powerPath);
      final data = res.data;
      if (data is Map<String, Object?>) return PowerProbe.fromJson(data);
      if (data is Map<Object?, Object?>) {
        return PowerProbe.fromJson(Map<String, Object?>.from(data));
      }
      return const PowerProbe(ProbeStatus.failed);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return const PowerProbe(ProbeStatus.notConfigured);
      }
      return PowerProbe(switch (ApiError.fromDio(e)) {
        ApiUnreachable() => ProbeStatus.unreachable,
        ApiUnauthorized() => ProbeStatus.refused,
        _ => ProbeStatus.failed,
      });
    }
  }
}
