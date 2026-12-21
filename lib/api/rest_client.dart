import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'api_error.dart';
import 'models/models.dart';
import 'protocol.dart';

/// How long a fresh machine view or a unit's log may take: the server asks
/// the desktop's helper first (its own limits are 30 – 35 s).
const Duration _machineFreshTimeout = Duration(seconds: 60);

/// REST client for one server. Every failure is an [ApiError]; a 401 on an
/// authenticated call also triggers [onUnauthorized] (the session drops the
/// token and goes back to pairing).
class DelveApi {
  DelveApi({
    required this.server,
    this.token,
    this.onUnauthorized,
    HttpClientAdapter? adapter,
    Duration connectTimeout = const Duration(seconds: 8),
    Duration receiveTimeout = const Duration(seconds: 20),
  }) : _dio = Dio(
         BaseOptions(
           baseUrl: server.toString(),
           connectTimeout: connectTimeout,
           receiveTimeout: receiveTimeout,
           sendTimeout: receiveTimeout,
           responseType: ResponseType.json,
           headers: {if (token != null) 'Authorization': 'Bearer $token'},
           validateStatus: (s) => s != null && s >= 200 && s < 300,
         ),
       ) {
    if (adapter != null) _dio.httpClientAdapter = adapter;
  }

  /// Server origin, e.g. `https://archlinux.example.ts.net`.
  final Uri server;
  final String? token;
  final void Function()? onUnauthorized;
  final Dio _dio;

  void close() => _dio.close(force: true);

  Future<Map<String, Object?>> _json(
    (String, String) route, {
    Map<String, String> params = const {},
    Map<String, Object?> query = const {},
    Object? body,
    Duration? receiveTimeout,
    Duration? sendTimeout,
    String? contentType,
  }) async {
    try {
      final res = await _dio.request<Object?>(
        ApiRoutes.path(route.$2, params),
        data: body,
        queryParameters: {
          for (final e in query.entries)
            if (e.value != null) e.key: e.value.toString(),
        },
        options: Options(
          method: route.$1,
          receiveTimeout: receiveTimeout,
          sendTimeout: sendTimeout,
          contentType: contentType,
        ),
      );
      final data = res.data;
      if (res.statusCode == 204 || data == null || data == '') {
        return const <String, Object?>{};
      }
      if (data is Map<String, Object?>) return data;
      if (data is Map<Object?, Object?>) {
        return Map<String, Object?>.from(data);
      }
      throw const ApiBadResponse('expected a JSON object');
    } on DioException catch (e) {
      final err = ApiError.fromDio(e);
      if (err is ApiUnauthorized && token != null) {
        onUnauthorized?.call();
      }
      throw err;
    }
  }

  T _parse<T>(Map<String, Object?> json, T Function(Map<String, Object?>) f) {
    try {
      return f(json);
    } on Object catch (e) {
      throw ApiBadResponse('unexpected response: ${e.runtimeType}');
    }
  }

  /// No auth: version and contract revision. Also the reachability probe.
  Future<ServerMeta> meta() async =>
      _parse(await _json(ApiRoutes.meta), ServerMeta.fromJson);

  /// No auth: trades a one-time code for a device token.
  Future<RegisteredDevice> register(
    String code, {
    String? name,
    String? appVersion,
  }) async => _parse(
    await _json(
      ApiRoutes.register,
      body: {'code': code, 'name': ?name, 'app_version': ?appVersion},
    ),
    RegisteredDevice.fromJson,
  );

  Future<ServerStatus> status() async =>
      _parse(await _json(ApiRoutes.status), ServerStatus.fromJson);

  Future<DeviceInfo> deviceMe() async =>
      _parse(await _json(ApiRoutes.deviceMe), DeviceInfo.fromJson);

  /// This device's notification settings; only the given keys change.
  Future<DeviceInfo> patchDevice({
    bool? approvals,
    bool? runDone,
    bool? water,
    bool? brief,
    bool? watches,
    bool? system,
    bool? news,
    bool? terminal,
    bool? alerts,
  }) async => _parse(
    await _json(
      ApiRoutes.patchDevice,
      body: {
        'notify': {
          'approvals': ?approvals,
          'run_done': ?runDone,
          'water': ?water,
          'brief': ?brief,
          'watches': ?watches,
          'system': ?system,
          'news': ?news,
          'terminal': ?terminal,
          'alerts': ?alerts,
        },
      },
    ),
    DeviceInfo.fromJson,
  );

  /// Whether the desktop agent is there for mirrored notifications.
  Future<MirrorStatus> mirror() async =>
      _parse(await _json(ApiRoutes.mirror), MirrorStatus.fromJson);

  // --- the personal profile (P1) -------------------------------------------

  /// What the agent knows about its user, as it is on the desktop now.
  Future<Persona> persona() async =>
      _parse(await _json(ApiRoutes.persona), Persona.fromJson);

  /// Replaces the core with [sections], in this order (a section without a
  /// text is dropped). 503 `persona_no_store` / `persona_not_writable`.
  Future<Persona> putPersonaProfile(List<PersonaSection> sections) async =>
      _parse(
        await _json(
          ApiRoutes.putPersonaProfile,
          body: {
            'sections': [for (final s in sections) s.toJson()],
          },
        ),
        Persona.fromJson,
      );

  /// Creates or replaces the topic file [topic] (by its name). 409
  /// `too_many_topics`, 422 for a name the server does not take.
  Future<Persona> putPersonaTopic(PersonaTopic topic) async => _parse(
    await _json(
      ApiRoutes.putPersonaTopic,
      params: {'name': topic.name},
      body: {
        'title': topic.title,
        'summary': topic.summary,
        'text': topic.text,
        'general': topic.general,
      },
    ),
    Persona.fromJson,
  );

  /// Removes a topic file; 404 `topic_not_found`.
  Future<Persona> deletePersonaTopic(String name) async => _parse(
    await _json(ApiRoutes.deletePersonaTopic, params: {'name': name}),
    Persona.fromJson,
  );

  /// Stores this phone's FCM token on the server (`null` clears it).
  Future<void> putFcmToken(String? fcmToken) async {
    await _json(ApiRoutes.deviceFcm, body: {'token': fcmToken});
  }

  /// Revokes this device's token on the server.
  Future<void> unpair() async {
    await _json(ApiRoutes.unpair);
  }

  // --- conversations, runs, approvals (A3) ---------------------------------

  /// One page of the conversation list, newest first.
  Future<ConversationPage> conversations({
    int limit = 50,
    String? cursor,
    bool archived = false,
  }) async {
    final json = await _json(
      ApiRoutes.conversations,
      query: {'limit': limit, 'cursor': cursor, 'archived': archived},
    );
    return _parse(
      json,
      (j) => ConversationPage([
        for (final c in _list(j, 'data')) Conversation.fromJson(c),
      ], j['next_cursor'] as String?),
    );
  }

  Future<Conversation> conversation(String id) async => _parse(
    await _json(ApiRoutes.conversation, params: {'conversation_id': id}),
    Conversation.fromJson,
  );

  /// The newest [limit] messages before message id [before], oldest first;
  /// assistant messages carry their tool steps.
  Future<MessagePage> messages(
    String conversationId, {
    int? before,
    int limit = 100,
  }) async {
    final json = await _json(
      ApiRoutes.messages,
      params: {'conversation_id': conversationId},
      query: {'before': before, 'limit': limit},
    );
    return _parse(
      json,
      (j) => MessagePage([
        for (final m in _list(j, 'data')) HistoryMessage.fromJson(m),
      ], hasMore: j['has_more']! as bool),
    );
  }

  /// Totals, context fill and the newest [limit] runs (oldest first).
  Future<ConversationUsage> usage(
    String conversationId, {
    int limit = 50,
  }) async {
    final json = await _json(
      ApiRoutes.usage,
      params: {'conversation_id': conversationId},
      query: {'limit': limit},
    );
    return _parse(
      json,
      (j) => ConversationUsage(
        conversationId: j['conversation_id']! as String,
        totals: TokenTotals.fromJson(j['totals']! as Map<String, Object?>),
        context: ContextFill.fromJson(j['context']! as Map<String, Object?>),
        runs: [for (final r in _list(j, 'runs')) Run.fromJson(r)],
        lastModel: j['last_model'] as String?,
      ),
    );
  }

  Future<Conversation> patchConversation(
    String id, {
    bool? thinking,
    bool? archived,
  }) async => _parse(
    await _json(
      ApiRoutes.patchConversation,
      params: {'conversation_id': id},
      body: {'thinking': ?thinking, 'archived': ?archived},
    ),
    Conversation.fromJson,
  );

  /// The global queue: the active run first, then queued runs.
  Future<List<OpenRun>> openRuns() async {
    final json = await _json(ApiRoutes.openRuns);
    return _parse(
      json,
      (j) => [for (final r in _list(j, 'data')) OpenRun.fromJson(r)],
    );
  }

  /// Approvals with one of [statuses], newest first.
  Future<List<Approval>> approvals({
    Iterable<String> statuses = answerableApprovalStatuses,
    int limit = 100,
  }) async {
    final json = await _json(
      ApiRoutes.approvals,
      query: {'status': statuses.join(','), 'limit': limit},
    );
    return _parse(
      json,
      (j) => [for (final a in _list(j, 'data')) Approval.fromJson(a)],
    );
  }

  /// Answers an approval (also a late one); the answer is never queued.
  Future<Approval> answerApproval(
    String requestId,
    ApprovalChoice choice,
  ) async => _parse(
    await _json(
      ApiRoutes.answerApproval,
      params: {'request_id': requestId},
      body: {'choice': choice.wire},
    ),
    Approval.fromJson,
  );

  /// Dashboard cards newest first, optionally of one [type] and from [since].
  Future<List<AgentCard>> cards({
    String? type,
    DateTime? since,
    int limit = 100,
  }) async {
    final json = await _json(
      ApiRoutes.cards,
      query: {
        'type': type,
        'since': since?.toUtc().toIso8601String(),
        'limit': limit,
      },
    );
    return _parse(
      json,
      (j) => [for (final c in _list(j, 'data')) AgentCard.fromJson(c)],
    );
  }

  /// The system view: Hermes, llama-server, the queue, the GPUs (B3).
  Future<SystemInfo> system() async =>
      _parse(await _json(ApiRoutes.system), SystemInfo.fromJson);

  /// Starts or stops llama-server; answers with the new system view. A stop
  /// while a run is active needs [force] (else 409 `run_active`). The server
  /// waits for systemctl, so this may take longer than other calls.
  Future<SystemInfo> llama(LlamaAction action, {bool force = false}) async =>
      _parse(
        await _json(
          ApiRoutes.llama,
          body: {
            'action': action == LlamaAction.stop ? 'stop' : 'start',
            if (force) 'force': true,
          },
          receiveTimeout: const Duration(seconds: 60),
        ),
        SystemInfo.fromJson,
      );

  /// Loads the model preset [name] (M); answers with the new system view.
  /// While llama-server runs this starts the switch (the view says
  /// `switching`); while it is stopped only the selection changes. 409:
  /// `run_active` (needs [force]), `already_active`, `model_not_usable`,
  /// `switch_in_progress`; 404 `unknown_model`.
  Future<SystemInfo> switchModel(String name, {bool force = false}) async =>
      _parse(
        await _json(
          ApiRoutes.llama,
          body: {'action': 'switch', 'model': name, if (force) 'force': true},
          receiveTimeout: const Duration(seconds: 60),
        ),
        SystemInfo.fromJson,
      );

  /// Forgets a failed switch (the previous model is back).
  Future<SystemInfo> dismissSwitch() async => _parse(
    await _json(ApiRoutes.llama, body: {'action': 'dismiss'}),
    SystemInfo.fromJson,
  );

  /// The Observability view for [range] (`24h`, `7d`, `30d`; B5).
  Future<Stats> stats(String range) async => _parse(
    await _json(ApiRoutes.stats, query: {'range': range}),
    Stats.fromJson,
  );

  /// Every schedule, the morning brief first (B4).
  Future<List<Schedule>> schedules() async {
    final json = await _json(ApiRoutes.schedules);
    return _parse(
      json,
      (j) => [for (final s in _list(j, 'data')) Schedule.fromJson(s)],
    );
  }

  /// A new prompt schedule; 422 with a code (`invalid_cron`, `too_frequent`,
  /// `conversation_not_found`, …) when the server does not take it.
  Future<Schedule> createSchedule(ScheduleDraft draft) async => _parse(
    await _json(ApiRoutes.createSchedule, body: draft.toJson()),
    Schedule.fromJson,
  );

  /// Changes the given [fields] (`name`, `cron`, `prompt`,
  /// `conversation_mode`, `conversation_id`, `thinking`, `enabled`); the
  /// brief takes only `cron` and `enabled`.
  Future<Schedule> patchSchedule(
    String id,
    Map<String, Object?> fields,
  ) async => _parse(
    await _json(
      ApiRoutes.patchSchedule,
      params: {'schedule_id': id},
      body: fields,
    ),
    Schedule.fromJson,
  );

  Future<void> deleteSchedule(String id) async {
    await _json(ApiRoutes.deleteSchedule, params: {'schedule_id': id});
  }

  /// Fires a schedule once now; the brief may take a while (the server asks
  /// the desktop for its incidents).
  Future<ScheduleRun> runSchedule(String id) async => _parse(
    await _json(
      ApiRoutes.runSchedule,
      params: {'schedule_id': id},
      receiveTimeout: const Duration(seconds: 60),
    ),
    ScheduleRun.fromJson,
  );

  // --- watches (W2) --------------------------------------------------------

  /// The watches (deleted ones left out), by name.
  Future<List<Watch>> watches() async {
    final json = await _json(ApiRoutes.watches);
    return _parse(
      json,
      (j) => [for (final w in _list(j, 'data')) Watch.fromJson(w)],
    );
  }

  /// One watch; 404 `watch_not_found`.
  Future<Watch> watch(String slug) async => _parse(
    await _json(ApiRoutes.watch, params: {'slug': slug}),
    Watch.fromJson,
  );

  /// A watch's items newest first: [verdicts] (`hits` = match + mechanical,
  /// or `reject`, `error`, …), older than [before] (an item id).
  Future<WatchItemPage> watchItems(
    String slug, {
    List<String> verdicts = const ['hits'],
    int? before,
    int limit = 30,
  }) async {
    final json = await _json(
      ApiRoutes.watchItems,
      params: {'slug': slug},
      query: {'verdict': verdicts.join(','), 'before': before, 'limit': limit},
    );
    return _parse(
      json,
      (j) => WatchItemPage([
        for (final i in _list(j, 'data')) WatchItem.fromJson(i),
      ], j['next_before'] as int?),
    );
  }

  /// Pause, resume or run a watch now (the desktop's cron, through the
  /// helper); 409 `watch_job_missing`, 503 `helper_unavailable`.
  Future<Watch> watchAction(String slug, WatchAction action) async => _parse(
    await _json(
      ApiRoutes.watchAction,
      params: {'slug': slug, 'verb': action.name},
      receiveTimeout: const Duration(seconds: 60),
    ),
    Watch.fromJson,
  );

  /// A schedule's runs, newest first (API 22); [before] the `queued_at` the
  /// page ends at (a page's `nextBefore`). 404 `schedule_not_found`.
  Future<ScheduleRunPage> scheduleRuns(
    String id, {
    DateTime? before,
    int limit = 20,
  }) async {
    final json = await _json(
      ApiRoutes.scheduleRuns,
      params: {'schedule_id': id},
      query: {'before': before?.toUtc().toIso8601String(), 'limit': limit},
    );
    return _parse(
      json,
      (j) => ScheduleRunPage([
        for (final r in _list(j, 'data')) ScheduleRunEntry.fromJson(r),
      ], DateTime.tryParse(j['next_before'] as String? ?? '')),
    );
  }

  // --- news (N2) -----------------------------------------------------------

  /// The Dashboard block.
  Future<NewsDigest> newsDigest() async =>
      _parse(await _json(ApiRoutes.news), NewsDigest.fromJson);

  /// The News page's All view: each topic that is on, in its order.
  Future<List<NewsSection>> newsSections() async {
    final json = await _json(ApiRoutes.newsSections);
    return _parse(
      json,
      (j) => [for (final s in _list(j, 'data')) NewsSection.fromJson(s)],
    );
  }

  /// Stories newest first: of one [topic], or the [saved] ones, or the
  /// [weekly] list (one page, best first); [minScore] leaves out the lower
  /// and the unscored ones; [before] continues from an item id.
  Future<NewsItemPage> newsItems({
    String? topic,
    bool saved = false,
    bool weekly = false,
    int? minScore,
    int? before,
    int limit = 20,
  }) async {
    final json = await _json(
      ApiRoutes.newsItems,
      query: {
        'topic': topic,
        'saved': saved ? 'true' : null,
        'weekly': weekly ? 'true' : null,
        'min_score': minScore,
        'before': before,
        'limit': limit,
      },
    );
    return _parse(
      json,
      (j) => NewsItemPage([
        for (final i in _list(j, 'data')) NewsItem.fromJson(i),
      ], j['next_before'] as int?),
    );
  }

  /// One story with its other sources and its text; 404
  /// `news_item_not_found`. A merged item's id opens its story.
  Future<NewsStory> newsStory(int id) async => _parse(
    await _json(ApiRoutes.newsItem, params: {'item_id': '$id'}),
    NewsStory.fromJson,
  );

  /// Read / saved / feedback (`more` | `less`; [clearFeedback] sends null).
  Future<NewsStory> markNews(
    int id, {
    bool? read,
    bool? saved,
    String? feedback,
    bool clearFeedback = false,
  }) async => _parse(
    await _json(
      ApiRoutes.markNewsItem,
      params: {'item_id': '$id'},
      body: {
        'read': ?read,
        'saved': ?saved,
        if (feedback != null || clearFeedback) 'feedback': feedback,
      },
    ),
    NewsStory.fromJson,
  );

  /// "Fetch text": the collector's next hourly round fetches the article
  /// (a failed one is tried again); 409 `news_no_text` for releases.
  Future<NewsStory> fetchNewsText(int id) async => _parse(
    await _json(ApiRoutes.fetchNewsText, params: {'item_id': '$id'}),
    NewsStory.fromJson,
  );

  /// A feed on or off ("Hide this source" = off).
  Future<NewsSource> setNewsSource(String id, {required bool enabled}) async =>
      _parse(
        await _json(
          ApiRoutes.patchNewsSource,
          params: {'source_id': id},
          body: {'enabled': enabled},
        ),
        NewsSource.fromJson,
      );

  /// The topics in their order, with their feeds and stories of the day.
  Future<List<NewsTopic>> newsTopics() async {
    final json = await _json(ApiRoutes.newsTopics);
    return _parse(
      json,
      (j) => [for (final t in _list(j, 'data')) NewsTopic.fromJson(t)],
    );
  }

  /// A topic's [description], place ([position]) or switch ([enabled]); 404
  /// `news_topic_not_found`.
  Future<NewsTopic> patchNewsTopic(
    String id, {
    String? description,
    int? position,
    bool? enabled,
  }) async => _parse(
    await _json(
      ApiRoutes.patchNewsTopic,
      params: {'topic_id': id},
      body: {
        'description': ?description,
        'position': ?position,
        'enabled': ?enabled,
      },
    ),
    NewsTopic.fromJson,
  );

  /// The feeds and what each answered last.
  Future<List<NewsSource>> newsSources() async {
    final json = await _json(ApiRoutes.newsSources);
    return _parse(
      json,
      (j) => [for (final s in _list(j, 'data')) NewsSource.fromJson(s)],
    );
  }

  /// Removes a feed from the desktop (its stories stay until they age out).
  Future<void> deleteNewsSource(String id) async {
    await _json(ApiRoutes.deleteNewsSource, params: {'source_id': id});
  }

  Future<NewsSettings> newsSettings() async =>
      _parse(await _json(ApiRoutes.newsSettings), NewsSettings.fromJson);

  /// The digest time (`HH:MM`), the must-read push and its daily limit (0-5).
  Future<NewsSettings> patchNewsSettings({
    String? digestAt,
    bool? push,
    int? pushMax,
  }) async => _parse(
    await _json(
      ApiRoutes.patchNewsSettings,
      body: {'digest_at': ?digestAt, 'push': ?push, 'push_max': ?pushMax},
    ),
    NewsSettings.fromJson,
  );

  // --- inbox (I0, API 23) -------------------------------------------------

  /// The Inbox: what needs the reader, newest first, and what was cleared
  /// today.
  Future<Inbox> inbox() async =>
      _parse(await _json(ApiRoutes.inbox), Inbox.fromJson);

  /// Clears the open item [id] (`<kind>:<ref>`); answers with the view after
  /// it. 404 `inbox_item_not_found` (it left by itself), 409 `not_doneable`
  /// (an approval is answered, not cleared).
  Future<Inbox> inboxDone(String id) async => _parse(
    await _json(ApiRoutes.inboxDone, body: {'id': id}),
    Inbox.fromJson,
  );

  /// Takes a clearing back: the item shows again if it is still the case.
  /// 404 `inbox_item_not_found` (it was not cleared).
  Future<Inbox> inboxUndo(String id) async => _parse(
    await _json(ApiRoutes.inboxUndo, body: {'id': id}),
    Inbox.fromJson,
  );

  // --- running commands (T6, API 25) --------------------------------------

  /// The commands running in the desktop's terminals for a while, the
  /// oldest first.
  Future<JobsView> jobs() async =>
      _parse(await _json(ApiRoutes.jobs), JobsView.fromJson);

  Future<JobsSettings> jobsSettings() async =>
      _parse(await _json(ApiRoutes.jobsSettings), JobsSettings.fromJson);

  /// When a running command shows, when its end is pushed (seconds,
  /// 10 – 600), and whether the push carries its text.
  Future<JobsSettings> patchJobsSettings({
    int? showAfterS,
    int? notifyAfterS,
    bool? commandInPush,
  }) async => _parse(
    await _json(
      ApiRoutes.patchJobsSettings,
      body: {
        'show_after_s': ?showAfterS,
        'notify_after_s': ?notifyAfterS,
        'command_in_push': ?commandInPush,
      },
    ),
    JobsSettings.fromJson,
  );

  // --- the machine's state (C1, API 26) ------------------------------------

  /// Units, disks and the journal's errors with a verdict each. [fresh]:
  /// the server asks the desktop again before it answers (slower – the
  /// journal of a noisy day takes a while).
  Future<Machine> machine({bool fresh = false}) async => _parse(
    await _json(
      ApiRoutes.machine,
      query: {if (fresh) 'fresh': true},
      receiveTimeout: fresh ? _machineFreshTimeout : null,
    ),
    Machine.fromJson,
  );

  /// The journal's errors of the last day, grouped by where they came
  /// from, each with its last message.
  Future<MachineErrors> machineErrors({bool fresh = false}) async => _parse(
    await _json(
      ApiRoutes.machineErrors,
      query: {if (fresh) 'fresh': true},
      receiveTimeout: fresh ? _machineFreshTimeout : null,
    ),
    MachineErrors.fromJson,
  );

  /// The last lines of a watched or failed unit's journal; 404
  /// `unit_not_found` for any other unit.
  Future<MachineLog> machineLog({
    required String scope,
    required String unit,
  }) async => _parse(
    await _json(
      ApiRoutes.machineLogs,
      query: {'scope': scope, 'unit': unit},
      receiveTimeout: _machineFreshTimeout,
    ),
    MachineLog.fromJson,
  );

  // --- the timeline (C2, API 27) -------------------------------------------

  /// What happened on the machine, newest first. [before]: the id of the
  /// last row already shown (the next page); [category]: only that kind of
  /// rows. A transaction comes without its package names.
  Future<TimelinePage> timeline({
    int? limit,
    int? before,
    TimelineCategory? category,
  }) async => _parse(
    await _json(
      ApiRoutes.timeline,
      query: {'limit': limit, 'before': before, 'category': category?.name},
    ),
    TimelinePage.fromJson,
  );

  /// One row with everything in its detail (a transaction's packages); 404
  /// `event_not_found`.
  Future<TimelineEvent> timelineEvent(int id) async => _parse(
    await _json(ApiRoutes.timelineEvent, params: {'event_id': '$id'}),
    TimelineEvent.fromJson,
  );

  // --- alerts (C3, API 28) -------------------------------------------------

  /// The alerts firing now (acknowledged ones too), alerts before warnings.
  Future<AlertList> alerts() async =>
      _parse(await _json(ApiRoutes.alerts), AlertList.fromJson);

  /// One alert, firing or resolved; 404 `alert_not_found`.
  Future<Alert> alert(int id) async => _parse(
    await _json(ApiRoutes.alert, params: {'alert_id': '$id'}),
    Alert.fromJson,
  );

  /// Acknowledges a firing alert: off the Dashboard and every device's
  /// notifications, said again only when it gets worse. A resolved or
  /// already acknowledged one comes back as it is; 404 `alert_not_found`.
  Future<Alert> ackAlert(int id) async => _parse(
    await _json(ApiRoutes.ackAlert, params: {'alert_id': '$id'}),
    Alert.fromJson,
  );

  // --- quick actions (C4, API 32) -----------------------------------------

  /// The quick actions with what each did last, and what a Hermes restart
  /// or a reboot would end (the runs, the terminal commands running).
  Future<ActionList> actions() async =>
      _parse(await _json(ApiRoutes.actions), ActionList.fromJson);

  /// One action; the package cache cleanup with its dry run (`preview`).
  Future<ActionDetail> action(ActionName name) async => _parse(
    await _json(
      ApiRoutes.action,
      params: {'name': name.wire},
      receiveTimeout: const Duration(seconds: 30),
    ),
    ActionDetail.fromJson,
  );

  /// Does [name] on the computer; the answer is its row with the new
  /// `last`. [force]: although a run is active (a Hermes restart, a reboot
  /// end it). 409 `run_active`, `busy` (pacman runs), `in_progress`,
  /// `job_missing`, `not_installed`; 501 `not_supported`; 503, 502.
  Future<ActionRow> runAction(ActionName name, {bool force = false}) async =>
      _parse(
        await _json(
          ApiRoutes.runAction,
          params: {'name': name.wire},
          body: {if (force) 'force': true},
          receiveTimeout: const Duration(seconds: 90),
        ),
        ActionRow.fromJson,
      );

  // --- attachments (B6) ---------------------------------------------------

  /// Uploads one photo or file (the raw bytes, the type in `Content-Type`);
  /// unbound until `chat.send` lists its id. 413 `too_large`, 415
  /// `unsupported_image`.
  Future<Attachment> uploadAttachment({
    required String kind,
    required String filename,
    required String mime,
    required Uint8List bytes,
  }) async => _parse(
    await _json(
      ApiRoutes.uploadAttachment,
      query: {'kind': kind, 'filename': filename},
      body: bytes,
      contentType: mime,
      sendTimeout: const Duration(seconds: 120),
      receiveTimeout: const Duration(seconds: 60),
    ),
    Attachment.fromJson,
  );

  /// Speech to text (V3a, API 30): [wav] is the recording; the answer is
  /// the text the computer heard. 503 `stt_unavailable`: the recognizer
  /// does not run; 422 `empty` / `bad_audio` / `too_long`, 413 `too_large`.
  /// The first request after the computer started also waits for the model
  /// to load (~0.5 s).
  ///
  /// [speak] (API 31): the answer will be read aloud – the computer's voice
  /// starts loading now, so that it is ready when the run ends.
  Future<SttResult> transcribe(Uint8List wav, {bool speak = false}) async =>
      _parse(
        await _json(
          ApiRoutes.stt,
          query: {if (speak) 'speak': 1},
          body: wav,
          contentType: 'audio/wav',
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 45),
        ),
        SttResult.fromJson,
      );

  // --- notes (J1, API 35) -------------------------------------------------

  /// Folders and notes changed after [since] (0: everything live, in one
  /// answer); call again with its `seq` while `more`.
  Future<NotesChanges> notesChanges({required int since, int? limit}) async =>
      _parse(
        await _json(
          ApiRoutes.notesChanges,
          query: {'since': since, 'limit': limit},
          receiveTimeout: const Duration(seconds: 60),
        ),
        NotesChanges.fromJson,
      );

  /// The phone's changed folders and notes (at most 200 each); the answer
  /// has the server's rows for them, conflict copies included. 413
  /// `note_too_large`, 400 `invalid_kind` / `invalid_name` / `too_many`.
  Future<NotesUpload> uploadNotes({
    List<NoteFolderIn> folders = const [],
    List<NoteIn> notes = const [],
  }) async => _parse(
    await _json(
      ApiRoutes.uploadNotes,
      body: {
        'folders': [for (final f in folders) f.toJson()],
        'notes': [for (final n in notes) n.toJson()],
      },
      receiveTimeout: const Duration(seconds: 60),
      sendTimeout: const Duration(seconds: 60),
    ),
    NotesUpload.fromJson,
  );

  /// One note at once (the assistant, J6): the same id again answers with
  /// the note as it is.
  Future<NoteWire> createNote(NoteNew note) async => _parse(
    await _json(ApiRoutes.createNote, body: note.toJson()),
    NoteWire.fromJson,
  );

  /// The live folders with their counts, the default one first.
  Future<NotesFolders> noteFolders() async =>
      _parse(await _json(ApiRoutes.noteFolders), NotesFolders.fromJson);

  // --- projects (PR1, API 36) ---------------------------------------------

  /// The projects in their order, each with its counts; [archived]: only
  /// the archived ones.
  Future<ProjectList> projects({bool archived = false}) async => _parse(
    await _json(ApiRoutes.projects, query: {if (archived) 'archived': 'true'}),
    ProjectList.fromJson,
  );

  /// A project with its memory, its files, its newest chats and its
  /// context's size. 404 `not_found`.
  Future<ProjectDetail> project(String id) async => _parse(
    await _json(ApiRoutes.project, params: {'project_id': id}),
    ProjectDetail.fromJson,
  );

  /// A new project ([ProjectIn.name] is needed); with the client's own
  /// [ProjectIn.id] a second try gives the same project.
  Future<Project> createProject(ProjectIn project) async => _parse(
    await _json(ApiRoutes.createProject, body: project.body()),
    Project.fromJson,
  );

  /// A change of a project: what is set in [changes], and its
  /// [ProjectIn.clear] as nulls; `archived` hides or restores it.
  Future<Project> patchProject(String id, ProjectIn changes) async => _parse(
    await _json(
      ApiRoutes.patchProject,
      params: {'project_id': id},
      body: changes.body(),
    ),
    Project.fromJson,
  );

  /// The project's end: its memory and files go, its chats stay without a
  /// project.
  Future<ProjectDeleted> deleteProject(String id) async => _parse(
    await _json(ApiRoutes.deleteProject, params: {'project_id': id}),
    ProjectDeleted.fromJson,
  );

  /// What a new agent chat of the project starts with, and its size.
  Future<ProjectBlock> projectBlock(String id) async => _parse(
    await _json(ApiRoutes.projectBlock, params: {'project_id': id}),
    ProjectBlock.fromJson,
  );

  /// What a cloud chat of the project may send: only the Cloud-marked
  /// parts. 403 `project_local_only`.
  Future<ProjectContext> projectContext(String id) async => _parse(
    await _json(ApiRoutes.projectContext, params: {'project_id': id}),
    ProjectContext.fromJson,
  );

  /// The project's memory, files and chats that have every word of [query].
  Future<ProjectSearch> searchProject(String id, String query) async => _parse(
    await _json(
      ApiRoutes.projectSearch,
      params: {'project_id': id},
      query: {'q': query},
    ),
    ProjectSearch.fromJson,
  );

  /// The project's memory by number; [states]: only these.
  Future<List<ProjectMemory>> projectMemory(
    String id, {
    Set<MemoryState> states = const {},
  }) async {
    final json = await _json(
      ApiRoutes.projectMemory,
      params: {'project_id': id},
      query: {
        if (states.isNotEmpty) 'state': states.map((s) => s.wire).join(','),
      },
    );
    return _parse(
      json,
      (j) => [
        for (final m in (j['data'] as List<Object?>?) ?? const <Object?>[])
          ProjectMemory.fromJson(m! as Map<String, Object?>),
      ],
    );
  }

  /// A new entry – the user's own, or a proposal. 409 `too_many_proposals`.
  Future<ProjectMemory> createProjectMemory(
    String id,
    ProjectMemoryIn entry,
  ) async => _parse(
    await _json(
      ApiRoutes.createProjectMemory,
      params: {'project_id': id},
      body: entry.toJson(),
    ),
    ProjectMemory.fromJson,
  );

  /// A change of an entry; its state moves along the allowed ways (409
  /// `invalid_transition` otherwise).
  Future<ProjectMemory> patchProjectMemory(
    String id,
    String memoryId,
    ProjectMemoryPatch changes,
  ) async => _parse(
    await _json(
      ApiRoutes.patchProjectMemory,
      params: {'project_id': id, 'memory_id': memoryId},
      body: changes.body(),
    ),
    ProjectMemory.fromJson,
  );

  Future<void> deleteProjectMemory(String id, String memoryId) async {
    await _json(
      ApiRoutes.deleteProjectMemory,
      params: {'project_id': id, 'memory_id': memoryId},
    );
  }

  /// The project's files.
  Future<List<ProjectFile>> projectFiles(String id) async {
    final json = await _json(
      ApiRoutes.projectFiles,
      params: {'project_id': id},
    );
    return _parse(
      json,
      (j) => [
        for (final f in (j['data'] as List<Object?>?) ?? const <Object?>[])
          ProjectFile.fromJson(f! as Map<String, Object?>),
      ],
    );
  }

  /// An upload: [bytes] as the raw body. 413 `too_large` (20 MB) /
  /// `project_full` (1 GB), 503 `projects_no_store`.
  Future<ProjectFile> uploadProjectFile(
    String id, {
    required String filename,
    required String mime,
    required Uint8List bytes,
    bool cloud = false,
    bool always = false,
  }) async => _parse(
    await _json(
      ApiRoutes.uploadProjectFile,
      params: {'project_id': id},
      query: {
        'filename': filename,
        if (cloud) 'cloud': 'true',
        if (always) 'always': 'true',
      },
      body: bytes,
      contentType: mime,
      sendTimeout: const Duration(seconds: 120),
      receiveTimeout: const Duration(seconds: 60),
    ),
    ProjectFile.fromJson,
  );

  /// A link to a path on the computer; not available until its copy comes
  /// ([putProjectFileContent]). 400 `invalid_path`.
  Future<ProjectFile> linkProjectFile(String id, ProjectLinkIn link) async =>
      _parse(
        await _json(
          ApiRoutes.linkProjectFile,
          params: {'project_id': id},
          body: link.toJson(),
        ),
        ProjectFile.fromJson,
      );

  /// A link's fresh copy: [bytes] as the raw body.
  Future<ProjectFile> putProjectFileContent(
    String id,
    String fileId, {
    required String mime,
    required Uint8List bytes,
  }) async => _parse(
    await _json(
      ApiRoutes.putProjectFileContent,
      params: {'project_id': id, 'file_id': fileId},
      body: bytes,
      contentType: mime,
      sendTimeout: const Duration(seconds: 120),
      receiveTimeout: const Duration(seconds: 60),
    ),
    ProjectFile.fromJson,
  );

  /// A stretch of a file's extracted text. 409 `no_text`.
  Future<ProjectFileText> projectFileText(
    String id,
    String fileId, {
    int? offset,
    int? limit,
  }) async => _parse(
    await _json(
      ApiRoutes.projectFileText,
      params: {'project_id': id, 'file_id': fileId},
      query: {'offset': offset, 'limit': limit},
    ),
    ProjectFileText.fromJson,
  );

  /// A change of a file. `always`: 409 `too_large_for_always` over 8000
  /// characters, `no_text`.
  Future<ProjectFile> patchProjectFile(
    String id,
    String fileId,
    ProjectFilePatch changes,
  ) async => _parse(
    await _json(
      ApiRoutes.patchProjectFile,
      params: {'project_id': id, 'file_id': fileId},
      body: changes.body(),
    ),
    ProjectFile.fromJson,
  );

  Future<void> deleteProjectFile(String id, String fileId) async {
    await _json(
      ApiRoutes.deleteProjectFile,
      params: {'project_id': id, 'file_id': fileId},
    );
  }

  /// Puts a chat into a project, or – [projectId] null – out of any.
  Future<Conversation> moveConversation(
    String id, {
    required String? projectId,
  }) async => _parse(
    await _json(
      ApiRoutes.patchConversation,
      params: {'conversation_id': id},
      body: {'project_id': projectId},
    ),
    Conversation.fromJson,
  );

  // --- handoffs (AT1, API 37 – 39) ----------------------------------------

  /// Asks for a handoff of the chat as it is now: it is written between the
  /// chat's messages. 409 `handoff_running` / `empty_chat` / `no_previous`.
  Future<Handoff> requestHandoff(
    String conversationId, [
    HandoffIn request = const HandoffIn(),
  ]) async => _parse(
    await _json(
      ApiRoutes.requestHandoff,
      params: {'conversation_id': conversationId},
      body: request.body(),
    ),
    Handoff.fromJson,
  );

  /// What a handoff of the chat would be now: its mode, the recommended
  /// writers, about how long. 409 `empty_chat`.
  Future<HandoffPlan> handoffPlan(
    String conversationId, {
    HandoffDepth? depth,
  }) async => _parse(
    await _json(
      ApiRoutes.handoffPlan,
      params: {'conversation_id': conversationId},
      query: {'depth': depth?.wire},
    ),
    HandoffPlan.fromJson,
  );

  /// A chat's or a project's handoffs, newest first.
  Future<HandoffList> handoffs({
    String? conversationId,
    String? projectId,
    int? limit,
  }) async => _parse(
    await _json(
      ApiRoutes.handoffs,
      query: {
        'conversation_id': conversationId,
        'project_id': projectId,
        'limit': limit,
      },
    ),
    HandoffList.fromJson,
  );

  /// A handoff with its text, the check's findings and the machine facts.
  Future<HandoffDetail> handoff(String id) async => _parse(
    await _json(ApiRoutes.handoff, params: {'handoff_id': id}),
    HandoffDetail.fromJson,
  );

  /// Stops a handoff that is queued or being written.
  Future<Handoff> cancelHandoff(String id) async => _parse(
    await _json(ApiRoutes.cancelHandoff, params: {'handoff_id': id}),
    Handoff.fromJson,
  );

  /// The prompts for writing a handoff on the phone (a General chat's).
  Future<HandoffTemplate> handoffTemplate({
    HandoffDepth depth = HandoffDepth.detailed,
    HandoffMode mode = HandoffMode.fresh,
    String? language,
    bool project = false,
    int? decisionFrom,
    int? openFrom,
  }) async => _parse(
    await _json(
      ApiRoutes.handoffTemplate,
      query: {
        'depth': depth.wire,
        'mode': mode.wire,
        'language': language,
        if (project) 'project': 'true',
        'decision_from': decisionFrom,
        'open_from': openFrom,
      },
    ),
    HandoffTemplate.fromJson,
  );

  /// The device that wakes the computer (W1, API 33), for the app to keep;
  /// 404 `not_configured` when the server has none.
  Future<WakeTarget> wake() async =>
      _parse(await _json(ApiRoutes.wake), WakeTarget.fromJson);

  /// An answer as the computer's voice reads it (V3c, API 31): [text] is
  /// the answer as written (Markdown); the plan's segments go to [tts] one
  /// by one. 422 `empty`, 413 `too_long` (64 KiB).
  Future<TtsPlan> ttsPrepare(String text) async => _parse(
    await _json(ApiRoutes.ttsPrepare, body: {'text': text}),
    TtsPlan.fromJson,
  );

  /// One segment of [ttsPrepare] spoken by the computer: a WAV (24 kHz
  /// mono PCM16). 503 `tts_busy` (no room on the card, or llama-server is
  /// starting), 503 `tts_unavailable`, 502 `tts_failed`; the first request
  /// after a while also waits for the voice to load (up to ~20 s).
  /// [cancel] gives up a request the answer no longer needs.
  Future<Uint8List> tts(String text, {CancelToken? cancel}) async {
    try {
      final res = await _dio.request<List<int>>(
        ApiRoutes.tts.$2,
        data: {'text': text},
        cancelToken: cancel,
        options: Options(
          method: ApiRoutes.tts.$1,
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 60),
        ),
      );
      final data = res.data ?? const <int>[];
      return data is Uint8List ? data : Uint8List.fromList(data);
    } on DioException catch (e) {
      final err = ApiError.fromDio(_jsonError(e));
      if (err is ApiUnauthorized && token != null) onUnauthorized?.call();
      throw err;
    }
  }

  /// An error of a request that expected bytes: its JSON body (`detail`'s
  /// code) came as bytes too.
  static DioException _jsonError(DioException e) {
    final res = e.response;
    final body = res?.data;
    if (res == null || body is! List<int>) return e;
    Object? json;
    try {
      json = jsonDecode(utf8.decode(body));
    } on FormatException {
      return e;
    }
    return e.copyWith(
      response: Response<Object?>(
        requestOptions: res.requestOptions,
        statusCode: res.statusCode,
        headers: res.headers,
        data: json,
      ),
    );
  }

  /// The bytes of an attachment; 410 `attachment_gone` once deleted.
  Future<Uint8List> attachmentBytes(String id) async {
    try {
      final res = await _dio.request<List<int>>(
        ApiRoutes.path(ApiRoutes.attachment.$2, {'attachment_id': id}),
        options: Options(
          method: ApiRoutes.attachment.$1,
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 60),
        ),
      );
      final data = res.data ?? const <int>[];
      return data is Uint8List ? data : Uint8List.fromList(data);
    } on DioException catch (e) {
      final err = ApiError.fromDio(e);
      if (err is ApiUnauthorized && token != null) onUnauthorized?.call();
      throw err;
    }
  }

  /// A new, unsent upload with the same content ("Send again").
  Future<Attachment> copyAttachment(String id) async => _parse(
    await _json(ApiRoutes.copyAttachment, params: {'attachment_id': id}),
    Attachment.fromJson,
  );

  static List<Map<String, Object?>> _list(
    Map<String, Object?> json,
    String key,
  ) => [
    for (final item in json[key]! as List<Object?>)
      item! as Map<String, Object?>,
  ];
}

/// `GET /conversations`: one page and the cursor of the next (null = last).
class ConversationPage {
  const ConversationPage(this.conversations, this.nextCursor);
  final List<Conversation> conversations;
  final String? nextCursor;
}

/// `GET /watches/{slug}/items`: one page and the id to continue from (null =
/// last page).
class WatchItemPage {
  const WatchItemPage(this.items, this.nextBefore);
  final List<WatchItem> items;
  final int? nextBefore;
}

/// `GET /schedules/{id}/runs`: one page and where the next ends (null = last).
class ScheduleRunPage {
  const ScheduleRunPage(this.items, this.nextBefore);
  final List<ScheduleRunEntry> items;
  final DateTime? nextBefore;
}

/// `GET /news/items`: one page and the id to continue from (null = last).
class NewsItemPage {
  const NewsItemPage(this.items, this.nextBefore);
  final List<NewsItem> items;
  final int? nextBefore;
}

/// `GET /conversations/{id}/messages`.
class MessagePage {
  const MessagePage(this.messages, {required this.hasMore});
  final List<HistoryMessage> messages;
  final bool hasMore;
}

/// `GET /conversations/{id}/usage`.
class ConversationUsage {
  const ConversationUsage({
    required this.conversationId,
    required this.totals,
    required this.context,
    required this.runs,
    this.lastModel,
  });
  final String conversationId;
  final TokenTotals totals;
  final ContextFill context;
  final List<Run> runs;

  /// The model that wrote the newest answer (null before the first one).
  final String? lastModel;
}

/// What `POST /schedules` takes.
class ScheduleDraft {
  const ScheduleDraft({
    required this.name,
    required this.cron,
    required this.prompt,
    this.conversationId,
    this.thinking = false,
    this.enabled = true,
  });

  final String name;
  final String cron;
  final String prompt;

  /// null: a new chat for each run (`conversation_mode: new`).
  final String? conversationId;
  final bool thinking;
  final bool enabled;

  Map<String, Object?> toJson() => {
    'name': name,
    'cron': cron,
    'prompt': prompt,
    'conversation_mode': conversationId == null ? 'new' : 'fixed',
    'conversation_id': ?conversationId,
    'thinking': thinking,
    'enabled': enabled,
  };
}

/// `POST /schedules/{id}/run`: the schedule after firing, and what it made
/// (a run for a prompt, a card for the brief).
class ScheduleRun {
  const ScheduleRun({required this.schedule, this.runId, this.cardId});

  factory ScheduleRun.fromJson(Map<String, Object?> json) => ScheduleRun(
    schedule: Schedule.fromJson(json['schedule']! as Map<String, Object?>),
    runId: json['run_id'] as String?,
    cardId: json['card_id'] as String?,
  );

  final Schedule schedule;
  final String? runId;
  final String? cardId;
}
