import 'package:flutter/material.dart';

import '../theme/panda_theme.dart';

class PandaModuleBackdrop extends StatefulWidget {
  const PandaModuleBackdrop({super.key, required this.child});

  final Widget child;

  @override
  State<PandaModuleBackdrop> createState() => _PandaModuleBackdropState();
}

class _PandaModuleBackdropState extends State<PandaModuleBackdrop>
    with SingleTickerProviderStateMixin {
  static const _tileSize = 480.0;

  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 52),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || !TickerMode.of(context)) {
      _motion.stop();
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: PandaColors.cream,
    child: Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: ClipRect(
            child: LayoutBuilder(
              builder: (_, constraints) => Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: constraints.maxHeight + _tileSize,
                    child: AnimatedBuilder(
                      animation: _motion,
                      builder: (_, tile) => Transform.translate(
                        offset: Offset(0, -_tileSize * _motion.value),
                        child: tile,
                      ),
                      child: const RepaintBoundary(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            image: DecorationImage(
                              image: AssetImage(
                                'assets/images/waste_audit_pattern.png',
                              ),
                              alignment: Alignment.topLeft,
                              fit: BoxFit.none,
                              repeat: ImageRepeat.repeat,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        widget.child,
      ],
    ),
  );
}
