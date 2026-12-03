import 'dart:ui';
import 'package:flutter/material.dart';

class StudioColors {
  static const Color obsidianBg = Color(0xFF0A0D16);
  static const Color obsidianSurface = Color(0xFF121727);
  static Color obsidianCard = const Color(0xFF0D1426).withOpacity(0.68);
  static Color obsidianCardStrong = const Color(0xFF0D1426).withOpacity(0.84);
  static Color glassBorder = Colors.white.withOpacity(0.18);
  static Color glassInputBg = const Color(0xFF090F1E).withOpacity(0.58);
  static Color glassBarBg = const Color(0xFF0A1020).withOpacity(0.76);

  static const Color violetAccent = Color(0xFF8B5CF6);
  static const Color cyanAccent = Color(0xFF06B6D4);
  static const Color emeraldOk = Color(0xFF10B981);
  static const Color amberWarn = Color(0xFFF59E0B);
  static const Color roseError = Color(0xFFF43F5E);
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFFCBD5E1);
  static const Color textMuted = Color(0xFF94A3B8);
}

ThemeData buildStudioDarkTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: StudioColors.obsidianBg,
    colorScheme: const ColorScheme.dark(
      primary: StudioColors.violetAccent,
      onPrimary: Colors.white,
      secondary: StudioColors.cyanAccent,
      onSecondary: Color(0xFF022C36),
      tertiary: StudioColors.emeraldOk,
      surface: StudioColors.obsidianSurface,
      onSurface: StudioColors.textPrimary,
      error: StudioColors.roseError,
    ),
    textTheme: const TextTheme(
      headlineSmall: TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.bold,
        color: StudioColors.textPrimary,
        letterSpacing: -0.3,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: StudioColors.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 13.5,
        color: StudioColors.textSecondary,
        height: 1.4,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: StudioColors.textSecondary,
      ),
    ),
  );
}

class FeatherGlassBackground extends StatelessWidget {
  final Widget child;
  const FeatherGlassBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/bg_studio_feather.jpg',
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) =>
              Container(color: StudioColors.obsidianBg),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFF070A12).withOpacity(0.70),
                const Color(0xFF0A0D16).withOpacity(0.84),
                const Color(0xFF070A12).withOpacity(0.92),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final Color? backgroundColor;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderColor,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: backgroundColor ?? StudioColors.obsidianCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: borderColor ?? StudioColors.glassBorder,
          width: 1,
        ),
      ),
      padding: padding,
      child: child,
    );
  }
}

class GlassPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final IconData? icon;

  const GlassPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.onLongPress,
    this.accent = StudioColors.cyanAccent,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? accent.withOpacity(0.24)
              : Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(50),
          border: Border.all(
            color: selected ? accent : Colors.white.withOpacity(0.16),
            width: selected ? 1.3 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: selected ? accent : StudioColors.textSecondary),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Colors.white : StudioColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

InputDecoration glassInputDecoration({
  required String label,
  String? hint,
  Widget? suffixIcon,
  Color focusColor = StudioColors.cyanAccent,
}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: StudioColors.glassInputBg,
    labelStyle: const TextStyle(color: StudioColors.textSecondary, fontSize: 13),
    hintStyle: TextStyle(color: StudioColors.textMuted.withOpacity(0.75), fontSize: 12.5),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: StudioColors.glassBorder),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: focusColor, width: 1.5),
    ),
    disabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  );
}
