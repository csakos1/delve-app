import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models/models.dart';
import '../api/protocol.dart' show kTimelineRevision;
import '../sync/sync_providers.dart';
import 'session.dart';

/// How many rows the Timeline page asks for at a time.
const int kTimelinePage = 50;

/// How long a warning or an alert of the timeline keeps its word and colour
/// on the Machine card's Timeline row (N702) – unless it is an alert's row.
const Duration kTimelineStatusFor = Duration(hours: 24);

/// Whether [e]'s severity still speaks on the Machine card's Timeline row
/// (N702): an alert's row (`alert_firing`, C3) while that alert fires –
/// [firing] holds the ids firing now, null when they are not known – and
/// any other warning or alert for [kTimelineStatusFor]. An ordinary row
/// never does.
bool timelineRowSpeaks(TimelineEvent e, DateTime now, Set<int>? firing) {
  if (e.severity == TimelineSeverity.info) return false;
  if (e.kind == 'alert_firing' && firing != null) {
    return firing.contains(e.alert?.alertId);
  }
  return now.difference(e.at) < kTimelineStatusFor;
}

/// The server has the timeline (API 27, [kTimelineRevision]); false until
/// it has answered once. Without it the app shows nothing of it.
final timelineSupportedProvider = Provider<bool>((ref) {
  final revision = ref.watch(
    sessionProvider.select(
      (s) => s is SessionPaired ? s.meta?.apiRevision : null,
    ),
  );
  return revision != null && revision >= kTimelineRevision;
});

/// What the Timeline page shows (C2): the rows read so far, newest first.
/// Kept in memory only – the server has the list.
@immutable
class TimelineView {
  const TimelineView({
    this.events = const [],
    this.more = false,
    this.loaded = false,
    this.loadingMore = false,
    this.category,
    this.error,
  });

  final List<TimelineEvent> events;

  /// Older rows follow the last one of [events].
  final bool more;

  /// The server answered at least once for [category].
  final bool loaded;
  final bool loadingMore;

  /// Only the rows of this category (null: all).
  final TimelineCategory? category;

  /// The last load failed (what was read before may still be shown).
  final Object? error;

  TimelineView copyWith({
    List<TimelineEvent>? events,
    bool? more,
    bool? loaded,
    bool? loadingMore,
    Object? error,
    bool clearError = false,
  }) => TimelineView(
    events: events ?? this.events,
    more: more ?? this.more,
    loaded: loaded ?? this.loaded,
    loadingMore: loadingMore ?? this.loadingMore,
    category: category,
    error: clearError ? null : (error ?? this.error),
  );
}

/// The rows of [fresh] (the first page as it is now) with the older ones of
/// [known] that it does not reach: a reload keeps the pages already read.
List<TimelineEvent> mergeTimeline(
  List<TimelineEvent> fresh,
  List<TimelineEvent> known,
) {
  if (fresh.isEmpty) return known;
  final ids = {for (final e in fresh) e.id};
  final last = fresh.last;
  return [
    ...fresh,
    for (final e in known)
      if (!ids.contains(e.id) &&
          (e.at.isBefore(last.at) ||
              (e.at.isAtSameMomentAs(last.at) && e.id < last.id)))
        e,
  ];
}

/// Loads the timeline over REST – the first page, then older ones on
/// demand – and reads the first page again on `timeline.updated`.
class TimelineController extends Notifier<TimelineView> {
  Timer? _soon;

  /// Answers of requests older than the last one are dropped.
  int _seq = 0;

  @override
  TimelineView build() {
    final supported = ref.watch(timelineSupportedProvider);
    ref.watch(apiProvider); // another server starts empty
    if (!supported) return const TimelineView();

    final engine = ref.watch(syncEngineProvider);
    if (engine != null) {
      final sub = engine.timelineUpdates.listen((_) => reloadSoon());
      ref.onDispose(() => unawaited(sub.cancel()));
    }
    ref.onDispose(() {
      _soon?.cancel();
      _soon = null;
    });
    unawaited(
      Future<void>.microtask(() async {
        if (ref.mounted) await _quiet();
      }),
    );
    return const TimelineView();
  }

  Future<void> _quiet() async {
    try {
      await refresh();
    } on Object {
      // kept in TimelineView.error
    }
  }

  /// Reads the first page again shortly (an event says only that rows were
  /// added).
  void reloadSoon() {
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 250), () {
      _soon = null;
      unawaited(_quiet());
    });
  }

  /// Reads the first page again and puts it before what was read of the
  /// older ones; a failure is kept in [TimelineView.error] and rethrown.
  Future<void> refresh() async {
    final api = ref.read(apiProvider);
    if (api == null || !ref.read(timelineSupportedProvider)) return;
    final n = ++_seq;
    final category = state.category;
    try {
      final page = await api.timeline(limit: kTimelinePage, category: category);
      if (!ref.mounted || n != _seq) return;
      final known = state.events;
      final merged = mergeTimeline(page.events, known);
      state = TimelineView(
        events: merged,
        // older pages already read: whether more follow them is known
        more: merged.length > page.events.length ? state.more : page.more,
        loaded: true,
        category: category,
      );
    } on Object catch (e) {
      if (ref.mounted && n == _seq) {
        state = state.copyWith(error: e, loadingMore: false);
      }
      rethrow;
    }
  }

  /// Shows only the rows of [category] (null: all of them), from the top.
  Future<void> select(TimelineCategory? category) async {
    if (category == state.category && state.loaded) return;
    ++_seq; // what is on its way belongs to the other list
    state = TimelineView(category: category);
    await _quiet();
  }

  /// Reads the page after the last row shown.
  Future<void> loadMore() async {
    final api = ref.read(apiProvider);
    final view = state;
    if (api == null || !view.more || view.loadingMore || view.events.isEmpty) {
      return;
    }
    final n = ++_seq;
    state = view.copyWith(loadingMore: true, clearError: true);
    try {
      final page = await api.timeline(
        limit: kTimelinePage,
        before: view.events.last.id,
        category: view.category,
      );
      if (!ref.mounted || n != _seq) return;
      final ids = {for (final e in view.events) e.id};
      state = TimelineView(
        events: [
          ...view.events,
          for (final e in page.events)
            if (!ids.contains(e.id)) e,
        ],
        more: page.more,
        loaded: true,
        category: view.category,
      );
    } on Object catch (e) {
      if (ref.mounted && n == _seq) {
        state = state.copyWith(error: e, loadingMore: false);
      }
      rethrow;
    }
  }
}

final timelineProvider = NotifierProvider<TimelineController, TimelineView>(
  TimelineController.new,
);

/// The newest row of the timeline, for the Machine card's last line (null:
/// nothing yet, or a server without it). Read on its own – the page's
/// filter does not reach it – and again on `timeline.updated`.
class TimelineLatestController extends Notifier<TimelineEvent?> {
  Timer? _soon;
  int _seq = 0;

  @override
  TimelineEvent? build() {
    final supported = ref.watch(timelineSupportedProvider);
    ref.watch(apiProvider);
    if (!supported) return null;

    final engine = ref.watch(syncEngineProvider);
    if (engine != null) {
      final sub = engine.timelineUpdates.listen((_) {
        _soon?.cancel();
        _soon = Timer(const Duration(milliseconds: 250), () {
          _soon = null;
          unawaited(refresh());
        });
      });
      ref.onDispose(() => unawaited(sub.cancel()));
    }
    ref.onDispose(() {
      _soon?.cancel();
      _soon = null;
    });
    unawaited(
      Future<void>.microtask(() async {
        if (ref.mounted) await refresh();
      }),
    );
    return null;
  }

  /// Reads it again; a failure leaves what was shown.
  Future<void> refresh() async {
    final api = ref.read(apiProvider);
    if (api == null || !ref.read(timelineSupportedProvider)) return;
    final n = ++_seq;
    try {
      final page = await api.timeline(limit: 1);
      if (ref.mounted && n == _seq && page.events.isNotEmpty) {
        state = page.events.first;
      }
    } on Object {
      // the card keeps its line
    }
  }
}

final timelineLatestProvider =
    NotifierProvider<TimelineLatestController, TimelineEvent?>(
      TimelineLatestController.new,
    );

/// One row with all of its detail (`GET /timeline/{id}`), read when its
/// sheet opens – a transaction's packages.
final timelineEventProvider = FutureProvider.autoDispose
    .family<TimelineEvent, int>((ref, id) async {
      final api = ref.watch(apiProvider);
      if (api == null) throw StateError('not paired');
      return api.timelineEvent(id);
    });
