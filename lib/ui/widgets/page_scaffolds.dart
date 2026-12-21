import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../app/layout.dart';
import '../../theme/delve_theme.dart';
import '../desktop/desktop_page.dart' show DesktopSubPage;

/// The title of the bottom bar's tabs (Chats, Files, Dashboard, More):
/// Jost 34 / 42 (headlineMedium is 28 / 36).
const double kPageTitleSize = 34;
const double kPageTitleLine = 42;

/// Top-level screen (inside the bottom-nav shell): a Jost headline instead of
/// an app bar. The header stays the page colour (status bar included); on
/// the phone a short fade under it ([UnderBarFade]) shows once the content
/// is scrolled under it – as under every bar of the app.
class TopLevelPage extends StatelessWidget {
  const TopLevelPage({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.bar,
    this.below,
    this.background,
    this.heading,
    this.large = false,
    this.fade = true,
  });

  final String title;

  /// Stands in for the title on the phone (Chats' search field, H2); the
  /// actions stay beside it.
  final Widget? heading;
  final Widget child;
  final List<Widget> actions;

  /// The header's colour (the desktop's list column); null: the page
  /// colour.
  final Color? background;

  /// Replaces the title and actions (Files' selection mode, 23d): on
  /// surface-2, the status bar included. On the phone it stands in the title
  /// row's place, at the title row's height (the row is still laid out,
  /// unseen), so nothing under the header moves as it comes and goes; its
  /// own padding should be the title row's (16 above, 8 below), so their
  /// buttons line up.
  final Widget? bar;

  /// What stays put under the title (Chats: the filter chips, the search
  /// field): part of the header, above the fade.
  final Widget? below;

  /// The bottom bar's own tabs (Chats, Files, Dashboard, More): the bigger
  /// title ([kPageTitleSize]); Terminal and the rest keep headlineMedium.
  final bool large;

  /// The fade at the top of [child] (phone). Off where something fixed
  /// stands at the top of the child (Files' path and places): such a page
  /// puts its own [UnderBarFade] around its list.
  final bool fade;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final desktop = DesktopLayout.of(context);
    Widget body = MediaQuery.removePadding(
      context: context,
      removeTop: true,
      child: child,
    );
    if (fade && !desktop) {
      body = UnderBarFade(
        whenScrolled: true,
        color: background ?? cs.surface,
        child: body,
      );
    }
    return SafeArea(
      top: false,
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedContainer(
            key: const Key('page.header'),
            duration: DelveTokens.short,
            curve: DelveTokens.shortCurve,
            color: bar != null ? cs.surfaceContainer : background ?? cs.surface,
            padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (desktop)
                  bar ??
                      // the desktop's 48 dp pane header (L2b)
                      Container(
                        key: const Key('page.header.bar'),
                        height: DelveDesktop.paneHeader,
                        padding: const EdgeInsets.only(left: 16, right: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Semantics(
                                header: true,
                                child: Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DelveDesktopText.paneTitle.copyWith(
                                    color: cs.onSurface,
                                  ),
                                ),
                              ),
                            ),
                            ...actions,
                          ],
                        ),
                      )
                else
                  // the bar over the title row, at its height: the title row
                  // stays laid out under it (unseen, out of the focus, the
                  // semantics and the finders), so the header keeps its
                  // height and nothing under it jumps when the bar comes or
                  // goes (Files' selection: 60 against 72 dp before); centred,
                  // as both rows have the same 16 / 8 padding, their buttons
                  // line up – with a bigger font too
                  IndexedStack(
                    index: bar == null ? 0 : 1,
                    alignment: AlignmentDirectional.centerStart,
                    clipBehavior: Clip.none,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          DelveTokens.space4,
                          DelveTokens.space4,
                          DelveTokens.space2,
                          DelveTokens.space2,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child:
                                  heading ??
                                  Semantics(
                                    header: true,
                                    child: Text(
                                      title,
                                      style: large
                                          ? context.text.headlineMedium!
                                                .copyWith(
                                                  fontSize: kPageTitleSize,
                                                  height:
                                                      kPageTitleLine /
                                                      kPageTitleSize,
                                                )
                                          : context.text.headlineMedium,
                                    ),
                                  ),
                            ),
                            ...actions,
                          ],
                        ),
                      ),
                      bar ?? const SizedBox.shrink(),
                    ],
                  ),
                ?below,
              ],
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

/// Sub-page (pushed on the root navigator, no bottom nav): [SubPageBar] with
/// back.
class SubPage extends StatelessWidget {
  const SubPage({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.desktopPage = false,
    this.fade = true,
  });

  final String title;
  final Widget child;
  final List<Widget> actions;

  /// In the desktop layout it is a page of the content pane – the 48 px
  /// header, no app bar ([DesktopSubPage], L2d3b).
  final bool desktopPage;

  /// The bar's fade ([SubPageBar.fade]); off where something fixed stands
  /// under the bar (Timeline's and Observability's chips): such a page puts
  /// an [UnderBarFade] around its list.
  final bool fade;

  @override
  Widget build(BuildContext context) {
    if (desktopPage && DesktopLayout.of(context)) {
      return DesktopSubPage(title: title, actions: actions, child: child);
    }
    return Scaffold(
      appBar: SubPageBar(title: title, actions: actions, fade: fade),
      body: child,
    );
  }
}

/// Whether a scroll view's content is under what stands above it: off its
/// start (its end, when reversed); a sideways one says nothing (null).
bool? contentUnder(ScrollMetrics m) => switch (m.axisDirection) {
  AxisDirection.down => m.extentBefore > 0,
  AxisDirection.up => m.extentAfter > 0,
  AxisDirection.left || AxisDirection.right => null,
};

/// The fade under every bar of the app: [height] of the page colour fading
/// out, so what scrolls up dims out under the bar instead of being cut at a
/// line. The bars themselves never change colour. Taps go through.
class BarFade extends StatelessWidget {
  const BarFade({
    super.key,
    required this.shown,
    this.color,
    this.fadeKey = const Key('page.fade'),
  });

  static const double height = 12;

  final bool shown;

  /// The colour of what is above it; null: the page colour.
  final Color? color;
  final Key fadeKey;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.colors.surface;
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: shown ? 1 : 0,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : DelveTokens.short,
        curve: DelveTokens.shortCurve,
        child: DecoratedBox(
          key: fadeKey,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [c, c.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );
  }
}

/// [BarFade] over the top of [child], the scrolling part of a page under a
/// bar or a header (and under what stands fixed below it). With
/// [whenScrolled] it shows only once the child's scroll view (depth 0) is
/// off its start, so nothing is dimmed at rest; without it it is always
/// there (the chats: their lists keep [height] free on top).
class UnderBarFade extends StatefulWidget {
  const UnderBarFade({
    super.key,
    required this.child,
    this.fadeKey = const Key('page.fade'),
    this.whenScrolled = false,
    this.color,
    this.enabled = true,
  });

  static const double height = BarFade.height;

  final Widget child;
  final Key fadeKey;
  final bool whenScrolled;
  final Color? color;

  /// false: just [child] (a layout without the fade, the desktop's).
  final bool enabled;

  @override
  State<UnderBarFade> createState() => _UnderBarFadeState();
}

class _UnderBarFadeState extends State<UnderBarFade> {
  bool _under = false;

  bool _onNotification(Notification n) {
    if (!widget.whenScrolled) return false;
    final (depth, metrics) = switch (n) {
      ScrollUpdateNotification(:final depth, :final metrics) => (
        depth,
        metrics,
      ),
      ScrollMetricsNotification(:final depth, :final metrics) => (
        depth,
        metrics,
      ),
      _ => (-1, null),
    };
    if (depth != 0 || metrics == null) return false;
    final under = contentUnder(metrics) ?? _under;
    if (under != _under) setState(() => _under = under);
    return false;
  }

  @override
  Widget build(BuildContext context) => !widget.enabled
      ? widget.child
      : Stack(
          children: [
            Positioned.fill(
              child: NotificationListener<Notification>(
                onNotification: _onNotification,
                child: widget.child,
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: UnderBarFade.height,
              child: BarFade(
                shown: !widget.whenScrolled || _under,
                color: widget.color,
                fadeKey: widget.fadeKey,
              ),
            ),
          ],
        );
}

/// The sub-page top bar: the page colour, status bar included, always (it
/// does not change when content scrolls under it); a [BarFade] hangs under
/// it once the page's scroll view (depth 0) is off its start – drawn over
/// the page, taps go through. 56 dp: back in a 48 box 4 from the left, the
/// title (titleLarge, one line) from 56, at most two 48 dp actions. In the
/// desktop layout it stays the surface-2 bar it was.
class SubPageBar extends StatefulWidget implements PreferredSizeWidget {
  const SubPageBar({
    super.key,
    this.title = '',
    this.over,
    this.actions = const [],
    this.fade = true,
  });

  /// The room above the content of the pages that had the fade under their
  /// bar before (News, Watches, …): they stay where they were.
  static const double contentTop = DelveTokens.space6;

  final String title;

  /// Whose page it is, small over a smaller title (a project's pages,
  /// round 20: labelMedium `text-muted` over Jost 24 / 30); the phone's.
  final String? over;
  final List<Widget> actions;

  /// Off where something fixed stands under the bar (the page then fades
  /// its list itself).
  final bool fade;

  @override
  Size get preferredSize => const Size.fromHeight(DelveTokens.topBar);

  @override
  State<SubPageBar> createState() => _SubPageBarState();
}

class _SubPageBarState extends State<SubPageBar> {
  ScrollNotificationObserverState? _observer;
  bool _under = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _observer?.removeListener(_onScroll);
    _observer = ScrollNotificationObserver.maybeOf(context);
    _observer?.addListener(_onScroll);
  }

  @override
  void dispose() {
    _observer?.removeListener(_onScroll);
    _observer = null;
    super.dispose();
  }

  void _onScroll(ScrollNotification n) {
    if (n is! ScrollUpdateNotification || n.depth != 0) return;
    final under = contentUnder(n.metrics) ?? _under;
    if (under != _under) setState(() => _under = under);
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    // H5a-7: a page grown out of a More tile flies the tile's title here
    final over = widget.over;
    final name = ContainerTitle(
      child: Text(
        widget.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: over == null
            ? null
            : const TextStyle(fontSize: 24, height: 30 / 24),
      ),
    );
    final title = over == null
        ? name
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                over,
                key: const Key('subPage.over'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelMedium!.copyWith(
                  color: context.delve.textMuted,
                ),
              ),
              name,
            ],
          );
    if (DesktopLayout.of(context)) {
      return AppBar(
        key: const Key('subPage.bar'),
        leading: pageBackButton(context),
        title: title,
        actions: widget.actions,
      );
    }
    final bar = AppBar(
      key: const Key('subPage.bar'),
      backgroundColor: cs.surface,
      notificationPredicate: (_) => false,
      leading: pageBackButton(context),
      // the back box is 4..52, the title starts 4 after it (56)
      titleSpacing: 0,
      title: title,
      actions: widget.actions,
      // the last action's box ends 4 from the right
      actionsPadding: const EdgeInsets.only(right: DelveTokens.space1),
    );
    if (!widget.fade) return bar;
    // the Scaffold paints its bar after the body: the fade lies on the page
    return Stack(
      clipBehavior: Clip.none,
      children: [
        bar,
        Positioned(
          left: 0,
          right: 0,
          bottom: -BarFade.height,
          height: BarFade.height,
          child: BarFade(shown: _under, fadeKey: const Key('subPage.fade')),
        ),
      ],
    );
  }
}

/// A sub-page bar's back arrow. On the phone every sub-page is pushed, so
/// it always shows; in the desktop layout an area's first page has nowhere
/// to go back to, and the arrow shows only over a page of the same area.
Widget? pageBackButton(BuildContext context) {
  if (DesktopLayout.of(context) && !Navigator.of(context).canPop()) {
    return null;
  }
  return BackButton(onPressed: () => Navigator.of(context).maybePop());
}

/// The space above a Dashboard card in the desktop's columns (L2c): 0 for a
/// column's first card, 16 for the rest. The cards put it above themselves,
/// so one with nothing to show leaves no gap; outside the columns (the
/// phone) they keep their own.
class DashSpacing extends InheritedWidget {
  const DashSpacing({super.key, required this.top, required super.child});

  final double top;

  static double? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DashSpacing>()?.top;

  @override
  bool updateShouldNotify(DashSpacing oldWidget) => oldWidget.top != top;
}

/// [card] with the [DashSpacing] above it (as it is without one).
Widget dashSpaced(BuildContext context, Widget card) {
  final top = DashSpacing.maybeOf(context);
  if (top == null || top == 0) return card;
  return Padding(
    padding: EdgeInsets.only(top: top),
    child: card,
  );
}

/// A card's radius: 16 on the phone, 14 in the desktop layout.
double cardRadiusOf(BuildContext context) =>
    DesktopLayout.of(context) ? DelveDesktop.cardRadius : DelveTokens.rlg;

/// A card's padding: 16 on the phone, 14 / 16 / 16 in the desktop layout.
EdgeInsets cardPaddingOf(BuildContext context) => DesktopLayout.of(context)
    ? const EdgeInsets.fromLTRB(16, 14, 16, 16)
    : const EdgeInsets.all(DelveTokens.space4);

/// Rounded Material Symbol with the design's fill rule (1 = active/status).
class SymbolIcon extends StatelessWidget {
  const SymbolIcon(
    this.icon, {
    super.key,
    this.size = DelveTokens.iconLg,
    this.filled = false,
    this.color,
  });

  final IconData icon;
  final double size;
  final bool filled;
  final Color? color;

  @override
  Widget build(BuildContext context) => Icon(
    icon,
    size: size,
    fill: filled ? 1 : 0,
    weight: 400,
    grade: 0,
    opticalSize: 24,
    color: color,
  );
}

/// Icons used across the shell (Material Symbols Rounded).
abstract final class DelveIcons {
  static const IconData chats = Symbols.chat_bubble_rounded;
  static const IconData dashboard = Symbols.dashboard_rounded;
  static const IconData files = Symbols.folder_rounded;

  /// A project's tiles and its context line (round 20).
  static const IconData projectMemory = Symbols.psychology_alt_rounded;
  static const IconData projectFiles = Symbols.folder_open_rounded;
  static const IconData projectTimeline = Symbols.timeline_rounded;
  static const IconData projectSettings = Symbols.tune_rounded;
  static const IconData projectContext = Symbols.data_usage_rounded;
  static const IconData approvals = Symbols.gpp_maybe_rounded;
  static const IconData more = Symbols.more_horiz_rounded;
  static const IconData system = Symbols.memory_rounded;
  static const IconData machine = Symbols.monitor_heart_rounded;
  static const IconData schedules = Symbols.schedule_rounded;
  static const IconData observability = Symbols.monitoring_rounded;
  static const IconData settings = Symbols.settings_rounded;
  static const IconData chevronRight = Symbols.chevron_right_rounded;
  static const IconData add = Symbols.add_rounded;
  static const IconData edit = Symbols.edit_square_rounded;
  static const IconData link = Symbols.link_rounded;
  static const IconData lock = Symbols.lock_rounded;
  static const IconData hourglass = Symbols.hourglass_top_rounded;
  static const IconData offline = Symbols.wifi_off_rounded;
  static const IconData error = Symbols.error_rounded;
  static const IconData info = Symbols.info_rounded;
  static const IconData ok = Symbols.check_circle_rounded;
  static const IconData server = Symbols.dns_rounded;
  static const IconData device = Symbols.smartphone_rounded;
  static const IconData thinking = Symbols.psychology_rounded;
  static const IconData app = Symbols.apps_rounded;
  static const IconData api = Symbols.api_rounded;
  static const IconData agent = Symbols.smart_toy_rounded;
  static const IconData unpair = Symbols.link_off_rounded;
  static const IconData copy = Symbols.content_copy_rounded;
  static const IconData refresh = Symbols.refresh_rounded;
  static const IconData updateServer = Symbols.system_update_rounded;
  static const IconData sync = Symbols.sync_rounded;
  static const IconData syncProblem = Symbols.sync_problem_rounded;
  static const IconData cloudOff = Symbols.cloud_off_rounded;
  static const IconData keyOff = Symbols.key_off_rounded;
  static const IconData log = Symbols.receipt_long_rounded;
  static const IconData history = Symbols.history_rounded;
  static const IconData search = Symbols.search_rounded;
  static const IconData keyboard = Symbols.keyboard_rounded;

  /// The terminal's extra key that puts the keyboard away (I1, iOS).
  static const IconData keyboardHide = Symbols.keyboard_hide_rounded;
  static const IconData close = Symbols.close_rounded;
  static const IconData archive = Symbols.archive_rounded;

  /// The Chats header's Archived button and strip (H2).
  static const IconData archived = Symbols.inventory_2_rounded;
  static const IconData unarchive = Symbols.unarchive_rounded;
  static const IconData forum = Symbols.forum_rounded;
  static const IconData moreVert = Symbols.more_vert_rounded;
  static const IconData warning = Symbols.warning_rounded;
  static const IconData send = Symbols.arrow_upward_rounded;
  static const IconData stop = Symbols.stop_rounded;
  static const IconData schedule = Symbols.schedule_rounded;
  static const IconData scheduleSend = Symbols.schedule_send_rounded;
  static const IconData expandMore = Symbols.expand_more_rounded;
  static const IconData expandLess = Symbols.expand_less_rounded;
  static const IconData progress = Symbols.progress_activity_rounded;
  static const IconData cancel = Symbols.cancel_rounded;
  static const IconData block = Symbols.block_rounded;
  static const IconData timerOff = Symbols.timer_off_rounded;
  static const IconData gppBad = Symbols.gpp_bad_rounded;
  static const IconData water = Symbols.waves_rounded;
  static const IconData arrowDown = Symbols.arrow_downward_rounded;
  static const IconData arrowUp = Symbols.arrow_upward_rounded;
  static const IconData arrowFlat = Symbols.trending_flat_rounded;
  static const IconData brief = Symbols.wb_twilight_rounded;
  static const IconData notificationsOff = Symbols.notifications_off_rounded;
  static const IconData notifications = Symbols.notifications_rounded;
  static const IconData person = Symbols.person_rounded;
  static const IconData power = Symbols.power_settings_new_rounded;
  static const IconData play = Symbols.play_arrow_rounded;
  static const IconData haptics = Symbols.vibration_rounded;
  static const IconData photos = Symbols.photo_library_rounded;
  static const IconData camera = Symbols.photo_camera_rounded;
  static const IconData file = Symbols.description_rounded;
  static const IconData note = Symbols.sticky_note_2_rounded;
  static const IconData attachFile = Symbols.attach_file_rounded;
  static const IconData imageGone = Symbols.hide_image_rounded;
  static const IconData sendAgain = Symbols.redo_rounded;
  static const IconData watches = Symbols.travel_explore_rounded;
  static const IconData newWatch = Symbols.add_comment_rounded;
  static const IconData storefront = Symbols.storefront_rounded;
  static const IconData theaters = Symbols.theaters_rounded;
  static const IconData webPage = Symbols.language_rounded;
  static const IconData quote = Symbols.format_quote_rounded;
  static const IconData markdown = Symbols.markdown_rounded;
  static const IconData selectText = Symbols.select_all_rounded;
  static const IconData filter = Symbols.filter_alt_rounded;
  static const IconData onHold = Symbols.pause_circle_rounded;
  static const IconData mic = Symbols.mic_rounded;
  static const IconData screenShare = Symbols.mobile_screen_share_rounded;
  static const IconData volume = Symbols.volume_up_rounded;
  static const IconData assistant = Symbols.assistant_rounded;
  static const IconData notes = Symbols.notes_rounded;
  static const IconData radioOn = Symbols.radio_button_checked_rounded;
  static const IconData radioOff = Symbols.radio_button_unchecked_rounded;
  static const IconData openOutward = Symbols.arrow_outward_rounded;
  static const IconData pause = Symbols.pause_rounded;
  static const IconData openLink = Symbols.open_in_new_rounded;
  static const IconData fillIn = Symbols.north_west_rounded;
  static const IconData terminal = Symbols.terminal_rounded;
  static const IconData fingerprint = Symbols.fingerprint_rounded;
  static const IconData verified = Symbols.verified_user_rounded;
  static const IconData policy = Symbols.policy_rounded;
  static const IconData key = Symbols.key_rounded;
  static const IconData paste = Symbols.content_paste_rounded;
  static const IconData arrowBack = Symbols.arrow_back_rounded;
  static const IconData arrowForward = Symbols.arrow_forward_rounded;
  static const IconData backspace = Symbols.backspace_rounded;
  static const IconData check = Symbols.check_rounded;
  static const IconData textSize = Symbols.format_size_rounded;
  static const IconData remove = Symbols.remove_rounded;
  static const IconData tab = Symbols.tab_rounded;
  static const IconData tabClose = Symbols.tab_close_rounded;

  /// The desktop inspector's toggle (L2).
  static const IconData inspector = Symbols.view_sidebar_rounded;
  static const IconData desktop = Symbols.desktop_windows_rounded;
  static const IconData panes = Symbols.view_column_rounded;
  static const IconData rename = Symbols.edit_rounded;
  static const IconData kill = Symbols.delete_forever_rounded;
  static const IconData cloud = Symbols.cloud_rounded;
  static const IconData computer = Symbols.computer_rounded;
  static const IconData modelSwitch = Symbols.swap_horiz_rounded;
  static const IconData star = Symbols.star_rounded;
  static const IconData stopped = Symbols.stop_circle_rounded;
  static const IconData wallet = Symbols.account_balance_wallet_rounded;
  static const IconData shield = Symbols.shield_rounded;
  static const IconData image = Symbols.image_rounded;
  static const IconData delete = Symbols.delete_rounded;
  static const IconData dragIndicator = Symbols.drag_indicator_rounded;
  static const IconData exportChats = Symbols.download_rounded;
  static const IconData importChats = Symbols.upload_file_rounded;
  static const IconData share = Symbols.share_rounded;
  static const IconData unfoldMore = Symbols.unfold_more_rounded;

  /// Files dragged over a chat (desktop, L2b2).
  static const IconData dropToAttach = Symbols.upload_file_rounded;
  static const IconData region = Symbols.screenshot_region_rounded;

  /// A link that leaves the card (the approval's chat, desktop, L2c).
  static const IconData arrowOutward = Symbols.arrow_outward_rounded;
  static const IconData dockToBottom = Symbols.dock_to_bottom_rounded;
  static const IconData openInFull = Symbols.open_in_full_rounded;

  /// The desktop's Inbox (L2e): the rail item, Undo of a cleared item.
  static const IconData inbox = Symbols.inbox_rounded;
  static const IconData undo = Symbols.undo_rounded;

  /// The timeline (C2): a package transaction's row.
  static const IconData packages = Symbols.inventory_2_rounded;

  /// The quick actions (C4): More's tile and the desktop's area, and the
  /// actions that need an icon of their own.
  static const IconData actions = Symbols.bolt_rounded;
  static const IconData reboot = Symbols.restart_alt_rounded;
  static const IconData cleanup = Symbols.cleaning_services_rounded;
  static const IconData disk = Symbols.hard_drive_rounded;
}
