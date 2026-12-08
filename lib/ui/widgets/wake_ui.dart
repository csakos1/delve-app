import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../api/wake_client.dart';
import '../../app/wake.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import 'page_scaffolds.dart';
import 'status_ui.dart';

/// What the Wake banner says for [view].
({StatusKind kind, IconData icon, String text, String? action}) wakeBannerText(
  AppLocalizations l,
  WakeView view,
) => switch (view.step) {
  WakeStep.idle => (
    kind: StatusKind.warn,
    icon: DelveIcons.power,
    text: l.wakeDown,
    action: l.wakeAction,
  ),
  WakeStep.sending => (
    kind: StatusKind.info,
    icon: DelveIcons.sync,
    text: l.wakeSending,
    action: null,
  ),
  WakeStep.sent => (
    kind: StatusKind.info,
    icon: DelveIcons.power,
    text: l.wakeSent(DateFormat('HH:mm').format(view.sentAt ?? DateTime.now())),
    action: l.wakeAgain,
  ),
  WakeStep.failed => (
    kind: StatusKind.alert,
    icon: DelveIcons.power,
    text: switch (view.failure) {
      WakeFailure.unreachable => l.wakeUnreachable,
      WakeFailure.refused => l.wakeRefused,
      WakeFailure.failed || null => l.wakeFailed,
    },
    action: l.wakeRetry,
  ),
};

/// W1: "The computer doesn't answer · Wake" – on the Connection log and at
/// the top of More while the connection keeps failing and a waking device
/// is known ([wakeBannerProvider]); then what the waking device did, until
/// the computer answers again. Nothing while hidden.
class WakeBanner extends ConsumerWidget {
  const WakeBanner({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(wakeBannerProvider);
    if (view == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final t = wakeBannerText(l, view);
    return Padding(
      padding: padding,
      child: StatusBanner(
        key: const Key('wake.banner'),
        kind: t.kind,
        icon: t.icon,
        text: t.text,
        actionLabel: t.action,
        onAction: t.action == null
            ? null
            : () async {
                context.haptic(HapticRecipe.send);
                final step = await ref.read(wakeProvider.notifier).wake();
                if (!context.mounted) return;
                context.haptic(
                  step == WakeStep.sent
                      ? HapticRecipe.confirm
                      : HapticRecipe.reject,
                );
              },
      ),
    );
  }
}
