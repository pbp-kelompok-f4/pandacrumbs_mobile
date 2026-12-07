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
  static const coral = Color(0xFFDF7855);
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
  static const selectedButton = [Color(0xFF506746), Color(0xFF384C32)];
  static const inactiveButton = [Color(0xFFFFFEFA), Color(0xFFF5ECDD)];
  static const tray = [Color(0xFFFAF6EE), Color(0xFFEEECDD)];
  static const search = [Color(0xFFFFFEFA), Color(0xFFF8F8EE)];
  static const coralButton = [Color(0xFFF1A482), Color(0xFFDF7855)];
  static const addButton = [Color(0xFFFFFEFA), Color(0xFFFAE3D4)];
  static const deleteButton = [Color(0xFFFFF5EE), Color(0xFFF6D8C7)];
  static const dangerButton = [Color(0xFFA94B37), Color(0xFF913229)];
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

  static const buttonShadow = [
    BoxShadow(color: Color(0x20685231), offset: Offset(0, 2), blurRadius: 4),
  ];
}

class AuditPill extends StatelessWidget {
  const AuditPill(
    this.label, {
    super.key,
    this.onTap,
    this.colors = AuditStyle.greenButton,
    this.border,
    this.ink = AuditStyle.forest,
    this.minimumHeight = 44,
    this.borderWidth = 1,
    this.fontSize = 13,
    this.shadow = false,
    this.selected,
  });

  final String label;
  final VoidCallback? onTap;
  final List<Color> colors;
  final Color? border;
  final Color ink;
  final double minimumHeight, borderWidth, fontSize;
  final bool shadow;
  final bool? selected;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    enabled: onTap != null,
    child: Opacity(
      opacity: onTap == null && selected == null ? .58 : 1,
      child: DecoratedBox(
        decoration: AuditStyle.surface(
          colors,
          radius: 28,
          border: border,
          borderWidth: borderWidth,
          shadows: shadow ? AuditStyle.buttonShadow : const [],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(28),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minimumHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Center(
                  heightFactor: 1,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: AuditStyle.text(fontSize, color: ink, bold: true),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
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
            child: child,
          ),
        ),
      ),
    ),
  );
}

class AuditBackdrop extends StatelessWidget {
  const AuditBackdrop({super.key, required this.child, this.summary = false});

  final Widget child;
  final bool summary;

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
                  children: [
                    Positioned(
                      left: 0,
                      top: summary ? -10 : -18,
                      child: const _PatternTile(),
                    ),
                    if (summary)
                      const Positioned(
                        left: 0,
                        top: 470,
                        child: _PatternTile(),
                      ),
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
