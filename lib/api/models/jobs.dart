import 'package:flutter/foundation.dart';

/// `job` shape (`GET /jobs`, T6, API 25): a command running in one of the
/// desktop's terminals for a while. [command] is null when it was typed
/// with a leading space (its text stayed on the desktop); [session] and
/// [window] are tmux's and null outside it, where [terminal] names the
/// emulator (`kitty`, `ssh`). [done] … [etaAt] are null until the command
/// says how far it is (`delve-progress`); [etaAt] also without a [total].
@immutable
class Job {
  const Job({
    required this.id,
    required this.startedAt,
    this.command,
    this.session,
    this.window,
    this.terminal,
    this.tty,
    this.cwd,
    this.done,
    this.total,
    this.note,
    this.progressAt,
    this.etaAt,
  });

  factory Job.fromJson(Map<String, Object?> json) {
    DateTime? date(String key) => switch (json[key]) {
      final String s => DateTime.parse(s),
      _ => null,
    };

    return Job(
      id: json['id']! as String,
      startedAt: DateTime.parse(json['started_at']! as String),
      command: json['command'] as String?,
      session: json['session'] as String?,
      window: json['window'] as String?,
      terminal: json['terminal'] as String?,
      tty: json['tty'] as String?,
      cwd: json['cwd'] as String?,
      done: (json['done'] as num?)?.toDouble(),
      total: (json['total'] as num?)?.toDouble(),
      note: json['note'] as String?,
      progressAt: date('progress_at'),
      etaAt: date('eta_at'),
    );
  }

  /// The hook's name for this run of the command.
  final String id;
  final DateTime startedAt;
  final String? command;
  final String? session;
  final String? window;
  final String? terminal;
  final String? tty;
  final String? cwd;
  final double? done;
  final double? total;
  final String? note;
  final DateTime? progressAt;

  /// When it would end at the pace so far.
  final DateTime? etaAt;

  /// How far it is, 0 – 1; null without a count and a total.
  double? get fraction {
    final d = done;
    final t = total;
    if (d == null || t == null || t <= 0) return null;
    return (d / t).clamp(0.0, 1.0);
  }

  /// Where it runs, as shown: the tmux session (`delve-1`), else the
  /// terminal and its tty (`kitty · pts/8`).
  String get place {
    final s = session;
    if (s != null && s.isNotEmpty) return s;
    return [terminal, tty].whereType<String>().join(' · ');
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'command': command,
    'session': session,
    'window': window,
    'terminal': terminal,
    'tty': tty,
    'cwd': cwd,
    'started_at': startedAt.toIso8601String(),
    'done': done,
    'total': total,
    'note': note,
    'progress_at': progressAt?.toIso8601String(),
    'eta_at': etaAt?.toIso8601String(),
  };
}

/// The answer of `GET /jobs`: the running commands, the oldest first.
@immutable
class JobsView {
  const JobsView({required this.jobs, this.updatedAt});

  factory JobsView.fromJson(Map<String, Object?> json) => JobsView(
    jobs: [
      for (final j in json['data']! as List<Object?>)
        Job.fromJson(j! as Map<String, Object?>),
    ],
    updatedAt: switch (json['updated_at']) {
      final String s => DateTime.parse(s),
      _ => null,
    },
  );

  final List<Job> jobs;
  final DateTime? updatedAt;
}

/// `jobs_settings` shape (`GET` / `PATCH /jobs/settings`): a running command
/// shows in the apps after [showAfterS] seconds, the end of one that ran
/// [notifyAfterS] or more is pushed to the phones – with the command's text
/// when [commandInPush]. Seconds: [kJobsAfterMin] – [kJobsAfterMax].
@immutable
class JobsSettings {
  const JobsSettings({
    this.showAfterS = 15,
    this.notifyAfterS = 20,
    this.commandInPush = true,
  });

  factory JobsSettings.fromJson(Map<String, Object?> json) => JobsSettings(
    showAfterS: (json['show_after_s'] as num?)?.toInt() ?? 15,
    notifyAfterS: (json['notify_after_s'] as num?)?.toInt() ?? 20,
    commandInPush: json['command_in_push'] as bool? ?? true,
  );

  final int showAfterS;
  final int notifyAfterS;
  final bool commandInPush;

  Map<String, Object?> toJson() => {
    'show_after_s': showAfterS,
    'notify_after_s': notifyAfterS,
    'command_in_push': commandInPush,
  };
}

/// The range of the two thresholds, seconds.
const int kJobsAfterMin = 10;
const int kJobsAfterMax = 600;

/// What the settings offer for a threshold, seconds.
const List<int> kJobsAfterChoices = [10, 15, 20, 30, 60, 120, 300, 600];
