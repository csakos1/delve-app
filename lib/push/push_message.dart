import 'dart:convert';

/// A push from the backend (FCM data message, delve-backend `push.py`). Every
/// value arrives as a string; anything malformed parses to null and is
/// ignored.
sealed class PushMessage {
  const PushMessage();

  static PushMessage? parse(Map<String, Object?> data) {
    String? s(String key) {
      final v = data[key];
      return v is String ? v : null;
    }

    DateTime? t(String key) {
      final v = s(key);
      return v == null || v.isEmpty ? null : DateTime.tryParse(v);
    }

    switch (s('kind')) {
      case 'approval':
        final requestId = s('request_id');
        final conversationId = s('conversation_id');
        final command = s('command');
        final status = s('status');
        if (requestId == null ||
            conversationId == null ||
            command == null ||
            status == null) {
          return null;
        }
        return ApprovalPush(
          requestId: requestId,
          conversationId: conversationId,
          title: s('title') ?? '',
          actionClass: s('action_class') ?? 'other',
          command: command,
          status: status,
          hermesDeadline: t('hermes_deadline'),
          expiresAt: t('expires_at'),
        );
      case 'approval_resolved':
        final requestId = s('request_id');
        if (requestId == null) return null;
        return ApprovalResolvedPush(
          requestId: requestId,
          status: s('status') ?? '',
        );
      case 'card' when s('type') == 'brief':
        final cardId = s('card_id');
        if (cardId == null) return null;
        return BriefPush(
          cardId: cardId,
          uptimeS: int.tryParse(s('uptime_s') ?? ''),
          updatesCount: int.tryParse(s('updates_count') ?? ''),
          openIncidents: int.tryParse(s('open_incidents') ?? ''),
          llamaState: switch (s('llama_state')) {
            null || '' => null,
            final v => v,
          },
          levelCm: double.tryParse(s('level_cm') ?? ''),
          lateByS: int.tryParse(s('late_by_s') ?? ''),
          alertsFiring: int.tryParse(s('alerts_firing') ?? ''),
        );
      case 'card':
        final cardId = s('card_id');
        final level = double.tryParse(s('level_cm') ?? '');
        final station = s('station');
        if (cardId == null ||
            s('type') != 'water' ||
            level == null ||
            station == null ||
            station.isEmpty) {
          return null;
        }
        return WaterPush(
          cardId: cardId,
          station: station,
          levelCm: level,
          lakeAvgCm: double.tryParse(s('lake_avg_cm') ?? ''),
          trendCm: double.tryParse(s('trend_cm_24h') ?? ''),
        );
      case 'watch':
        final slug = s('slug');
        final item = int.tryParse(s('item') ?? '');
        final title = s('title');
        final url = s('url');
        if (slug == null || item == null || title == null || url == null) {
          return null;
        }
        return WatchPush(
          slug: slug,
          name: s('name') ?? slug,
          item: item,
          title: title,
          url: url,
          available: s('change') == 'available',
          price: switch (s('price')) {
            null || '' => null,
            final v => v,
          },
          reason: switch (s('reason')) {
            null || '' => null,
            final v => v,
          },
          reserved: s('reserved') == 'true',
        );
      case 'system' when s('event') == 'boot':
        final title = s('title');
        if (title == null || title.isEmpty) return null;
        return BootPush(
          title: title,
          body: switch (s('body')) {
            null || '' => null,
            final v => v,
          },
          warn: s('severity') == 'warn',
          eventId: int.tryParse(s('event_id') ?? ''),
          at: s('at') ?? '',
        );
      case 'system' when s('event') == 'power':
        // W2 (API 34): the computer is going down; only `down` is sent
        if (s('state') != 'down') return null;
        return PowerPush(inS: int.tryParse(s('in_s') ?? '') ?? 0, at: t('at'));
      case 'system':
        final to = s('to');
        final down = switch (s('event')) {
          'switch_failed' => false,
          'switch_down' => true,
          _ => null,
        };
        if (down == null || to == null || to.isEmpty) return null;
        return ModelSwitchPush(
          to: to,
          back: switch (s('back')) {
            null || '' => null,
            final v => v,
          },
          down: down,
          at: s('at') ?? '',
        );
      case 'news':
        final item = int.tryParse(s('item') ?? '');
        final title = s('title');
        final url = s('url');
        if (item == null || title == null || title.isEmpty || url == null) {
          return null;
        }
        String? text(String key) => switch (s(key)) {
          null || '' => null,
          final v => v,
        };
        return NewsPush(
          item: item,
          title: title,
          url: url,
          topic: text('topic'),
          publisher: text('publisher'),
          why: text('why'),
          sources: int.tryParse(s('sources') ?? '') ?? 1,
        );
      case 'terminal':
        final id = s('id');
        final code = int.tryParse(s('exit_code') ?? '');
        final seconds = int.tryParse(s('duration_s') ?? '');
        if (id == null || id.isEmpty || code == null || seconds == null) {
          return null;
        }
        String? text(String key) => switch (s(key)) {
          null || '' => null,
          final v => v,
        };
        return TerminalPush(
          id: id,
          exitCode: code,
          duration: Duration(seconds: seconds),
          command: text('command'),
          session: text('session'),
          window: text('window'),
          terminal: text('terminal'),
          tty: text('tty'),
          cwd: text('cwd'),
          note: text('note'),
        );
      case 'alert':
        final id = int.tryParse(s('id') ?? '');
        final title = s('title');
        if (id == null || title == null || title.isEmpty) return null;
        return AlertPush(
          id: id,
          rule: s('rule') ?? '',
          alert: s('severity') == 'alert',
          escalated: s('change') == 'escalated',
          target: s('target') ?? 'machine',
          title: title,
          subtitle: switch (s('subtitle')) {
            null || '' => null,
            final v => v,
          },
          startedAt: t('started_at'),
        );
      case 'alert_resolved':
        final id = int.tryParse(s('id') ?? '');
        if (id == null) return null;
        return AlertResolvedPush(id: id, acked: s('status') == 'acked');
      case 'run_done':
        final conversationId = s('conversation_id');
        final runId = s('run_id');
        if (conversationId == null || runId == null) return null;
        return RunDonePush(
          conversationId: conversationId,
          runId: runId,
          title: s('title') ?? '',
          status: s('status') ?? 'completed',
          preview: s('preview') ?? '',
        );
      default:
        return null;
    }
  }
}

final class ApprovalPush extends PushMessage {
  const ApprovalPush({
    required this.requestId,
    required this.conversationId,
    required this.title,
    required this.actionClass,
    required this.command,
    required this.status,
    this.hermesDeadline,
    this.expiresAt,
  });

  final String requestId;
  final String conversationId;
  final String title;
  final String actionClass;

  /// The start of the command (the backend sends at most 80 characters).
  final String command;

  /// `pending` or `expired_in_hermes`.
  final String status;
  final DateTime? hermesDeadline;
  final DateTime? expiresAt;

  bool get stoppedWaiting => status == 'expired_in_hermes';
}

final class ApprovalResolvedPush extends PushMessage {
  const ApprovalResolvedPush({required this.requestId, required this.status});
  final String requestId;
  final String status;
}

final class RunDonePush extends PushMessage {
  const RunDonePush({
    required this.conversationId,
    required this.runId,
    required this.title,
    required this.status,
    required this.preview,
  });

  final String conversationId;
  final String runId;
  final String title;
  final String status;
  final String preview;

  bool get failed => status == 'failed';
}

/// A new scheduled water reading (`card`, type `water`).
final class WaterPush extends PushMessage {
  const WaterPush({
    required this.cardId,
    required this.station,
    required this.levelCm,
    this.lakeAvgCm,
    this.trendCm,
  });

  final String cardId;
  final String station;
  final double levelCm;
  final double? lakeAvgCm;

  /// Change at the station over 24 h, cm.
  final double? trendCm;
}

/// A new morning brief (`card`, type `brief`, B4); empty fields are null.
final class BriefPush extends PushMessage {
  const BriefPush({
    required this.cardId,
    this.uptimeS,
    this.updatesCount,
    this.openIncidents,
    this.llamaState,
    this.levelCm,
    this.lateByS,
    this.alertsFiring,
  });

  final String cardId;
  final int? uptimeS;
  final int? updatesCount;
  final int? openIncidents;
  final String? llamaState;

  /// Siófok's level, cm.
  final double? levelCm;

  /// Written this long after its time (the desktop was off, N74).
  final int? lateByS;

  /// The alerts firing when it was written (C3, API 28; null from an older
  /// server and with alerts off).
  final int? alertsFiring;
}

/// A watch found something (W2): a new hit, or a held one is free again.
final class WatchPush extends PushMessage {
  const WatchPush({
    required this.slug,
    required this.name,
    required this.item,
    required this.title,
    required this.url,
    required this.available,
    this.price,
    this.reason,
    this.reserved = false,
  });

  final String slug;
  final String name;

  /// The item's id (`watch_items.id`).
  final int item;
  final String title;
  final String url;

  /// `change: available` (was on hold), else a new hit.
  final bool available;
  final String? price;

  /// The judge's sentence (none for a hit by filters only).
  final String? reason;

  /// Still on hold when it was found.
  final bool reserved;
}

/// A model switch that did not work (M): the previous model is back, or -
/// [down] - llama-server is not running. Only failures are pushed.
final class ModelSwitchPush extends PushMessage {
  const ModelSwitchPush({
    required this.to,
    required this.down,
    required this.at,
    this.back,
  });

  /// The model that did not load, as shown ("Qwen3.8-27B · Q6_K").
  final String to;

  /// The model that is loaded again; null: there was none to go back to.
  final String? back;
  final bool down;

  /// When the desktop started the switch (ISO; one notification per switch).
  final String at;
}

/// How the computer came up after a boot (C4, API 32): [title] and [body]
/// as the backend wrote them (the timeline row's); [warn]: something did not
/// come up. One per boot.
final class BootPush extends PushMessage {
  const BootPush({
    required this.title,
    required this.at,
    this.body,
    this.warn = false,
    this.eventId,
  });

  final String title;
  final String? body;
  final bool warn;

  /// The `boot_report` row of the timeline (null when unknown).
  final int? eventId;

  /// When the report was written (ISO).
  final String at;
}

/// The computer is going down (W2, API 34): a power-off asked from a phone
/// ([inS] 10: it powers off ten seconds later) or the system powering off
/// from elsewhere – its menu, its button ([inS] 0). Shows nothing: the
/// home-screen widget changes (W2d).
final class PowerPush extends PushMessage {
  const PowerPush({required this.inS, this.at});

  final int inS;

  /// When the backend sent it (its clock); null when not given.
  final DateTime? at;
}

/// A must-read story (N1b, the app's side N2c): score 9, at most a few a day.
final class NewsPush extends PushMessage {
  const NewsPush({
    required this.item,
    required this.title,
    required this.url,
    this.topic,
    this.publisher,
    this.why,
    this.sources = 1,
  });

  /// The story's id (`news_items.id`).
  final int item;
  final String title;
  final String url;

  /// The topic's name.
  final String? topic;
  final String? publisher;

  /// Why it matters (Hungarian, from the local model).
  final String? why;

  /// Its sources, itself included (API 20; 1 from an older backend).
  final int sources;
}

/// A command in one of the desktop's terminals ended (T6, API 25) after
/// running for a while. Empty fields are null.
final class TerminalPush extends PushMessage {
  const TerminalPush({
    required this.id,
    required this.exitCode,
    required this.duration,
    this.command,
    this.session,
    this.window,
    this.terminal,
    this.tty,
    this.cwd,
    this.note,
  });

  /// The hook's name for this run of the command.
  final String id;
  final int exitCode;
  final Duration duration;

  /// The start of the command (at most 120 characters); null when it was
  /// typed with a leading space or the push carries no command texts.
  final String? command;

  /// The tmux session (null outside tmux): a terminal tab of the app when
  /// one is open for it.
  final String? session;
  final String? window;

  /// `tmux`, or the emulator outside it (`kitty`, `ssh`).
  final String? terminal;
  final String? tty;
  final String? cwd;

  /// The command's last progress note.
  final String? note;

  bool get ok => exitCode == 0;

  /// Where it ran, as shown: the tmux session, else the terminal and tty.
  String get place =>
      session ?? [terminal, tty].whereType<String>().join(' · ');
}

/// Something wrong on the machine (C3, API 28): an alert fired, or a
/// warning became an alert ([escalated]). The backend wrote [title] and
/// [subtitle].
final class AlertPush extends PushMessage {
  const AlertPush({
    required this.id,
    required this.rule,
    required this.alert,
    required this.escalated,
    required this.target,
    required this.title,
    this.subtitle,
    this.startedAt,
  });

  /// The alert's id (`alerts.id`): one notification per alert.
  final int id;
  final String rule;

  /// An alert; false: a warning.
  final bool alert;
  final bool escalated;

  /// Where a tap opens: `machine`, `system`, `timeline` or `settings`.
  final String target;
  final String title;
  final String? subtitle;
  final DateTime? startedAt;
}

/// A pushed alert is over, or was acknowledged on some device ([acked]):
/// its notification goes.
final class AlertResolvedPush extends PushMessage {
  const AlertResolvedPush({required this.id, required this.acked});
  final int id;
  final bool acked;
}

/// The notification id of alert [id] (its push and its removal).
int alertNotificationId(int id) => notificationId('alert:$id');

/// Notification id for a key (request id, run id): FNV-1a, positive 31 bit.
/// Stable across isolates and app starts, so the background handler can
/// replace or remove what another isolate showed.
int notificationId(String key) {
  var h = 0x811c9dc5;
  for (final b in utf8.encode(key)) {
    h ^= b;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h & 0x7fffffff;
}

/// What a tap or an action carries back: the notification's payload.
class PushTarget {
  const PushTarget({
    required this.kind,
    this.conversationId,
    this.requestId,
    this.slug,
    this.url,
    this.item,
    this.session,
    this.alert,
    this.place,
  });

  static PushTarget? decode(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final j = jsonDecode(payload);
      if (j is! Map<String, Object?>) return null;
      final kind = j['kind'];
      final conv = j['conversation_id'];
      final req = j['request_id'];
      final slug = j['slug'];
      final url = j['url'];
      final item = j['item'];
      final session = j['session'];
      final alert = j['alert'];
      final place = j['place'];
      if (kind is! String) return null;
      // a watch's notification needs its watch, a story's its story, a
      // chat's its chat; a card's opens the dashboard, a system one System,
      // a boot report the Timeline (C4), a command's the Terminal (its tab,
      // when it names one)
      final ok = switch (kind) {
        'watch' => slug is String,
        'news' => item is int,
        'alert' => alert is int,
        'card' || 'system' || 'boot' || 'terminal' => true,
        _ => conv is String,
      };
      if (!ok) return null;
      return PushTarget(
        kind: kind,
        conversationId: conv is String ? conv : null,
        requestId: req is String ? req : null,
        slug: slug is String ? slug : null,
        url: url is String ? url : null,
        item: item is int ? item : null,
        session: session is String ? session : null,
        alert: alert is int ? alert : null,
        place: place is String ? place : null,
      );
    } on FormatException {
      return null;
    }
  }

  /// `approval`, `run_done`, `card`, `watch`, `system`, `boot`, `news`,
  /// `terminal` or `alert`.
  final String kind;

  /// null for a card, a watch, a system and a boot notification.
  final String? conversationId;
  final String? requestId;

  /// A watch's notification: the watch and the listing's link.
  final String? slug;
  final String? url;

  /// A story's notification: the story (`news_items.id`).
  final int? item;

  /// A finished command's notification: its tmux session (null outside
  /// tmux).
  final String? session;

  /// An alert's notification (C3): the alert, and where it opens
  /// (`machine`, `system`, `timeline`, `settings`).
  final int? alert;
  final String? place;

  String encode() => jsonEncode({
    'kind': kind,
    'conversation_id': ?conversationId,
    'request_id': ?requestId,
    'slug': ?slug,
    'url': ?url,
    'item': ?item,
    'session': ?session,
    'alert': ?alert,
    'place': ?place,
  });
}
