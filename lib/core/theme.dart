import 'package:flutter/material.dart';

import 'colors.dart';

const _fallback = [
  'Tajawal',
  'DM Sans',
  'Noto Sans Arabic',
  'Noto Naskh Arabic',
];

ThemeData samaTheme({bool rtl = false}) {
  final titre = TextStyle(
    fontFamily: rtl ? 'Tajawal' : 'Fraunces',
    fontFamilyFallback: _fallback,
    fontWeight: rtl ? FontWeight.w700 : FontWeight.w500,
    fontVariations: rtl ? null : const [FontVariation('wght', 480)],
    letterSpacing: rtl ? 0 : -1.2,
    height: rtl ? 1.35 : 1.13,
    color: Colors.white,
  );
  final scheme = ColorScheme.fromSeed(
    brightness: Brightness.dark,
    seedColor: SamaColors.green,
    primary: SamaColors.green,
    surface: const Color(0xff081e13),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Color(0xff144327),
      contentTextStyle: TextStyle(
        color: Colors.white,
        fontFamily: 'DM Sans',
        fontFamilyFallback: _fallback,
      ),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: Color(0xff081e13)),
    scaffoldBackgroundColor: Colors.transparent,
    fontFamily: rtl ? 'Tajawal' : 'DM Sans',
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(56, 56),
        backgroundColor: const Color(0xc7081e13),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(56, 56)),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(56, 56)),
    ),
    fontFamilyFallback: _fallback,
    textTheme: TextTheme(
      titleLarge: titre.copyWith(fontSize: 32),
      titleMedium: titre.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        letterSpacing: rtl ? 0 : -.65,
      ),
      bodyLarge: TextStyle(
        fontSize: 18,
        height: rtl ? 1.7 : 1.5,
        fontWeight: FontWeight.w400,
        color: SamaColors.ink,
      ),
      bodyMedium: TextStyle(
        fontSize: 16,
        height: rtl ? 1.7 : 1.5,
        fontWeight: FontWeight.w400,
        color: SamaColors.ink,
      ),
      bodySmall: TextStyle(
        fontSize: 16,
        height: rtl ? 1.7 : 1.5,
        fontWeight: FontWeight.w400,
        color: SamaColors.muted,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            shape: const StadiumBorder(),
            textStyle: TextStyle(
              fontFamily: rtl ? 'Tajawal' : 'DM Sans',
              fontFamilyFallback: _fallback,
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
            backgroundColor: const Color(0xffffbc38),
            foregroundColor: const Color(0xff151206),
          ).copyWith(
            backgroundBuilder: (context, states, child) => DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(40),
                gradient: states.contains(WidgetState.disabled)
                    ? null
                    : const LinearGradient(
                        colors: [Color(0xffffdf97), Color(0xffffbc38)],
                      ),
              ),
              child: child,
            ),
          ),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: SamaColors.green,
      thumbColor: SamaColors.green,
    ),
  );
}
