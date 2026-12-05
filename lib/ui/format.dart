import 'package:intl/intl.dart';

import '../api/api_error.dart';
import '../l10n/app_localizations.dart';

/// List timestamp: time today, weekday within the last six days, date
/// otherwise (with the year when it is not this year). Both in local time.
String listTime(DateTime at, DateTime now) {
  final a = at.toLocal();
  final n = now.toLocal();
  final days = DateTime.utc(
    n.year,
    n.month,
    n.day,
  ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
  if (days <= 0) return DateFormat('HH:mm').format(a);
  if (days < 7) return DateFormat('EEE').format(a);
  if (a.year == n.year) return DateFormat('d MMM').format(a);
  return DateFormat('d MMM y').format(a);
}

/// A time of day near [now]: `HH:mm` today, `EEE HH:mm` on another day
/// (approval deadlines, answers). Local time.
String clockTime(DateTime at, DateTime now) {
  final a = at.toLocal();
  final n = now.toLocal();
  final sameDay = a.year == n.year && a.month == n.month && a.day == n.day;
  return DateFormat(sameDay ? 'HH:mm' : 'EEE HH:mm').format(a);
}

/// A countdown as `m:ss` (`4:07`, `0:45`); negative counts as zero.
String countdownText(Duration left) {
  final s = left.isNegative ? 0 : left.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// How long a run has gone, as its clocks write it: `0s` … `59s`, then
/// `1m 00s`, `1m 05s`, from an hour on `1h 02m`; negative counts as zero.
String elapsedText(Duration elapsed) {
  final s = elapsed.isNegative ? 0 : elapsed.inSeconds;
  String two(int n) => n.toString().padLeft(2, '0');
  if (s < 60) return '${s}s';
  if (s < 3600) return '${s ~/ 60}m ${two(s % 60)}s';
  return '${s ~/ 3600}h ${two(s % 3600 ~/ 60)}m';
}

/// A token count with thousands separators: `48,210`.
String tokenCount(num n) => NumberFormat('#,##0', 'en_US').format(n);

/// A count in a few characters, for a tile's line: `842`, `4.2k`, `312k`,
/// `1.3M` (one decimal below ten, none above; a trailing `.0` dropped).
String compactCount(num n) {
  String short(double v, String unit) {
    final t = v < 10 ? v.toStringAsFixed(1) : v.round().toString();
    return '${t.endsWith('.0') ? t.substring(0, t.length - 2) : t}$unit';
  }

  if (n.abs() < 1000) return n.round().toString();
  if (n.abs() < 999500) return short(n / 1000, 'k');
  return short(n / 1000000, 'M');
}

/// The context fill as the usage line writes it: `41,980 / 65,536 · 64%`,
/// or null when nothing was measured yet.
String? contextText(int? tokens, int? max, double? pct) {
  if (tokens == null) return null;
  final of = max == null ? '' : ' / ${tokenCount(max)}';
  final percent = pct == null ? '' : ' · ${pct.round()}%';
  return '${tokenCount(tokens)}$of$percent';
}

/// One line of message text for a list preview: no code fences or bold
/// markers, whitespace collapsed.
String previewText(String text) => text
    .replaceAll(RegExp(r'```[\w-]*'), ' ')
    .replaceAll('**', '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// A REST failure as a short reason for a snackbar.
String apiErrorText(AppLocalizations l, Object error) => switch (error) {
  ApiUnreachable() => l.pairUnreachable,
  ApiRateLimited(:final retryAfter) => l.errorRateLimited(retryAfter.inSeconds),
  ApiRequestError(:final status, :final message?) when message.isNotEmpty =>
    '$message (HTTP $status)',
  ApiRequestError(:final status, :final code) => l.errorHttp(
    code == null ? '$status' : '$status $code',
  ),
  ApiUnauthorized() => l.connAuthFailed,
  ApiBadResponse(:final detail) => detail,
  ApiCancelled() => l.errorCancelled,
  _ => '$error',
};

/// A change in whole centimetres: `−2`, `+1`, `0` (a real minus sign).
String signedCm(double v) {
  final r = v.round();
  if (r < 0) return '\u2212${-r}';
  if (r > 0) return '+$r';
  return '0';
}

/// A threshold of the running commands: `20 s`, `2 min`.
String jobsAfterText(int seconds) =>
    seconds < 60 || seconds % 60 != 0 ? '$seconds s' : '${seconds ~/ 60} min';

/// A run time as a clock: `0:07`, `2:14`, `1:02:05`.
String runClock(Duration d) {
  final s = d.isNegative ? 0 : d.inSeconds;
  String two(int n) => n.toString().padLeft(2, '0');
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  return h > 0 ? '$h:${two(m)}:${two(s % 60)}' : '$m:${two(s % 60)}';
}

/// An uptime: `3 d 20 h`, `5 h 12 min`, `12 min`, `< 1 min`.
String uptimeText(Duration d) {
  if (d.inMinutes < 1) return '< 1 min';
  if (d.inHours < 1) return '${d.inMinutes} min';
  if (d.inDays < 1) {
    final m = d.inMinutes % 60;
    return m == 0 ? '${d.inHours} h' : '${d.inHours} h $m min';
  }
  final h = d.inHours % 24;
  return h == 0 ? '${d.inDays} d' : '${d.inDays} d $h h';
}

/// How old a reading is: `5 s`, `3 min`, `2 h`.
String ageText(Duration d) {
  final s = d.isNegative ? 0 : d.inSeconds;
  if (s < 60) return '$s s';
  if (s < 3600) return '${s ~/ 60} min';
  return '${s ~/ 3600} h';
}

/// How long ago, coarse (a tmux session's age): `< 1 min`, `12 min`,
/// `3 h`, `5 d`.
String agoText(Duration d) {
  final m = d.isNegative ? 0 : d.inMinutes;
  if (m < 1) return '< 1 min';
  if (m < 60) return '$m min';
  if (d.inHours < 24) return '${d.inHours} h';
  return '${d.inDays} d';
}

/// MiB as GB: one decimal (`11.1`), or whole for a [total] that is one (`12`).
String gbText(int mib, {bool total = false}) {
  final gb = mib / 1024;
  if (total && (gb - gb.round()).abs() < 0.05) return '${gb.round()}';
  return gb.toStringAsFixed(1);
}

/// `NVIDIA GeForce RTX 4070 SUPER` -> `RTX 4070 SUPER`.
String gpuName(String name) => name
    .replaceFirst(RegExp(r'^NVIDIA\s+'), '')
    .replaceFirst(RegExp(r'^GeForce\s+'), '');

/// A wait in seconds, as the Observability header shows it: `42 s`,
/// `4 min`, `1.5 h`.
String secondsText(double s) {
  if (s < 90) return '${s.round()} s';
  if (s < 5400) return '${(s / 60).round()} min';
  return '${(s / 3600).toStringAsFixed(1)} h';
}

/// A file size: `812 B`, `64 KB`, `1.4 MB` (1024-based, like the phone's
/// file manager).
String byteSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb < 10 ? kb.toStringAsFixed(1) : kb.round()} KB';
  final mb = kb / 1024;
  return '${mb < 10 ? mb.toStringAsFixed(1) : mb.round()} MB';
}

/// A disk's or file system's size, decimal like the label on the drive:
/// `512 MB`, `63 GB`, `2.1 GB`, `4.0 TB`.
String diskSize(num bytes) {
  String short(double v) => v < 10 ? v.toStringAsFixed(1) : '${v.round()}';
  final gb = bytes / 1e9;
  if (gb < 1) return '${(bytes / 1e6).round()} MB';
  if (gb < 1000) return '${short(gb)} GB';
  return '${(gb / 1000).toStringAsFixed(gb < 10000 ? 2 : 1)} TB';
}

/// A fill in percent with one decimal, without a trailing `.0`: `93.7`,
/// `24`.
String pctText(double pct) {
  final t = pct.toStringAsFixed(1);
  return t.endsWith('.0') ? t.substring(0, t.length - 2) : t;
}
