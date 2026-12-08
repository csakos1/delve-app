import 'package:flutter/material.dart';

import 'delve_colors.dart';
import 'delve_page_transition.dart';
import 'delve_text.dart';
import 'delve_tokens.dart';

export 'delve_colors.dart';
export 'delve_container.dart';
export 'delve_desktop.dart';
export 'delve_motion.dart';
export 'delve_nav_bar.dart';
export 'delve_text.dart';
export 'delve_tokens.dart';

extension DelveThemeX on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  DelveColors get delve => Theme.of(this).extension<DelveColors>()!;
}

/// Direction C "Depth", without glow: depth is lightness (five surface levels),
/// neutral shadows only on floating layers. Palette P2 · Ink (round 13e):
/// `primary` is ink, for filled actions only; everything Material would also
/// paint with it (text buttons, switches, checkboxes, radios, sliders, tabs,
/// progress, focus, the text cursor) is overridden to [DelveColors.signal];
/// a selected segment, chip or toggled icon button is the selection
/// (`primaryContainer`).
ThemeData buildDelveTheme() {
  const cs = delveColorScheme;
  const dc = DelveColors.dark;
  final text = delveTextTheme.apply(
    bodyColor: cs.onSurface,
    displayColor: cs.onSurface,
  );
  final r12 = BorderRadius.circular(DelveTokens.rmd);
  final buttonShape = RoundedRectangleBorder(borderRadius: r12);
  const buttonSize = Size(64, DelveTokens.button);
  const buttonPadding = EdgeInsets.symmetric(horizontal: DelveTokens.space5);

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: cs,
    textTheme: text,
    fontFamily: DelveFonts.text,
    scaffoldBackgroundColor: cs.surface,
    canvasColor: cs.surface,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    splashFactory: InkRipple.splashFactory, // no sparkle
    // H5a-2: Android's pages follow the back gesture in a shape that stays
    // (N1034); every other platform keeps Flutter's default
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: DelveBackTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: ZoomPageTransitionsBuilder(),
        TargetPlatform.linux: ZoomPageTransitionsBuilder(),
      },
    ),
    extensions: const <ThemeExtension<dynamic>>[dc],
    iconTheme: IconThemeData(color: cs.onSurface, size: DelveTokens.iconLg),
    dividerTheme: DividerThemeData(
      color: cs.outlineVariant,
      thickness: DelveTokens.hairline,
      space: DelveTokens.hairline,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: cs.surfaceContainer,
      foregroundColor: cs.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge,
      toolbarHeight: DelveTokens.topBar,
    ),
    // the bottom bar is the N2 widget (FloatingNavBar, DelveNavBar), not a
    // NavigationBar; this only keeps a stray one in the palette
    navigationBarTheme: NavigationBarThemeData(
      height: DelveTokens.bottomNav,
      backgroundColor: cs.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: cs.primaryContainer,
      indicatorShape: const StadiumBorder(),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: DelveTokens.iconLg,
          color: s.contains(WidgetState.selected)
              ? cs.onPrimaryContainer
              : cs.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => text.labelMedium!.copyWith(
          color: s.contains(WidgetState.selected)
              ? cs.onSurface
              : cs.onSurfaceVariant,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        disabledBackgroundColor: cs.onSurface.withValues(
          alpha: DelveTokens.disabledContainer,
        ),
        disabledForegroundColor: dc.textDisabled,
        minimumSize: buttonSize,
        padding: buttonPadding,
        shape: buttonShape,
        textStyle: text.labelLarge,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: cs.onSurface,
        side: BorderSide(color: cs.outline),
        minimumSize: buttonSize,
        padding: buttonPadding,
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        // text buttons are signal, never ink (ink would read as plain text)
        foregroundColor: dc.signal,
        minimumSize: const Size(
          DelveTokens.touchTarget,
          DelveTokens.touchTarget,
        ),
        padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space3),
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: cs.primary,
      foregroundColor: cs.onPrimary,
      elevation: DelveTokens.materialElevation1,
      focusElevation: DelveTokens.materialElevation1,
      hoverElevation: DelveTokens.materialElevation1,
      highlightElevation: DelveTokens.materialElevation1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DelveTokens.rlg),
      ),
      extendedTextStyle: text.labelLarge,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: cs.surfaceContainerHighest,
      selectedColor: cs.primaryContainer,
      // no check on a selected chip anywhere: the fill says it
      showCheckmark: false,
      checkmarkColor: cs.onPrimaryContainer,
      secondaryLabelStyle: text.labelMedium!.copyWith(
        color: cs.onPrimaryContainer,
      ),
      labelStyle: text.labelMedium,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 10),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? dc.onSignal : cs.outline,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? dc.signal
            : cs.surfaceContainerHighest,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.selected) ? Colors.transparent : cs.outline,
      ),
      trackOutlineWidth: const WidgetStatePropertyAll<double>(2),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.selected) ? dc.signal : Colors.transparent,
      ),
      checkColor: WidgetStatePropertyAll<Color>(dc.onSignal),
      side: BorderSide(color: cs.outline, width: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? dc.signal : cs.outline,
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: dc.signal,
      thumbColor: dc.signal,
      inactiveTrackColor: cs.surfaceContainerHighest,
      overlayColor: Colors.transparent,
    ),
    tabBarTheme: TabBarThemeData(
      indicatorColor: dc.signal,
      labelColor: cs.onSurface,
      unselectedLabelColor: cs.onSurfaceVariant,
      dividerColor: Colors.transparent,
    ),
    // the text cursor, selection and handles of text fields
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: dc.signal,
      selectionColor: dc.signal.withValues(alpha: 0.25),
      selectionHandleColor: dc.signal,
    ),
    // a selected segment is the selection, not ink
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? cs.primaryContainer
              : Colors.transparent,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? cs.onPrimaryContainer
              : cs.onSurface,
        ),
        iconColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? cs.onPrimaryContainer
              : cs.onSurfaceVariant,
        ),
        side: WidgetStatePropertyAll<BorderSide>(BorderSide(color: cs.outline)),
        shape: WidgetStatePropertyAll<OutlinedBorder>(buttonShape),
        minimumSize: const WidgetStatePropertyAll<Size>(Size(48, 40)),
        textStyle: WidgetStatePropertyAll<TextStyle?>(text.labelLarge),
      ),
    ),
    // a toggled icon button (news story Save, line numbers): a selection disc
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.selected) ? cs.onPrimaryContainer : null,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? cs.primaryContainer : null,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: r12,
        borderSide: BorderSide(color: cs.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: r12,
        borderSide: BorderSide(color: cs.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: r12,
        borderSide: BorderSide(color: dc.signal, width: DelveTokens.focusRing),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: r12,
        borderSide: BorderSide(color: cs.error, width: DelveTokens.focusRing),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: r12,
        borderSide: BorderSide(color: cs.error, width: DelveTokens.focusRing),
      ),
      labelStyle: text.labelMedium!.copyWith(color: cs.onSurfaceVariant),
      floatingLabelStyle: text.labelMedium!.copyWith(color: dc.signal),
      hintStyle: text.bodyLarge!.copyWith(color: dc.textMuted),
      helperStyle: text.bodySmall!.copyWith(color: dc.textMuted),
      errorStyle: text.bodySmall!.copyWith(color: cs.error),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: dc.signal,
      linearTrackColor: cs.surfaceContainerHighest,
      linearMinHeight: 2,
      circularTrackColor: cs.surfaceContainerHighest,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: cs.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: cs.surfaceContainerHigh,
      modalBarrierColor: dc.scrim,
      elevation: 0, // sits on the scrim
      modalElevation: 0,
      showDragHandle: true,
      dragHandleColor: cs.outline,
      dragHandleSize: const Size(32, 4),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(DelveTokens.rxl),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cs.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DelveTokens.rxl),
      ),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium!.copyWith(color: cs.onSurfaceVariant),
      barrierColor: dc.scrim,
    ),
    cardTheme: CardThemeData(
      color: cs.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DelveTokens.rlg),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      // surface-3: the signal action is 4.9:1 on it (4.2:1 on surface-4)
      backgroundColor: cs.surfaceContainerHigh,
      contentTextStyle: text.bodyMedium!.copyWith(color: cs.onSurface),
      actionTextColor: dc.signal,
      behavior: SnackBarBehavior.floating,
      elevation: DelveTokens.materialElevation2,
      shape: RoundedRectangleBorder(borderRadius: r12),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: cs.onSurfaceVariant,
      titleTextStyle: text.bodyLarge,
      subtitleTextStyle: text.bodyMedium!.copyWith(color: cs.onSurfaceVariant),
      minVerticalPadding: DelveTokens.space2,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: DelveTokens.space4,
      ),
    ),
  );
}
