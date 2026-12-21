// Client side of the contract: REST routes, client frames, revision.

/// Oldest backend contract this build works with (`/meta` `api_revision`).
/// Raise it together with the models when the app starts relying on a newer
/// contract; a smaller server revision shows the "server too old" screen.
const int kMinApiRevision = 21; // 21: pushes on the socket (desktop app)

/// The revision that lists a schedule's runs (`GET /schedules/{id}/runs`);
/// an older server shows only the last run.
const int kScheduleRunsRevision = 22;

/// The revision that has the Inbox (`GET /inbox`, I0); with an older server
/// the desktop shows no Inbox.
const int kInboxRevision = 23;

/// The revision that has the running commands (`GET /jobs`, the `terminal`
/// push, T6); with an older server the app shows nothing of them.
const int kJobsRevision = 25;

/// The revision that has the machine's own state (`GET /machine`, C1): its
/// units, disks and the journal's errors, and the brief's `machine` part;
/// with an older server the app shows nothing of it.
const int kMachineRevision = 26;

/// The revision that has the timeline (`GET /timeline`, C2): what happened
/// on the machine, one row each; with an older server the app shows nothing
/// of it.
const int kTimelineRevision = 27;

/// The revision that has alerts (`GET /alerts`, the `alert` push, C3): what
/// is wrong on the machine, said once until it is over; with an older
/// server the app shows nothing of it.
const int kAlertsRevision = 28;

/// The revision that takes the phone screen with a question (`chat.send`
/// `context`, V2b): the assistant sends it so; with an older server it goes
/// as a `screen.md` attachment (V1b).
const int kScreenContextRevision = 29;

/// The revision that recognises speech (`POST /stt`, V3a): the assistant's
/// microphone sends the recording there; with an older server it says the
/// server needs an update.
const int kSttRevision = 30;

/// How long one recording may be when `/meta` does not say (`stt_max_s`).
const double kSttDefaultMaxS = 60;

/// The revision that reads answers aloud (`POST /tts/prepare`, `POST /tts`,
/// `/stt?speak=1`, `/meta` `tts`; V3c): the assistant speaks with the
/// computer's voice; with an older server the phone's own voice reads the
/// answer, cut up by the app.
const int kTtsRevision = 31;

/// The revision that has the quick actions (`GET /actions`, `POST
/// /actions/{name}`, C4), the `boot` push, the CPU's temperature in `/system`
/// and `must` in the News sections; with an older server More shows no
/// Actions.
const int kActionsRevision = 32;

/// The revision that hands the app the device that wakes the computer (`GET
/// /wake`, W1): the app keeps its address and key, and offers Wake when the
/// computer no longer answers; with an older server there is no Wake.
const int kWakeRevision = 33;

/// The revision that can power the computer off (`POST /actions/poweroff`,
/// W2): the power strip's Off and the Actions page's Power off; with an
/// older server Off stays off.
const int kPowerRevision = 34;

/// The revision that has the notes (J1, API 35): their sync (`GET` / `POST
/// /notes/changes`, `notes.updated`), one note in one call (`POST /notes`),
/// the folders with their counts, and `/system` `host.booted_at` (the power
/// strip's “On · 3 h 12 min”); with an older server the notes stay on the
/// phone and the strip says “On”.
const int kNotesRevision = 35;

/// The revision that has the projects (PR1, API 36): `/projects…`, a chat's
/// `project_id`, `chat.send`'s `project_id`, `projects.updated`; with an
/// older server Chats shows no Projects.
const int kProjectsRevision = 36;

/// The revision whose handoffs are whole (AT1, API 39): a handoff of a chat
/// (`POST /conversations/{id}/handoff`, `handoffs.updated`), a new chat from
/// one (`chat.send`'s `handoff_id`, API 38), the plan before asking and the
/// memory proposals; with an older server a chat has no “Write handoff”.
const int kHandoffsRevision = 39;

/// REST routes the app calls (method + path template); checked against the
/// backend contract in `test/contract_test.dart`.
abstract final class ApiRoutes {
  static const String prefix = '/api/v1';

  static const health = ('GET', '/api/v1/health');
  static const meta = ('GET', '/api/v1/meta');
  static const status = ('GET', '/api/v1/status');
  static const register = ('POST', '/api/v1/devices/register');
  static const deviceMe = ('GET', '/api/v1/devices/me');
  static const deviceFcm = ('PUT', '/api/v1/devices/me/fcm');
  static const unpair = ('DELETE', '/api/v1/devices/me');
  static const patchDevice = ('PATCH', '/api/v1/devices/me');
  static const conversations = ('GET', '/api/v1/conversations');
  static const conversation = (
    'GET',
    '/api/v1/conversations/{conversation_id}',
  );
  static const patchConversation = (
    'PATCH',
    '/api/v1/conversations/{conversation_id}',
  );
  static const messages = (
    'GET',
    '/api/v1/conversations/{conversation_id}/messages',
  );
  static const usage = ('GET', '/api/v1/conversations/{conversation_id}/usage');
  static const approvals = ('GET', '/api/v1/approvals');
  static const answerApproval = ('POST', '/api/v1/approvals/{request_id}');
  static const openRuns = ('GET', '/api/v1/runs/open');
  static const cards = ('GET', '/api/v1/cards');
  static const system = ('GET', '/api/v1/system');
  static const llama = ('POST', '/api/v1/system/llama');
  static const schedules = ('GET', '/api/v1/schedules');
  static const createSchedule = ('POST', '/api/v1/schedules');
  static const patchSchedule = ('PATCH', '/api/v1/schedules/{schedule_id}');
  static const deleteSchedule = ('DELETE', '/api/v1/schedules/{schedule_id}');
  static const runSchedule = ('POST', '/api/v1/schedules/{schedule_id}/run');

  /// API 22: a schedule's runs, newest first (the desktop's Runs inspector).
  static const scheduleRuns = ('GET', '/api/v1/schedules/{schedule_id}/runs');
  static const stats = ('GET', '/api/v1/stats');
  static const uploadAttachment = ('POST', '/api/v1/attachments');
  static const attachment = ('GET', '/api/v1/attachments/{attachment_id}');
  static const copyAttachment = (
    'POST',
    '/api/v1/attachments/{attachment_id}/copy',
  );
  static const watches = ('GET', '/api/v1/watches');
  static const watch = ('GET', '/api/v1/watches/{slug}');
  static const watchItems = ('GET', '/api/v1/watches/{slug}/items');
  static const watchAction = ('POST', '/api/v1/watches/{slug}/{verb}');

  /// Notification mirroring (DA2). [mirrorPhone] is sent by the Android side
  /// (MirrorWire.kt), not from Dart: the listener runs without the engine.
  static const mirror = ('GET', '/api/v1/mirror');
  static const mirrorPhone = ('POST', '/api/v1/mirror/phone');

  /// The desktop agent's two routes; the app's token does not open them.
  /// Listed because the contract lists them.
  static const deskNext = ('GET', '/api/v1/desk/next');
  static const deskIcon = ('GET', '/api/v1/desk/icon/{icon}');

  /// The personal profile (P1): More → About me.
  static const persona = ('GET', '/api/v1/persona');
  static const putPersonaProfile = ('PUT', '/api/v1/persona/profile');
  static const putPersonaTopic = ('PUT', '/api/v1/persona/topics/{name}');
  static const deletePersonaTopic = ('DELETE', '/api/v1/persona/topics/{name}');

  /// News (N1-N2): the Dashboard block, the page, a story, its marks and
  /// "Fetch text"; the topics, feeds and settings.
  static const news = ('GET', '/api/v1/news');
  static const newsSections = ('GET', '/api/v1/news/sections');
  static const newsItems = ('GET', '/api/v1/news/items');
  static const newsItem = ('GET', '/api/v1/news/items/{item_id}');
  static const markNewsItem = ('PATCH', '/api/v1/news/items/{item_id}');
  static const fetchNewsText = ('POST', '/api/v1/news/items/{item_id}/text');
  static const newsTopics = ('GET', '/api/v1/news/topics');
  static const createNewsTopic = ('POST', '/api/v1/news/topics');
  static const patchNewsTopic = ('PATCH', '/api/v1/news/topics/{topic_id}');
  static const deleteNewsTopic = ('DELETE', '/api/v1/news/topics/{topic_id}');
  static const newsSources = ('GET', '/api/v1/news/sources');
  static const createNewsSource = ('POST', '/api/v1/news/sources');
  static const patchNewsSource = ('PATCH', '/api/v1/news/sources/{source_id}');
  static const deleteNewsSource = (
    'DELETE',
    '/api/v1/news/sources/{source_id}',
  );
  static const newsSettings = ('GET', '/api/v1/news/settings');
  static const patchNewsSettings = ('PATCH', '/api/v1/news/settings');

  /// The Inbox (I0, API 23): what needs the reader, clearing an item and
  /// taking that back.
  static const inbox = ('GET', '/api/v1/inbox');
  static const inboxDone = ('POST', '/api/v1/inbox/done');
  static const inboxUndo = ('POST', '/api/v1/inbox/undo');

  /// Running commands (T6, API 25): the list and its settings. [deskJobs]
  /// is the shell hook's (the desktop agent's token), never called here.
  static const deskJobs = ('POST', '/api/v1/desk/jobs');
  static const jobs = ('GET', '/api/v1/jobs');
  static const jobsSettings = ('GET', '/api/v1/jobs/settings');
  static const patchJobsSettings = ('PATCH', '/api/v1/jobs/settings');

  /// The machine's state (C1, API 26): units, disks and the journal's
  /// errors with a verdict each; the errors grouped by where they came
  /// from; the last lines of one watched or failed unit.
  static const machine = ('GET', '/api/v1/machine');
  static const machineErrors = ('GET', '/api/v1/machine/errors');
  static const machineLogs = ('GET', '/api/v1/machine/logs');

  /// The timeline (C2, API 27): what happened, newest first, in pages and
  /// by category; one row with all of its detail (a transaction's packages).
  static const timeline = ('GET', '/api/v1/timeline');
  static const timelineEvent = ('GET', '/api/v1/timeline/{event_id}');

  /// Alerts (C3, API 28): the firing ones, one of them, acknowledging one.
  static const alerts = ('GET', '/api/v1/alerts');
  static const alert = ('GET', '/api/v1/alerts/{alert_id}');
  static const ackAlert = ('POST', '/api/v1/alerts/{alert_id}/ack');

  /// Quick actions (C4, API 32): the list, one with its preview, doing one.
  static const actions = ('GET', '/api/v1/actions');
  static const action = ('GET', '/api/v1/actions/{name}');
  static const runAction = ('POST', '/api/v1/actions/{name}');

  /// Speech to text (V3a, API 30): the recording as the raw body (WAV) →
  /// `stt_result`.
  static const stt = ('POST', '/api/v1/stt');

  /// Speech (V3c, API 31): an answer as the voice reads it (`{text}` →
  /// `tts_plan`), and one of its segments as WAV.
  static const ttsPrepare = ('POST', '/api/v1/tts/prepare');
  static const tts = ('POST', '/api/v1/tts');

  /// Waking the computer (W1, API 33): the waking device's address and key,
  /// for when the computer – and the server with it – is off.
  static const wake = ('GET', '/api/v1/wake');

  /// Notes (J1, API 35): what changed after a cursor, the phone's own
  /// changes, one note in one call (the assistant, J6), the folders with
  /// their counts.
  static const notesChanges = ('GET', '/api/v1/notes/changes');
  static const uploadNotes = ('POST', '/api/v1/notes/changes');
  static const createNote = ('POST', '/api/v1/notes');
  static const noteFolders = ('GET', '/api/v1/notes/folders');

  /// Projects (PR1, API 36): the list, one with its memory and files, its
  /// making, change and end; what an agent chat of it starts with (`block`),
  /// what a cloud chat may send (`context`), and a search in it.
  static const projects = ('GET', '/api/v1/projects');
  static const createProject = ('POST', '/api/v1/projects');
  static const project = ('GET', '/api/v1/projects/{project_id}');
  static const patchProject = ('PATCH', '/api/v1/projects/{project_id}');
  static const deleteProject = ('DELETE', '/api/v1/projects/{project_id}');
  static const projectBlock = ('GET', '/api/v1/projects/{project_id}/block');
  static const projectContext = (
    'GET',
    '/api/v1/projects/{project_id}/context',
  );
  static const projectSearch = ('GET', '/api/v1/projects/{project_id}/search');

  /// A project's memory: the entries, a new one, a change (also accepting,
  /// rejecting, closing and reopening), a removal.
  static const projectMemory = ('GET', '/api/v1/projects/{project_id}/memory');
  static const createProjectMemory = (
    'POST',
    '/api/v1/projects/{project_id}/memory',
  );
  static const patchProjectMemory = (
    'PATCH',
    '/api/v1/projects/{project_id}/memory/{memory_id}',
  );
  static const deleteProjectMemory = (
    'DELETE',
    '/api/v1/projects/{project_id}/memory/{memory_id}',
  );

  /// A project's files: the list, an upload (the raw body), a link to a
  /// path on the computer, a link's fresh copy, the bytes, the extracted
  /// text, a change, a removal.
  static const projectFiles = ('GET', '/api/v1/projects/{project_id}/files');
  static const uploadProjectFile = (
    'POST',
    '/api/v1/projects/{project_id}/files',
  );
  static const linkProjectFile = (
    'POST',
    '/api/v1/projects/{project_id}/files/link',
  );
  static const putProjectFileContent = (
    'PUT',
    '/api/v1/projects/{project_id}/files/{file_id}/content',
  );
  static const projectFile = (
    'GET',
    '/api/v1/projects/{project_id}/files/{file_id}',
  );
  static const projectFileText = (
    'GET',
    '/api/v1/projects/{project_id}/files/{file_id}/text',
  );
  static const patchProjectFile = (
    'PATCH',
    '/api/v1/projects/{project_id}/files/{file_id}',
  );
  static const deleteProjectFile = (
    'DELETE',
    '/api/v1/projects/{project_id}/files/{file_id}',
  );

  /// Handoffs (AT1, API 37 – 39): asking for one of a chat, what it would
  /// be (`plan`), a chat's or a project's handoffs, one with its text,
  /// cancelling, and the prompts for a client that writes one itself.
  static const requestHandoff = (
    'POST',
    '/api/v1/conversations/{conversation_id}/handoff',
  );
  static const handoffPlan = (
    'GET',
    '/api/v1/conversations/{conversation_id}/handoff/plan',
  );
  static const handoffs = ('GET', '/api/v1/handoffs');
  static const handoff = ('GET', '/api/v1/handoffs/{handoff_id}');
  static const cancelHandoff = ('POST', '/api/v1/handoffs/{handoff_id}/cancel');
  static const handoffTemplate = ('GET', '/api/v1/handoff/template');
  static const ws = ('WS', '/api/v1/ws');

  static const List<(String, String)> all = <(String, String)>[
    health,
    meta,
    status,
    register,
    deviceMe,
    deviceFcm,
    unpair,
    patchDevice,
    conversations,
    conversation,
    patchConversation,
    messages,
    usage,
    approvals,
    answerApproval,
    openRuns,
    cards,
    system,
    llama,
    schedules,
    createSchedule,
    patchSchedule,
    deleteSchedule,
    runSchedule,
    scheduleRuns,
    stats,
    uploadAttachment,
    attachment,
    copyAttachment,
    watches,
    watch,
    watchItems,
    watchAction,
    mirror,
    mirrorPhone,
    deskNext,
    deskIcon,
    persona,
    putPersonaProfile,
    putPersonaTopic,
    deletePersonaTopic,
    news,
    newsSections,
    newsItems,
    newsItem,
    markNewsItem,
    fetchNewsText,
    newsTopics,
    createNewsTopic,
    patchNewsTopic,
    deleteNewsTopic,
    newsSources,
    createNewsSource,
    patchNewsSource,
    deleteNewsSource,
    newsSettings,
    patchNewsSettings,
    inbox,
    inboxDone,
    inboxUndo,
    deskJobs,
    jobs,
    jobsSettings,
    patchJobsSettings,
    machine,
    machineErrors,
    machineLogs,
    timeline,
    timelineEvent,
    alerts,
    alert,
    ackAlert,
    actions,
    action,
    runAction,
    stt,
    ttsPrepare,
    tts,
    wake,
    notesChanges,
    uploadNotes,
    createNote,
    noteFolders,
    projects,
    createProject,
    project,
    patchProject,
    deleteProject,
    projectBlock,
    projectContext,
    projectSearch,
    projectMemory,
    createProjectMemory,
    patchProjectMemory,
    deleteProjectMemory,
    projectFiles,
    uploadProjectFile,
    linkProjectFile,
    putProjectFileContent,
    projectFile,
    projectFileText,
    patchProjectFile,
    deleteProjectFile,
    requestHandoff,
    handoffPlan,
    handoffs,
    handoff,
    cancelHandoff,
    handoffTemplate,
    ws,
  ];

  /// Fills `{name}` placeholders: `path(messages.$2, {'conversation_id': id})`.
  static String path(
    String template, [
    Map<String, String> params = const {},
  ]) => template.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) {
    final v = params[m[1]!];
    if (v == null) throw ArgumentError('missing path parameter ${m[1]}');
    return Uri.encodeComponent(v);
  });
}

/// Approval answers the app may send (`always` is never offered).
enum ApprovalChoice {
  once,
  session,
  deny;

  String get wire => name;
}

/// Frames the app sends: `{type, id, data}`. Optional keys are left out when
/// null, never sent as null.
abstract final class ClientFrames {
  static Map<String, Object?> _frame(
    String type,
    String id,
    Map<String, Object?> data,
  ) => <String, Object?>{
    'type': type,
    'id': id,
    'data': <String, Object?>{
      for (final e in data.entries)
        if (e.value != null) e.key: e.value,
    },
  };

  /// The first frame; [lastSeq] and [epoch] resume the event stream.
  static Map<String, Object?> hello({
    required String id,
    required String deviceToken,
    int? lastSeq,
    String? epoch,
  }) => _frame('hello', id, {
    'device_token': deviceToken,
    'last_seq': lastSeq,
    'epoch': epoch,
  });

  /// Idempotent on [clientMsgId] (UUIDv4); a new conversation when
  /// [conversationId] is null. [attachmentIds]: uploads to bind (at most 4);
  /// with them [text] may be empty. A new chat may go into a project
  /// ([projectId], API 36) and may start from a finished handoff
  /// ([handoffId], API 38); the server refuses a handoff for an existing
  /// chat and ignores a project for one.
  static Map<String, Object?> chatSend({
    required String id,
    required String text,
    required String clientMsgId,
    String? conversationId,
    bool? thinking,
    List<String> attachmentIds = const [],
    Map<String, Object?>? context,
    String? projectId,
    String? handoffId,
  }) => _frame('chat.send', id, {
    'text': text,
    'client_msg_id': clientMsgId,
    'conversation_id': conversationId,
    'thinking': thinking,
    'attachment_ids': attachmentIds.isEmpty ? null : attachmentIds,
    'context': context,
    'project_id': projectId,
    'handoff_id': handoffId,
  });

  static Map<String, Object?> conversationSet({
    required String id,
    required String conversationId,
    bool? thinking,
    bool? archived,
  }) => _frame('conversation.set', id, {
    'conversation_id': conversationId,
    'thinking': thinking,
    'archived': archived,
  });

  /// [runId] may be the queue id (`q_…`) or the Hermes id (`run_…`).
  static Map<String, Object?> runStop({
    required String id,
    required String runId,
  }) => _frame('run.stop', id, {'run_id': runId});

  static Map<String, Object?> approvalRespond({
    required String id,
    required String requestId,
    required ApprovalChoice choice,
  }) => _frame('approval.respond', id, {
    'request_id': requestId,
    'choice': choice.wire,
  });

  static Map<String, Object?> sync({
    required String id,
    required String conversationId,
    int? afterMessageId,
  }) => _frame('sync', id, {
    'conversation_id': conversationId,
    'after_message_id': afterMessageId,
  });

  static Map<String, Object?> ping({required String id}) =>
      _frame('ping', id, const {});
}

/// WebSocket close codes used by the backend.
abstract final class WsClose {
  static const int protocolError = 4400;
  static const int unauthorized = 4401;
  static const int timeoutOrSlow = 4408;
}

/// `POST /system/llama` actions.
enum LlamaAction { start, stop, switchModel, dismiss }

/// `POST /watches/{slug}/{verb}`: through the desktop's cron (W2).
enum WatchAction { pause, resume, run }
