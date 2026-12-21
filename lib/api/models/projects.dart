import 'package:flutter/foundation.dart';

import 'conversation.dart';

// Projects (PR1, API 36 – 38): the wire shapes of `/api/v1/projects…`. A
// project is a folder of chats that belong together, with a shared memory,
// shared files and an instruction. The server has them; the app keeps what
// it last read in memory only.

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

bool _bool(Map<String, Object?> j, String k) => j[k] == true;

List<Map<String, Object?>> _list(Map<String, Object?> j, String k) => [
  for (final e in (j[k] as List<Object?>?) ?? const <Object?>[])
    if (e is Map<String, Object?>) e,
];

Map<String, Object?> _obj(Map<String, Object?> j, String k) => switch (j[k]) {
  final Map<String, Object?> m => m,
  _ => const <String, Object?>{},
};

/// What a chat of a project is: the local agent's, a cloud model's, or –
/// later – a coding session.
enum ProjectChatKind {
  agent,
  general,
  code;

  String get wire => name;

  /// An unknown kind is the agent's.
  static ProjectChatKind of(String? wire) => switch (wire) {
    'general' => ProjectChatKind.general,
    'code' => ProjectChatKind.code,
    _ => ProjectChatKind.agent,
  };
}

/// `project`: a project with its counts. [memory] counts the accepted
/// entries, [proposals] those that wait for the user; [lastActiveAt] is its
/// newest chat's time (null without chats).
@immutable
class Project {
  const Project({
    required this.id,
    required this.name,
    this.description = '',
    this.icon,
    this.color,
    this.instructions = '',
    this.instructionsCloud = false,
    this.defaultKind = ProjectChatKind.agent,
    this.defaultPreset,
    this.defaultGeneralModel,
    this.localOnly = false,
    this.autoAcceptHandoffs = false,
    this.notesFolderId,
    this.machinePath,
    this.position = 0,
    this.archived = false,
    this.archivedAt,
    this.createdAt,
    this.updatedAt,
    this.chats = 0,
    this.memory = 0,
    this.proposals = 0,
    this.files = 0,
    this.bytes = 0,
    this.lastActiveAt,
  });

  factory Project.fromJson(Map<String, Object?> j) => Project(
    id: _str(j, 'id'),
    name: _str(j, 'name'),
    description: _str(j, 'description'),
    icon: _strOrNull(j, 'icon'),
    color: _strOrNull(j, 'color'),
    instructions: _str(j, 'instructions'),
    instructionsCloud: _bool(j, 'instructions_cloud'),
    defaultKind: ProjectChatKind.of(j['default_kind'] as String?),
    defaultPreset: _strOrNull(j, 'default_preset'),
    defaultGeneralModel: _strOrNull(j, 'default_general_model'),
    localOnly: _bool(j, 'local_only'),
    autoAcceptHandoffs: _bool(j, 'auto_accept_handoffs'),
    notesFolderId: _strOrNull(j, 'notes_folder_id'),
    machinePath: _strOrNull(j, 'machine_path'),
    position: _int(j, 'position'),
    archived: _bool(j, 'archived'),
    archivedAt: _time(j['archived_at']),
    createdAt: _time(j['created_at']),
    updatedAt: _time(j['updated_at']),
    chats: _int(j, 'chats'),
    memory: _int(j, 'memory'),
    proposals: _int(j, 'proposals'),
    files: _int(j, 'files'),
    bytes: _int(j, 'bytes'),
    lastActiveAt: _time(j['last_active_at']),
  );

  final String id;
  final String name;
  final String description;
  final String? icon;
  final String? color;

  /// The project's instruction (a project-level system prompt).
  final String instructions;

  /// The instruction may go to a cloud chat of the project.
  final bool instructionsCloud;
  final ProjectChatKind defaultKind;
  final String? defaultPreset;
  final String? defaultGeneralModel;

  /// No cloud chat can start in it.
  final bool localOnly;
  final bool autoAcceptHandoffs;
  final String? notesFolderId;
  final String? machinePath;
  final int position;
  final bool archived;
  final DateTime? archivedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int chats;
  final int memory;
  final int proposals;
  final int files;
  final int bytes;
  final DateTime? lastActiveAt;

  /// When something last happened in it: its newest chat, else its own
  /// change, else its making.
  DateTime? get activeAt => lastActiveAt ?? updatedAt ?? createdAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'icon': icon,
    'color': color,
    'instructions': instructions,
    'instructions_cloud': instructionsCloud,
    'default_kind': defaultKind.wire,
    'default_preset': defaultPreset,
    'default_general_model': defaultGeneralModel,
    'local_only': localOnly,
    'auto_accept_handoffs': autoAcceptHandoffs,
    'notes_folder_id': notesFolderId,
    'machine_path': machinePath,
    'position': position,
    'archived': archived,
    'archived_at': _iso(archivedAt),
    'created_at': _iso(createdAt),
    'updated_at': _iso(updatedAt),
    'chats': chats,
    'memory': memory,
    'proposals': proposals,
    'files': files,
    'bytes': bytes,
    'last_active_at': _iso(lastActiveAt),
  };

  @override
  bool operator ==(Object other) =>
      other is Project &&
      other.id == id &&
      other.name == name &&
      other.description == description &&
      other.icon == icon &&
      other.color == color &&
      other.instructions == instructions &&
      other.instructionsCloud == instructionsCloud &&
      other.defaultKind == defaultKind &&
      other.defaultPreset == defaultPreset &&
      other.defaultGeneralModel == defaultGeneralModel &&
      other.localOnly == localOnly &&
      other.autoAcceptHandoffs == autoAcceptHandoffs &&
      other.notesFolderId == notesFolderId &&
      other.machinePath == machinePath &&
      other.position == position &&
      other.archived == archived &&
      other.updatedAt == updatedAt &&
      other.chats == chats &&
      other.memory == memory &&
      other.proposals == proposals &&
      other.files == files &&
      other.bytes == bytes &&
      other.lastActiveAt == lastActiveAt;

  @override
  int get hashCode => Object.hash(id, name, updatedAt, chats, proposals);

  @override
  String toString() => 'Project($id, $name)';
}

/// `projects`: the projects in their order (`GET /projects`).
@immutable
class ProjectList {
  const ProjectList({this.projects = const [], this.updatedAt});

  factory ProjectList.fromJson(Map<String, Object?> j) => ProjectList(
    projects: [for (final p in _list(j, 'data')) Project.fromJson(p)],
    updatedAt: _time(j['updated_at']),
  );

  final List<Project> projects;
  final DateTime? updatedAt;

  Map<String, Object?> toJson() => {
    'data': [for (final p in projects) p.toJson()],
    'updated_at': _iso(updatedAt),
  };
}

/// `project_in`: what a new project or a change of one carries. Only what
/// is set goes in [body]; a name in [clear] goes as `null` (it clears icon,
/// color, default_preset, default_general_model, notes_folder_id or
/// machine_path).
@immutable
class ProjectIn {
  const ProjectIn({
    this.id,
    this.name,
    this.description,
    this.icon,
    this.color,
    this.instructions,
    this.instructionsCloud,
    this.defaultKind,
    this.defaultPreset,
    this.defaultGeneralModel,
    this.localOnly,
    this.autoAcceptHandoffs,
    this.notesFolderId,
    this.machinePath,
    this.position,
    this.archived,
    this.clear = const {},
  });

  factory ProjectIn.fromJson(Map<String, Object?> j) => ProjectIn(
    id: _strOrNull(j, 'id'),
    name: _strOrNull(j, 'name'),
    description: _strOrNull(j, 'description'),
    icon: _strOrNull(j, 'icon'),
    color: _strOrNull(j, 'color'),
    instructions: _strOrNull(j, 'instructions'),
    instructionsCloud: j['instructions_cloud'] as bool?,
    defaultKind: j['default_kind'] is String
        ? ProjectChatKind.of(j['default_kind'] as String?)
        : null,
    defaultPreset: _strOrNull(j, 'default_preset'),
    defaultGeneralModel: _strOrNull(j, 'default_general_model'),
    localOnly: j['local_only'] as bool?,
    autoAcceptHandoffs: j['auto_accept_handoffs'] as bool?,
    notesFolderId: _strOrNull(j, 'notes_folder_id'),
    machinePath: _strOrNull(j, 'machine_path'),
    position: _intOrNull(j, 'position'),
    archived: j['archived'] as bool?,
  );

  /// The client's id for a new project, so that a second try is harmless.
  final String? id;
  final String? name;
  final String? description;
  final String? icon;
  final String? color;
  final String? instructions;
  final bool? instructionsCloud;
  final ProjectChatKind? defaultKind;
  final String? defaultPreset;
  final String? defaultGeneralModel;
  final bool? localOnly;
  final bool? autoAcceptHandoffs;
  final String? notesFolderId;
  final String? machinePath;
  final int? position;
  final bool? archived;

  /// Wire names to send as `null`.
  final Set<String> clear;

  /// Every key of the shape (the contract's view).
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'icon': icon,
    'color': color,
    'instructions': instructions,
    'instructions_cloud': instructionsCloud,
    'default_kind': defaultKind?.wire,
    'default_preset': defaultPreset,
    'default_general_model': defaultGeneralModel,
    'local_only': localOnly,
    'auto_accept_handoffs': autoAcceptHandoffs,
    'notes_folder_id': notesFolderId,
    'machine_path': machinePath,
    'position': position,
    'archived': archived,
  };

  /// What goes to the server: the set fields, and [clear]'s as `null`.
  Map<String, Object?> body() => {
    for (final e in toJson().entries)
      if (e.value != null) e.key: e.value,
    for (final k in clear) k: null,
  };
}

/// `project_deleted`: the project is gone; [chats] chats are now without one.
@immutable
class ProjectDeleted {
  const ProjectDeleted({this.deleted = true, this.chats = 0});

  factory ProjectDeleted.fromJson(Map<String, Object?> j) =>
      ProjectDeleted(deleted: _bool(j, 'deleted'), chats: _int(j, 'chats'));

  final bool deleted;
  final int chats;

  Map<String, Object?> toJson() => {'deleted': deleted, 'chats': chats};
}

/// What a memory entry is.
enum MemoryKind {
  fact,
  decision,
  open,
  preference,
  todo;

  String get wire => name;

  /// An unknown kind is a fact.
  static MemoryKind of(String? wire) => MemoryKind.values.firstWhere(
    (k) => k.name == wire,
    orElse: () => MemoryKind.fact,
  );
}

/// Where a memory entry stands: a proposal waits for the user; an accepted
/// decision or open item can be closed, and reopened.
enum MemoryState {
  proposed,
  accepted,
  rejected,
  closed;

  String get wire => name;

  /// An unknown state is a proposal (nothing is taken as accepted unasked).
  static MemoryState of(String? wire) => MemoryState.values.firstWhere(
    (s) => s.name == wire,
    orElse: () => MemoryState.proposed,
  );
}

/// `project_memory`: an entry of a project's memory. [no] is its number in
/// the project (`#12`); [source]: `user`, `agent`, `handoff` or `digest`;
/// [closesId] / [closesNo]: a proposal to close that entry.
@immutable
class ProjectMemory {
  const ProjectMemory({
    required this.id,
    required this.projectId,
    required this.no,
    required this.kind,
    required this.text,
    required this.state,
    this.closedNote,
    this.closesId,
    this.closesNo,
    this.cloud = false,
    this.source = 'user',
    this.conversationId,
    this.by = '',
    this.createdAt,
    this.updatedAt,
    this.decidedAt,
    this.closedAt,
  });

  factory ProjectMemory.fromJson(Map<String, Object?> j) => ProjectMemory(
    id: _str(j, 'id'),
    projectId: _str(j, 'project_id'),
    no: _int(j, 'no'),
    kind: MemoryKind.of(j['kind'] as String?),
    text: _str(j, 'text'),
    state: MemoryState.of(j['state'] as String?),
    closedNote: _strOrNull(j, 'closed_note'),
    closesId: _strOrNull(j, 'closes_id'),
    closesNo: _intOrNull(j, 'closes_no'),
    cloud: _bool(j, 'cloud'),
    source: _str(j, 'source'),
    conversationId: _strOrNull(j, 'conversation_id'),
    by: _str(j, 'by'),
    createdAt: _time(j['created_at']),
    updatedAt: _time(j['updated_at']),
    decidedAt: _time(j['decided_at']),
    closedAt: _time(j['closed_at']),
  );

  final String id;
  final String projectId;
  final int no;
  final MemoryKind kind;
  final String text;
  final MemoryState state;
  final String? closedNote;
  final String? closesId;
  final int? closesNo;

  /// Goes to the project's cloud chats.
  final bool cloud;
  final String source;
  final String? conversationId;
  final String by;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? decidedAt;
  final DateTime? closedAt;

  /// It once a proposal to close it was accepted ([note]: its text).
  ProjectMemory closedBy(String note, DateTime? at) => ProjectMemory(
    id: id,
    projectId: projectId,
    no: no,
    kind: kind,
    text: text,
    state: MemoryState.closed,
    closedNote: note,
    cloud: cloud,
    source: source,
    conversationId: conversationId,
    by: by,
    createdAt: createdAt,
    updatedAt: at ?? updatedAt,
    decidedAt: decidedAt,
    closedAt: at,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'project_id': projectId,
    'no': no,
    'kind': kind.wire,
    'text': text,
    'state': state.wire,
    'closed_note': closedNote,
    'closes_id': closesId,
    'closes_no': closesNo,
    'cloud': cloud,
    'source': source,
    'conversation_id': conversationId,
    'by': by,
    'created_at': _iso(createdAt),
    'updated_at': _iso(updatedAt),
    'decided_at': _iso(decidedAt),
    'closed_at': _iso(closedAt),
  };

  @override
  bool operator ==(Object other) =>
      other is ProjectMemory &&
      other.id == id &&
      other.no == no &&
      other.kind == kind &&
      other.text == text &&
      other.state == state &&
      other.closedNote == closedNote &&
      other.closesId == closesId &&
      other.cloud == cloud &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(id, state, text, updatedAt);
}

/// `project_memory_in`: a new entry – the user's own ([state] accepted) or a
/// proposal.
@immutable
class ProjectMemoryIn {
  const ProjectMemoryIn({
    required this.kind,
    required this.text,
    this.cloud = false,
    this.state = MemoryState.accepted,
    this.conversationId,
    this.closesId,
  });

  factory ProjectMemoryIn.fromJson(Map<String, Object?> j) => ProjectMemoryIn(
    kind: MemoryKind.of(j['kind'] as String?),
    text: _str(j, 'text'),
    cloud: _bool(j, 'cloud'),
    state: MemoryState.of(j['state'] as String?),
    conversationId: _strOrNull(j, 'conversation_id'),
    closesId: _strOrNull(j, 'closes_id'),
  );

  final MemoryKind kind;
  final String text;
  final bool cloud;
  final MemoryState state;
  final String? conversationId;
  final String? closesId;

  Map<String, Object?> toJson() => {
    'kind': kind.wire,
    'text': text,
    'cloud': cloud,
    'state': state.wire,
    'conversation_id': conversationId,
    'closes_id': closesId,
  };
}

/// `project_memory_patch`: a change of an entry; only what is set goes in
/// [body]. [state] moves it (accept, reject, close with [closedNote],
/// reopen).
@immutable
class ProjectMemoryPatch {
  const ProjectMemoryPatch({
    this.text,
    this.kind,
    this.cloud,
    this.state,
    this.closedNote,
  });

  factory ProjectMemoryPatch.fromJson(Map<String, Object?> j) =>
      ProjectMemoryPatch(
        text: _strOrNull(j, 'text'),
        kind: j['kind'] is String ? MemoryKind.of(j['kind'] as String?) : null,
        cloud: j['cloud'] as bool?,
        state: j['state'] is String
            ? MemoryState.of(j['state'] as String?)
            : null,
        closedNote: _strOrNull(j, 'closed_note'),
      );

  final String? text;
  final MemoryKind? kind;
  final bool? cloud;
  final MemoryState? state;
  final String? closedNote;

  Map<String, Object?> toJson() => {
    'text': text,
    'kind': kind?.wire,
    'cloud': cloud,
    'state': state?.wire,
    'closed_note': closedNote,
  };

  Map<String, Object?> body() => {
    for (final e in toJson().entries)
      if (e.value != null) e.key: e.value,
  };
}

/// `project_file`: a file of a project – an upload, or a link to a path on
/// the computer ([linkPath]; [available] false until its copy has come).
/// [textState]: `none`, `pending`, `ok`, `failed` or `unsupported`;
/// [superseded]: a handoff that a newer one replaced.
@immutable
class ProjectFile {
  const ProjectFile({
    required this.id,
    required this.projectId,
    required this.name,
    this.source = 'upload',
    this.linkPath,
    this.available = true,
    this.mime = '',
    this.sizeBytes = 0,
    this.sha256,
    this.textState = 'none',
    this.textChars,
    this.summary,
    this.cloud = false,
    this.always = false,
    this.superseded = false,
    this.snapshotAt,
    this.by = '',
    this.createdAt,
    this.updatedAt,
  });

  factory ProjectFile.fromJson(Map<String, Object?> j) => ProjectFile(
    id: _str(j, 'id'),
    projectId: _str(j, 'project_id'),
    name: _str(j, 'name'),
    source: _str(j, 'source'),
    linkPath: _strOrNull(j, 'link_path'),
    available: _bool(j, 'available'),
    mime: _str(j, 'mime'),
    sizeBytes: _int(j, 'size_bytes'),
    sha256: _strOrNull(j, 'sha256'),
    textState: _str(j, 'text_state'),
    textChars: _intOrNull(j, 'text_chars'),
    summary: _strOrNull(j, 'summary'),
    cloud: _bool(j, 'cloud'),
    always: _bool(j, 'always'),
    superseded: _bool(j, 'superseded'),
    snapshotAt: _time(j['snapshot_at']),
    by: _str(j, 'by'),
    createdAt: _time(j['created_at']),
    updatedAt: _time(j['updated_at']),
  );

  final String id;
  final String projectId;
  final String name;
  final String source;
  final String? linkPath;
  final bool available;
  final String mime;
  final int sizeBytes;
  final String? sha256;
  final String textState;
  final int? textChars;
  final String? summary;
  final bool cloud;

  /// Its text is in every chat of the project.
  final bool always;
  final bool superseded;
  final DateTime? snapshotAt;
  final String by;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isLink => source == 'link';

  Map<String, Object?> toJson() => {
    'id': id,
    'project_id': projectId,
    'name': name,
    'source': source,
    'link_path': linkPath,
    'available': available,
    'mime': mime,
    'size_bytes': sizeBytes,
    'sha256': sha256,
    'text_state': textState,
    'text_chars': textChars,
    'summary': summary,
    'cloud': cloud,
    'always': always,
    'superseded': superseded,
    'snapshot_at': _iso(snapshotAt),
    'by': by,
    'created_at': _iso(createdAt),
    'updated_at': _iso(updatedAt),
  };

  @override
  bool operator ==(Object other) =>
      other is ProjectFile &&
      other.id == id &&
      other.name == name &&
      other.available == available &&
      other.sizeBytes == sizeBytes &&
      other.textState == textState &&
      other.summary == summary &&
      other.cloud == cloud &&
      other.always == always &&
      other.superseded == superseded &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(id, name, updatedAt, sizeBytes);
}

/// `project_link_in`: a link to a path on the computer.
@immutable
class ProjectLinkIn {
  const ProjectLinkIn({
    required this.path,
    this.name,
    this.cloud = false,
    this.always = false,
  });

  factory ProjectLinkIn.fromJson(Map<String, Object?> j) => ProjectLinkIn(
    path: _str(j, 'path'),
    name: _strOrNull(j, 'name'),
    cloud: _bool(j, 'cloud'),
    always: _bool(j, 'always'),
  );

  final String path;
  final String? name;
  final bool cloud;
  final bool always;

  Map<String, Object?> toJson() => {
    'path': path,
    'name': name,
    'cloud': cloud,
    'always': always,
  };
}

/// `project_file_patch`: a change of a file; only what is set goes in
/// [body].
@immutable
class ProjectFilePatch {
  const ProjectFilePatch({
    this.name,
    this.cloud,
    this.always,
    this.superseded,
    this.summary,
    this.linkPath,
  });

  factory ProjectFilePatch.fromJson(Map<String, Object?> j) => ProjectFilePatch(
    name: _strOrNull(j, 'name'),
    cloud: j['cloud'] as bool?,
    always: j['always'] as bool?,
    superseded: j['superseded'] as bool?,
    summary: _strOrNull(j, 'summary'),
    linkPath: _strOrNull(j, 'link_path'),
  );

  final String? name;
  final bool? cloud;
  final bool? always;
  final bool? superseded;
  final String? summary;
  final String? linkPath;

  Map<String, Object?> toJson() => {
    'name': name,
    'cloud': cloud,
    'always': always,
    'superseded': superseded,
    'summary': summary,
    'link_path': linkPath,
  };

  Map<String, Object?> body() => {
    for (final e in toJson().entries)
      if (e.value != null) e.key: e.value,
  };
}

/// `project_file_text`: a stretch of a file's extracted text; [more]: text
/// follows it.
@immutable
class ProjectFileText {
  const ProjectFileText({
    required this.text,
    this.chars = 0,
    this.offset = 0,
    this.more = false,
  });

  factory ProjectFileText.fromJson(Map<String, Object?> j) => ProjectFileText(
    text: _str(j, 'text'),
    chars: _int(j, 'chars'),
    offset: _int(j, 'offset'),
    more: _bool(j, 'more'),
  );

  final String text;

  /// The whole text's length.
  final int chars;
  final int offset;
  final bool more;

  Map<String, Object?> toJson() => {
    'text': text,
    'chars': chars,
    'offset': offset,
    'more': more,
  };
}

/// `project_block_size`: how big the context is that every agent chat of
/// the project starts with. [tokens] is `chars / 2.4`; [memoryIn] entries
/// are in it and [memoryMore] were left to the memory file; [warn]: over
/// the budget, or memory left out.
@immutable
class ProjectBlockSize {
  const ProjectBlockSize({
    this.chars = 0,
    this.tokens = 0,
    this.memoryIn = 0,
    this.memoryMore = 0,
    this.memoryBudgetChars = 0,
    this.alwaysChars = 0,
    this.warn = false,
  });

  factory ProjectBlockSize.fromJson(Map<String, Object?> j) => ProjectBlockSize(
    chars: _int(j, 'chars'),
    tokens: _int(j, 'tokens'),
    memoryIn: _int(j, 'memory_in'),
    memoryMore: _int(j, 'memory_more'),
    memoryBudgetChars: _int(j, 'memory_budget_chars'),
    alwaysChars: _int(j, 'always_chars'),
    warn: _bool(j, 'warn'),
  );

  final int chars;
  final int tokens;
  final int memoryIn;
  final int memoryMore;
  final int memoryBudgetChars;
  final int alwaysChars;
  final bool warn;

  Map<String, Object?> toJson() => {
    'chars': chars,
    'tokens': tokens,
    'memory_in': memoryIn,
    'memory_more': memoryMore,
    'memory_budget_chars': memoryBudgetChars,
    'always_chars': alwaysChars,
    'warn': warn,
  };

  @override
  bool operator ==(Object other) =>
      other is ProjectBlockSize &&
      other.chars == chars &&
      other.tokens == tokens &&
      other.memoryIn == memoryIn &&
      other.memoryMore == memoryMore &&
      other.alwaysChars == alwaysChars &&
      other.warn == warn;

  @override
  int get hashCode => Object.hash(chars, tokens, memoryIn, memoryMore, warn);
}

/// `project_block`: the context itself ([block]) with its size.
@immutable
class ProjectBlock {
  const ProjectBlock({required this.block, required this.size});

  factory ProjectBlock.fromJson(Map<String, Object?> j) =>
      ProjectBlock(block: _str(j, 'block'), size: ProjectBlockSize.fromJson(j));

  final String block;
  final ProjectBlockSize size;

  Map<String, Object?> toJson() => {...size.toJson(), 'block': block};
}

/// `project_detail`: a project with its memory (every state, by number),
/// its files, its newest chats and its context's size.
@immutable
class ProjectDetail {
  const ProjectDetail({
    required this.project,
    this.memory = const [],
    this.files = const [],
    this.chats = const [],
    this.block = const ProjectBlockSize(),
  });

  factory ProjectDetail.fromJson(Map<String, Object?> j) => ProjectDetail(
    project: Project.fromJson(_obj(j, 'project')),
    memory: [for (final m in _list(j, 'memory')) ProjectMemory.fromJson(m)],
    files: [for (final f in _list(j, 'files')) ProjectFile.fromJson(f)],
    chats: [for (final c in _list(j, 'chats')) Conversation.fromJson(c)],
    block: ProjectBlockSize.fromJson(_obj(j, 'block')),
  );

  final Project project;
  final List<ProjectMemory> memory;
  final List<ProjectFile> files;
  final List<Conversation> chats;
  final ProjectBlockSize block;

  ProjectDetail copyWith({Project? project, List<ProjectMemory>? memory}) =>
      ProjectDetail(
        project: project ?? this.project,
        memory: memory ?? this.memory,
        files: files,
        chats: chats,
        block: block,
      );

  Map<String, Object?> toJson() => {
    'project': project.toJson(),
    'memory': [for (final m in memory) m.toJson()],
    'files': [for (final f in files) f.toJson()],
    'chats': [for (final c in chats) c.toJson()],
    'block': block.toJson(),
  };
}

/// `project_context_memory`: an entry as a cloud chat gets it.
@immutable
class ProjectContextMemory {
  const ProjectContextMemory({
    required this.no,
    required this.kind,
    required this.text,
  });

  factory ProjectContextMemory.fromJson(Map<String, Object?> j) =>
      ProjectContextMemory(
        no: _int(j, 'no'),
        kind: MemoryKind.of(j['kind'] as String?),
        text: _str(j, 'text'),
      );

  final int no;
  final MemoryKind kind;
  final String text;

  Map<String, Object?> toJson() => {'no': no, 'kind': kind.wire, 'text': text};
}

/// `project_context_file`: a Cloud-marked file as a cloud chat gets it.
/// [kind]: `text`, `image` or `other`; [inline]: its text is in the
/// context's text.
@immutable
class ProjectContextFile {
  const ProjectContextFile({
    required this.id,
    required this.name,
    this.mime = '',
    this.kind = 'other',
    this.available = true,
    this.summary,
    this.inline = false,
  });

  factory ProjectContextFile.fromJson(Map<String, Object?> j) =>
      ProjectContextFile(
        id: _str(j, 'id'),
        name: _str(j, 'name'),
        mime: _str(j, 'mime'),
        kind: _str(j, 'kind'),
        available: _bool(j, 'available'),
        summary: _strOrNull(j, 'summary'),
        inline: _bool(j, 'inline'),
      );

  final String id;
  final String name;
  final String mime;
  final String kind;
  final bool available;
  final String? summary;
  final bool inline;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'mime': mime,
    'kind': kind,
    'available': available,
    'summary': summary,
    'inline': inline,
  };
}

/// `project_context`: what a cloud (General) chat of the project may send –
/// only the Cloud-marked parts. [text] is the system text; [revision] its
/// hash.
@immutable
class ProjectContext {
  const ProjectContext({
    required this.projectId,
    required this.name,
    this.instructions,
    this.memory = const [],
    this.files = const [],
    this.text = '',
    this.chars = 0,
    this.revision = '',
  });

  factory ProjectContext.fromJson(Map<String, Object?> j) => ProjectContext(
    projectId: _str(j, 'project_id'),
    name: _str(j, 'name'),
    instructions: _strOrNull(j, 'instructions'),
    memory: [
      for (final m in _list(j, 'memory')) ProjectContextMemory.fromJson(m),
    ],
    files: [for (final f in _list(j, 'files')) ProjectContextFile.fromJson(f)],
    text: _str(j, 'text'),
    chars: _int(j, 'chars'),
    revision: _str(j, 'revision'),
  );

  final String projectId;
  final String name;

  /// Null when the instruction is not marked for the cloud.
  final String? instructions;
  final List<ProjectContextMemory> memory;
  final List<ProjectContextFile> files;
  final String text;
  final int chars;
  final String revision;

  Map<String, Object?> toJson() => {
    'project_id': projectId,
    'name': name,
    'instructions': instructions,
    'memory': [for (final m in memory) m.toJson()],
    'files': [for (final f in files) f.toJson()],
    'text': text,
    'chars': chars,
    'revision': revision,
  };
}

/// `project_search_file`: a file whose text has the words, with the line.
@immutable
class ProjectSearchFile {
  const ProjectSearchFile({
    required this.fileId,
    required this.name,
    this.line = '',
  });

  factory ProjectSearchFile.fromJson(Map<String, Object?> j) =>
      ProjectSearchFile(
        fileId: _str(j, 'file_id'),
        name: _str(j, 'name'),
        line: _str(j, 'line'),
      );

  final String fileId;
  final String name;
  final String line;

  Map<String, Object?> toJson() => {
    'file_id': fileId,
    'name': name,
    'line': line,
  };
}

/// `project_search_chat`: a message of one of the project's chats that has
/// the words.
@immutable
class ProjectSearchChat {
  const ProjectSearchChat({
    required this.conversationId,
    this.title,
    this.messageId = 0,
    this.role = '',
    this.line = '',
    this.createdAt,
  });

  factory ProjectSearchChat.fromJson(Map<String, Object?> j) =>
      ProjectSearchChat(
        conversationId: _str(j, 'conversation_id'),
        title: _strOrNull(j, 'title'),
        messageId: _int(j, 'message_id'),
        role: _str(j, 'role'),
        line: _str(j, 'line'),
        createdAt: _time(j['created_at']),
      );

  final String conversationId;
  final String? title;
  final int messageId;
  final String role;
  final String line;
  final DateTime? createdAt;

  Map<String, Object?> toJson() => {
    'conversation_id': conversationId,
    'title': title,
    'message_id': messageId,
    'role': role,
    'line': line,
    'created_at': _iso(createdAt),
  };
}

/// `project_search`: what of a project has every word of [query].
@immutable
class ProjectSearch {
  const ProjectSearch({
    required this.query,
    this.memory = const [],
    this.files = const [],
    this.chats = const [],
  });

  factory ProjectSearch.fromJson(Map<String, Object?> j) => ProjectSearch(
    query: _str(j, 'query'),
    memory: [for (final m in _list(j, 'memory')) ProjectMemory.fromJson(m)],
    files: [for (final f in _list(j, 'files')) ProjectSearchFile.fromJson(f)],
    chats: [for (final c in _list(j, 'chats')) ProjectSearchChat.fromJson(c)],
  );

  final String query;
  final List<ProjectMemory> memory;
  final List<ProjectSearchFile> files;
  final List<ProjectSearchChat> chats;

  Map<String, Object?> toJson() => {
    'query': query,
    'memory': [for (final m in memory) m.toJson()],
    'files': [for (final f in files) f.toJson()],
    'chats': [for (final c in chats) c.toJson()],
  };
}
