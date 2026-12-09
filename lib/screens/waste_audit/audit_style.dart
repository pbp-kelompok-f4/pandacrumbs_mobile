import 'package:flutter/material.dart';

import '../../theme/panda_theme.dart';

abstract final class AuditStyle {
  static const paper = Color(0xFFFFFEFA);
  static const ink = Color(0xFF302B24);
  static const muted = Color(0xFF5D6253);
  static const line = Color(0xFFD0D5C2);
  static const olive = Color(0xFF405638);
  static const forest = Color(0xFF284231);
  static const greenBorder = Color(0xFFA9B993);
  static const orangeInk = Color(0xFF923D28);
  static const cream = PandaColors.cream;

  static const peach = [
    Color(0xFFF4B68F),
    Color(0xFFFBE8CF),
    Color(0xFFFFF4E2),
  ];
  static const sage = [Color(0xFFC6D79E), Color(0xFFE4EDCF), Color(0xFFF1F5E4)];
  static const honey = [
    Color(0xFFF2D78B),
    Color(0xFFFAEBBA),
    Color(0xFFFFF5DA),
  ];
  static const ranking = [Color(0xFFFFFBF1), Color(0xFFF9E8BB)];
  static const greenButton = [Color(0xFFFFFEFA), Color(0xFFE8F0D9)];
  static const inactiveButton = [Color(0xFFFFFEFA), Color(0xFFF5ECDD)];
  static const tray = [Color(0xFFFAF6EE), Color(0xFFEEECDD)];
  static const search = [Color(0xFFFFFEFA), Color(0xFFF8F8EE)];
  static const bars = [Color(0xFFD75C38), Color(0xFFEFA54F)];

  static TextStyle text(double size, {Color color = ink, bool bold = false}) =>
      TextStyle(
        fontFamily: 'Inter',
        fontSize: size,
        height: 1.3,
        color: color,
        fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
      );

  static TextStyle heading(double size) => TextStyle(
    fontFamily: 'Gloock',
    fontWeight: FontWeight.w400,
    fontSize: size,
    height: 1.15,
    color: ink,
  );

  static BoxDecoration surface(
    List<Color> colors, {
    double radius = 16,
    Color? border,
    double borderWidth = 1,
    List<BoxShadow> shadows = const [],
  }) => BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: colors,
      stops: colors.length == 3 ? const [0, .75, 1] : null,
    ),
    border: border == null
        ? null
        : Border.all(color: border, width: borderWidth),
    borderRadius: BorderRadius.circular(radius),
    boxShadow: shadows,
  );

  static const cardShadows = [
    BoxShadow(color: Color(0x26000000), offset: Offset(0, 3), blurRadius: 4),
    BoxShadow(color: Color(0x125E3A1A), offset: Offset(0, 6), blurRadius: 12),
  ];
}

enum AuditButtonTone { neutral, add, primary, selected, delete, danger }

class AuditPill extends StatelessWidget {
  const AuditPill(
    this.label, {
    super.key,
    this.onTap,
    this.tone = AuditButtonTone.neutral,
    this.icon,
    this.minimumHeight = 44,
    this.fontSize = 13,
    this.selected,
  });

  final String label;
  final VoidCallback? onTap;
  final AuditButtonTone tone;
  final IconData? icon;
  final double minimumHeight, fontSize;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground, side) = switch (tone) {
      AuditButtonTone.neutral => (
        selected == true ? PandaColors.sage : PandaColors.paper,
        PandaColors.oliveDark,
        const BorderSide(color: PandaColors.line),
      ),
      AuditButtonTone.add => (
        PandaColors.paper,
        AuditStyle.orangeInk,
        const BorderSide(color: PandaColors.terracotta, width: 2),
      ),
      AuditButtonTone.primary => (
        PandaColors.terracotta,
        PandaColors.ink,
        null,
      ),
      AuditButtonTone.selected => (
        PandaColors.terracotta,
        PandaColors.ink,
        null,
      ),
      AuditButtonTone.delete => (
        PandaColors.warmCard,
        AuditStyle.orangeInk,
        const BorderSide(color: Color(0xFFE8C5B7)),
      ),
      AuditButtonTone.danger => (scheme.error, scheme.onError, null),
    };
    final style = FilledButton.styleFrom(
      backgroundColor: background,
      foregroundColor: foreground,
      disabledBackgroundColor: selected == true
          ? background
          : PandaColors.sagePale,
      disabledForegroundColor: selected == true
          ? foreground
          : PandaColors.muted,
      side: side,
      shape: const StadiumBorder(),
      minimumSize: Size(0, minimumHeight),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      textStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
      ),
    );
    final text = Text(label, textAlign: TextAlign.center);
    final content = icon == null
        ? text
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: fontSize + 3),
              const SizedBox(width: 5),
              Flexible(child: text),
            ],
          );

    return Semantics(
      selected: selected,
      child: side == null
          ? FilledButton(onPressed: onTap, style: style, child: content)
          : OutlinedButton(onPressed: onTap, style: style, child: content),
    );
  }
}

class AuditActionBar extends StatelessWidget {
  const AuditActionBar({
    super.key,
    required this.child,
    this.includeBottomInset = false,
  });

  final Widget child;
  final bool includeBottomInset;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: AuditStyle.paper,
      border: Border(top: BorderSide(color: AuditStyle.line)),
    ),
    child: SafeArea(
      top: false,
      bottom: includeBottomInset,
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ),
    ),
  );
}

class AuditBackdrop extends StatelessWidget {
  const AuditBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const ColoredBox(color: AuditStyle.cream),
      Positioned.fill(
        child: IgnorePointer(
          child: ClipRect(
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: SizedBox(
                width: 620,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: const [
                    Positioned(left: 0, top: -18, child: _PatternTile()),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      child,
    ],
  );
}

class _PatternTile extends StatelessWidget {
  const _PatternTile();

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/waste_audit_pattern.png',
    width: 480,
    height: 480,
    fit: BoxFit.contain,
    excludeFromSemantics: true,
  );
}

InputDecoration auditInput({String? hint, Widget? suffix}) {
  OutlineInputBorder outline(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(11),
    borderSide: BorderSide(color: color),
  );
  return InputDecoration(
    hintText: hint,
    suffixIcon: suffix,
    hintStyle: AuditStyle.text(13, color: AuditStyle.muted),
    filled: true,
    fillColor: AuditStyle.paper,
    isDense: true,
    visualDensity: VisualDensity.standard,
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
    constraints: const BoxConstraints(minHeight: 46),
    enabledBorder: outline(AuditStyle.line),
    focusedBorder: outline(AuditStyle.olive),
    errorBorder: outline(const Color(0xFFA63E32)),
    focusedErrorBorder: outline(const Color(0xFFA63E32)),
    border: outline(AuditStyle.line),
  );
}
