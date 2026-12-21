import 'package:flutter/foundation.dart';

// Handoffs (AT1, API 37 – 39): the wire shapes of `/api/v1/handoffs…` and
// `/api/v1/conversations/{id}/handoff…`. A handoff is a document the model
// writes from a chat, from which a new chat can go on.

DateTime? _time(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toUtc() : null;

String? _iso(DateTime? t) => t?.toUtc().toIso8601String();

String _str(Map<String, Object?> j, String k) => switch (j[k]) {
  final String s => s,
  _ => '',
};

String? _strOrNull(Map<String, Object?> j, String k) => switch (j[k]) {
  final String s => s,
  _ => null,
};

int _int(Map<String, Object?> j, String k) => switch (j[k]) {
  final int i => i,
  final num n => n.toInt(),
  _ => 0,
};

int? _intOrNull(Map<String, Object?> j, String k) => switch (j[k]) {
  final int i => i,
  final num n => n.toInt(),
  _ => null,
};

double? _doubleOrNull(Map<String, Object?> j, String k) => switch (j[k]) {
  final num n => n.toDouble(),
  _ => null,
};

bool _bool(Map<String, Object?> j, String k) => j[k] == true;

List<Map<String, Object?>> _list(Map<String, Object?> j, String k) => [
  for (final e in (j[k] as List<Object?>?) ?? const <Object?>[])
    if (e is Map<String, Object?>) e,
];

List<String> _strings(Map<String, Object?> j, String k) => [
  for (final e in (j[k] as List<Object?>?) ?? const <Object?>[])
    if (e is String) e,
];

Map<String, Object?>? _objOrNull(Map<String, Object?> j, String k) =>
    switch (j[k]) {
      final Map<String, Object?> m => m,
      _ => null,
    };

/// Where a handoff stands.
enum HandoffStatus {
  queued,
  running,
  done,
  failed,
  cancelled;

  String get wire => name;

  /// It is still being written, or waits for its turn.
  bool get open => this == queued || this == running;

  /// An unknown state is taken as over and failed (nothing spins for ever).
  static HandoffStatus of(String? wire) => HandoffStatus.values.firstWhere(
    (s) => s.name == wire,
    orElse: () => HandoffStatus.failed,
  );
}

/// How deep a handoff goes; `thorough` adds a fix round after the check.
enum HandoffDepth {
  brief,
  detailed,
  thorough;

  String get wire => name;

  static HandoffDepth of(String? wire) => HandoffDepth.values.firstWhere(
    (d) => d.name == wire,
    orElse: () => HandoffDepth.detailed,
  );
}

/// `new`: from the chat alone; `consolidated`: it replaces the chat's
/// previous handoff.
enum HandoffMode {
  fresh('new'),
  consolidated('consolidated');

  const HandoffMode(this.wire);

  final String wire;

  static HandoffMode of(String? wire) =>
      wire == 'consolidated' ? HandoffMode.consolidated : HandoffMode.fresh;
}

/// What the machine check found: [count] findings, by kind in [kinds]
/// (`identifier`, `path_unverified`, `section_missing`, `open_restored`, …).
@immutable
class HandoffCheck {
  const HandoffCheck({this.count = 0, this.kinds = const {}});

  factory HandoffCheck.fromJson(Map<String, Object?> j) => HandoffCheck(
    count: _int(j, 'count'),
    kinds: {
      for (final e in (_objOrNull(j, 'kinds') ?? const {}).entries)
        if (e.value case final num n) e.key: n.toInt(),
    },
  );

  final int count;
  final Map<String, int> kinds;

  Map<String, Object?> toJson() => {'count': count, 'kinds': kinds};
}

/// What `thorough`'s fix round did: the findings [before] and [after] it;
/// [kept]: its text replaced the draft.
@immutable
class HandoffFixed {
  const HandoffFixed({this.kept = false, this.before = 0, this.after = 0});

  factory HandoffFixed.fromJson(Map<String, Object?> j) => HandoffFixed(
    kept: _bool(j, 'kept'),
    before: _int(j, 'before'),
    after: _int(j, 'after'),
  );

  final bool kept;
  final int before;
  final int after;

  Map<String, Object?> toJson() => {
    'kept': kept,
    'before': before,
    'after': after,
  };
}

/// What a project chat's handoff proposed for the project's memory.
@immutable
class HandoffProposals {
  const HandoffProposals({
    this.proposed = 0,
    this.accepted = 0,
    this.skipped = 0,
  });

  factory HandoffProposals.fromJson(Map<String, Object?> j) => HandoffProposals(
    proposed: _int(j, 'proposed'),
    accepted: _int(j, 'accepted'),
    skipped: _int(j, 'skipped'),
  );

  /// They wait for the user on the project's Memory.
  final int proposed;

  /// Entries at once (the project accepts its handoffs' proposals).
  final int accepted;
  final int skipped;

  Map<String, Object?> toJson() => {
    'proposed': proposed,
    'accepted': accepted,
    'skipped': skipped,
  };
}

/// `handoff`: a handoff of a chat, without its text. [step] of [steps] while
/// it is written; [previousId]: the handoff it replaces; [continuedIn]: the
/// newest chat started from it; [fileId] / [noteId]: where the document is
/// (a file of the project, or a note in Notes).
@immutable
class Handoff {
  const Handoff({
    required this.id,
    required this.conversationId,
    required this.status,
    this.projectId,
    this.depth = HandoffDepth.detailed,
    this.mode = HandoffMode.fresh,
    this.language = '',
    this.step = 0,
    this.steps = 0,
    this.parts,
    this.transcriptTokens,
    this.chars,
    this.check,
    this.fixed,
    this.redacted = 0,
    this.restored = 0,
    this.proposals,
    this.fileId,
    this.noteId,
    this.previousId,
    this.continuedIn,
    this.decisionFrom,
    this.decisionTo,
    this.openFrom,
    this.openTo,
    this.presets = const [],
    this.totalS,
    this.error,
    this.createdBy = '',
    this.createdAt,
    this.startedAt,
    this.finishedAt,
    this.updatedAt,
  });

  factory Handoff.fromJson(Map<String, Object?> j) => Handoff(
    id: _str(j, 'id'),
    conversationId: _str(j, 'conversation_id'),
    projectId: _strOrNull(j, 'project_id'),
    status: HandoffStatus.of(j['status'] as String?),
    depth: HandoffDepth.of(j['depth'] as String?),
    mode: HandoffMode.of(j['mode'] as String?),
    language: _str(j, 'language'),
    step: _int(j, 'step'),
    steps: _int(j, 'steps'),
    parts: _intOrNull(j, 'parts'),
    transcriptTokens: _intOrNull(j, 'transcript_tokens'),
    chars: _intOrNull(j, 'chars'),
    check: switch (_objOrNull(j, 'check')) {
      final Map<String, Object?> m => HandoffCheck.fromJson(m),
      _ => null,
    },
    fixed: switch (_objOrNull(j, 'fixed')) {
      final Map<String, Object?> m => HandoffFixed.fromJson(m),
      _ => null,
    },
    redacted: _int(j, 'redacted'),
    restored: _int(j, 'restored'),
    proposals: switch (_objOrNull(j, 'proposals')) {
      final Map<String, Object?> m => HandoffProposals.fromJson(m),
      _ => null,
    },
    fileId: _strOrNull(j, 'file_id'),
    noteId: _strOrNull(j, 'note_id'),
    previousId: _strOrNull(j, 'previous_id'),
    continuedIn: _strOrNull(j, 'continued_in'),
    decisionFrom: _intOrNull(j, 'decision_from'),
    decisionTo: _intOrNull(j, 'decision_to'),
    openFrom: _intOrNull(j, 'open_from'),
    openTo: _intOrNull(j, 'open_to'),
    presets: _strings(j, 'presets'),
    totalS: _doubleOrNull(j, 'total_s'),
    error: _strOrNull(j, 'error'),
    createdBy: _str(j, 'created_by'),
    createdAt: _time(j['created_at']),
    startedAt: _time(j['started_at']),
    finishedAt: _time(j['finished_at']),
    updatedAt: _time(j['updated_at']),
  );

  final String id;
  final String conversationId;
  final String? projectId;
  final HandoffStatus status;
  final HandoffDepth depth;
  final HandoffMode mode;
  final String language;
  final int step;
  final int steps;

  /// In how many parts the chat was read (null until it is known).
  final int? parts;
  final int? transcriptTokens;
  final int? chars;
  final HandoffCheck? check;
  final HandoffFixed? fixed;

  /// Secrets hidden in the finished text.
  final int redacted;

  /// Open items of the previous handoff that were put back.
  final int restored;

  /// Null without a project, or when it was asked not to propose.
  final HandoffProposals? proposals;
  final String? fileId;
  final String? noteId;
  final String? previousId;
  final String? continuedIn;
  final int? decisionFrom;
  final int? decisionTo;
  final int? openFrom;
  final int? openTo;

  /// The presets that wrote it.
  final List<String> presets;
  final double? totalS;
  final String? error;
  final String createdBy;
  final DateTime? createdAt;
  final DateTime? startedAt;
  final DateTime? finishedAt;
  final DateTime? updatedAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'conversation_id': conversationId,
    'project_id': projectId,
    'status': status.wire,
    'depth': depth.wire,
    'mode': mode.wire,
    'language': language,
    'step': step,
    'steps': steps,
    'parts': parts,
    'transcript_tokens': transcriptTokens,
    'chars': chars,
    'check': check?.toJson(),
    'fixed': fixed?.toJson(),
    'redacted': redacted,
    'restored': restored,
    'proposals': proposals?.toJson(),
    'file_id': fileId,
    'note_id': noteId,
    'previous_id': previousId,
    'continued_in': continuedIn,
    'decision_from': decisionFrom,
    'decision_to': decisionTo,
    'open_from': openFrom,
    'open_to': openTo,
    'presets': presets,
    'total_s': totalS,
    'error': error,
    'created_by': createdBy,
    'created_at': _iso(createdAt),
    'started_at': _iso(startedAt),
    'finished_at': _iso(finishedAt),
    'updated_at': _iso(updatedAt),
  };

  @override
  bool operator ==(Object other) =>
      other is Handoff &&
      other.id == id &&
      other.status == status &&
      other.step == step &&
      other.steps == steps &&
      other.continuedIn == continuedIn &&
      other.fileId == fileId &&
      other.noteId == noteId &&
      other.error == error &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(id, status, step, steps, updatedAt);

  @override
  String toString() => 'Handoff($id, ${status.wire} $step/$steps)';
}

/// `handoffs`: a chat's or a project's handoffs, newest first.
@immutable
class HandoffList {
  const HandoffList({this.handoffs = const [], this.updatedAt});

  factory HandoffList.fromJson(Map<String, Object?> j) => HandoffList(
    handoffs: [for (final h in _list(j, 'data')) Handoff.fromJson(h)],
    updatedAt: _time(j['updated_at']),
  );

  final List<Handoff> handoffs;
  final DateTime? updatedAt;

  Map<String, Object?> toJson() => {
    'data': [for (final h in handoffs) h.toJson()],
    'updated_at': _iso(updatedAt),
  };
}

/// `handoff_issue`: a finding of the machine check. [kind]: `identifier`
/// (not in the chat; [closest] is the nearest one that is),
/// `path_unverified`, `section_missing`, `open_restored`, …
@immutable
class HandoffIssue {
  const HandoffIssue({required this.kind, this.value = '', this.closest});

  factory HandoffIssue.fromJson(Map<String, Object?> j) => HandoffIssue(
    kind: _str(j, 'kind'),
    value: _str(j, 'value'),
    closest: _strOrNull(j, 'closest'),
  );

  final String kind;
  final String value;
  final String? closest;

  Map<String, Object?> toJson() => {
    'kind': kind,
    'value': value,
    'closest': closest,
  };
}

/// `handoff_time`: one model call of a handoff ([step]: `map 1`, `write`,
/// `fix`).
@immutable
class HandoffTime {
  const HandoffTime({
    required this.step,
    this.s = 0,
    this.preset,
    this.promptTokens,
    this.completionTokens,
  });

  factory HandoffTime.fromJson(Map<String, Object?> j) => HandoffTime(
    step: _str(j, 'step'),
    s: _doubleOrNull(j, 's') ?? 0,
    preset: _strOrNull(j, 'preset'),
    promptTokens: _intOrNull(j, 'prompt_tokens'),
    completionTokens: _intOrNull(j, 'completion_tokens'),
  );

  final String step;
  final double s;
  final String? preset;
  final int? promptTokens;
  final int? completionTokens;

  Map<String, Object?> toJson() => {
    'step': step,
    's': s,
    'preset': preset,
    'prompt_tokens': promptTokens,
    'completion_tokens': completionTokens,
  };
}

/// `handoff_detail`: a handoff with its text (Markdown), the machine facts,
/// the check's findings and the calls' times.
@immutable
class HandoffDetail {
  const HandoffDetail({
    required this.handoff,
    this.text,
    this.facts,
    this.issues = const [],
    this.times = const [],
  });

  factory HandoffDetail.fromJson(Map<String, Object?> j) => HandoffDetail(
    handoff: Handoff.fromJson(_objOrNull(j, 'handoff') ?? const {}),
    text: _strOrNull(j, 'text'),
    facts: _strOrNull(j, 'facts'),
    issues: [for (final i in _list(j, 'issues')) HandoffIssue.fromJson(i)],
    times: [for (final t in _list(j, 'times')) HandoffTime.fromJson(t)],
  );

  final Handoff handoff;
  final String? text;
  final String? facts;
  final List<HandoffIssue> issues;
  final List<HandoffTime> times;

  Map<String, Object?> toJson() => {
    'handoff': handoff.toJson(),
    'text': text,
    'facts': facts,
    'issues': [for (final i in issues) i.toJson()],
    'times': [for (final t in times) t.toJson()],
  };
}

/// `handoff_in`: what a request for a handoff may say; only what is set
/// goes in [body] (without a mode the server picks it).
@immutable
class HandoffIn {
  const HandoffIn({this.depth, this.mode, this.language, this.memory});

  factory HandoffIn.fromJson(Map<String, Object?> j) => HandoffIn(
    depth: j['depth'] is String ? HandoffDepth.of(j['depth'] as String?) : null,
    mode: j['mode'] is String ? HandoffMode.of(j['mode'] as String?) : null,
    language: _strOrNull(j, 'language'),
    memory: j['memory'] as bool?,
  );

  final HandoffDepth? depth;
  final HandoffMode? mode;
  final String? language;

  /// False: a project chat's handoff proposes nothing for the memory.
  final bool? memory;

  Map<String, Object?> toJson() => {
    'depth': depth?.wire,
    'mode': mode?.wire,
    'language': language,
    'memory': memory,
  };

  Map<String, Object?> body() => {
    for (final e in toJson().entries)
      if (e.value != null) e.key: e.value,
  };
}

/// `handoff_writer`: a preset as a handoff's writer. [recommended]: it
/// writes good handoffs; [parts]: in how many parts it would read the chat;
/// [estS] seconds as a rule and [estMaxS] with the fix round; [measured]:
/// the time comes from that preset's past handoffs.
@immutable
class HandoffWriter {
  const HandoffWriter({
    required this.preset,
    this.model = '',
    this.active = false,
    this.usable = true,
    this.recommended = true,
    this.ctx = 0,
    this.parts = 1,
    this.estS = 0,
    this.estMaxS = 0,
    this.measured = false,
  });

  factory HandoffWriter.fromJson(Map<String, Object?> j) => HandoffWriter(
    preset: _str(j, 'preset'),
    model: _str(j, 'model'),
    active: _bool(j, 'active'),
    usable: _bool(j, 'usable'),
    recommended: _bool(j, 'recommended'),
    ctx: _int(j, 'ctx'),
    parts: _int(j, 'parts'),
    estS: _int(j, 'est_s'),
    estMaxS: _int(j, 'est_max_s'),
    measured: _bool(j, 'measured'),
  );

  final String preset;
  final String model;
  final bool active;
  final bool usable;
  final bool recommended;
  final int ctx;
  final int parts;
  final int estS;
  final int estMaxS;
  final bool measured;

  Map<String, Object?> toJson() => {
    'preset': preset,
    'model': model,
    'active': active,
    'usable': usable,
    'recommended': recommended,
    'ctx': ctx,
    'parts': parts,
    'est_s': estS,
    'est_max_s': estMaxS,
    'measured': measured,
  };
}

/// `handoff_plan`: what a handoff of a chat would be now. [mode]: what a
/// request without one would get; [previousId]: what it would replace;
/// [running]: an open handoff of the chat; [suggest]: a recommended preset
/// when the loaded one is not.
@immutable
class HandoffPlan {
  const HandoffPlan({
    required this.conversationId,
    this.projectId,
    this.depth = HandoffDepth.detailed,
    this.mode = HandoffMode.fresh,
    this.previousId,
    this.running,
    this.tokens = 0,
    this.loaded,
    this.suggest,
    this.writers = const [],
  });

  factory HandoffPlan.fromJson(Map<String, Object?> j) => HandoffPlan(
    conversationId: _str(j, 'conversation_id'),
    projectId: _strOrNull(j, 'project_id'),
    depth: HandoffDepth.of(j['depth'] as String?),
    mode: HandoffMode.of(j['mode'] as String?),
    previousId: _strOrNull(j, 'previous_id'),
    running: _strOrNull(j, 'running'),
    tokens: _int(j, 'tokens'),
    loaded: _strOrNull(j, 'loaded'),
    suggest: _strOrNull(j, 'suggest'),
    writers: [for (final w in _list(j, 'writers')) HandoffWriter.fromJson(w)],
  );

  final String conversationId;
  final String? projectId;
  final HandoffDepth depth;
  final HandoffMode mode;
  final String? previousId;
  final String? running;
  final int tokens;
  final String? loaded;
  final String? suggest;
  final List<HandoffWriter> writers;

  Map<String, Object?> toJson() => {
    'conversation_id': conversationId,
    'project_id': projectId,
    'depth': depth.wire,
    'mode': mode.wire,
    'previous_id': previousId,
    'running': running,
    'tokens': tokens,
    'loaded': loaded,
    'suggest': suggest,
    'writers': [for (final w in writers) w.toJson()],
  };
}

/// `handoff_template`: the prompts for a client that writes a handoff
/// itself (a General chat's, on the phone). [user] is the user message's
/// layout with `{project}`, `{previous}`, `{facts}`, `{tag}`, `{source}`;
/// [map] the notes prompt of a long chat's parts with `{i}` and `{n}`.
@immutable
class HandoffTemplate {
  const HandoffTemplate({
    required this.version,
    required this.system,
    required this.user,
    this.depth = HandoffDepth.detailed,
    this.mode = HandoffMode.fresh,
    this.language = '',
    this.map = '',
    this.fix = '',
    this.sections = const [],
    this.maxTokens = 0,
    this.mapMaxTokens = 0,
    this.partTokens = 0,
    this.charsPerToken = 2.4,
    this.restoredMark = '',
  });

  factory HandoffTemplate.fromJson(Map<String, Object?> j) => HandoffTemplate(
    version: _str(j, 'version'),
    depth: HandoffDepth.of(j['depth'] as String?),
    mode: HandoffMode.of(j['mode'] as String?),
    language: _str(j, 'language'),
    system: _str(j, 'system'),
    user: _str(j, 'user'),
    map: _str(j, 'map'),
    fix: _str(j, 'fix'),
    sections: _strings(j, 'sections'),
    maxTokens: _int(j, 'max_tokens'),
    mapMaxTokens: _int(j, 'map_max_tokens'),
    partTokens: _int(j, 'part_tokens'),
    charsPerToken: _doubleOrNull(j, 'chars_per_token') ?? 2.4,
    restoredMark: _str(j, 'restored_mark'),
  );

  final String version;
  final HandoffDepth depth;
  final HandoffMode mode;
  final String language;
  final String system;
  final String user;
  final String map;
  final String fix;
  final List<String> sections;
  final int maxTokens;
  final int mapMaxTokens;
  final int partTokens;
  final double charsPerToken;
  final String restoredMark;

  Map<String, Object?> toJson() => {
    'version': version,
    'depth': depth.wire,
    'mode': mode.wire,
    'language': language,
    'system': system,
    'user': user,
    'map': map,
    'fix': fix,
    'sections': sections,
    'max_tokens': maxTokens,
    'map_max_tokens': mapMaxTokens,
    'part_tokens': partTokens,
    'chars_per_token': charsPerToken,
    'restored_mark': restoredMark,
  };
}
