import 'package:flutter/material.dart';

const habitBackground = Color(0xFFF4F2EC);
const habitClay = Color(0xFFB77D5E);
const habitSage = Color(0xFFD4DBC0);
const habitOlive = Color(0xFF758460);
const habitMuted = Color(0xFF746F68);
const habitInk = Color(0xFF2B2322);
const habitGradient = LinearGradient(colors: [habitClay, habitSage]);
const habitHeading = TextStyle(fontFamily: 'Gloock', fontSize: 28);
const habitSection = TextStyle(fontFamily: 'Gloock', fontSize: 23);
const habitDetail = TextStyle(color: habitMuted, fontSize: 12);
const habitPoints = TextStyle(
  color: habitOlive,
  fontSize: 12,
  fontWeight: FontWeight.bold,
);

class HabitPage extends StatelessWidget {
  const HabitPage({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          primary: habitClay,
          onPrimary: Colors.white,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: habitClay,
            foregroundColor: Colors.white,
            textStyle: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ),
      child: ColoredBox(
        color: habitBackground,
        child: SafeArea(
          bottom: false,
          child: SizedBox.expand(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: habitInk),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HabitPanel extends StatelessWidget {
  const HabitPanel({super.key, required this.child, this.title, this.badge});

  final Widget child;
  final String? title;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 9,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: ColoredBox(
          color: const Color(0xFFF9F5F0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null)
                Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 10,
                  ),
                  decoration: const BoxDecoration(gradient: habitGradient),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      ?badge,
                    ],
                  ),
                ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class HabitPill extends StatelessWidget {
  const HabitPill(this.label, {super.key, this.foreground = habitInk});

  final String label;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Text(
          label,
          style: TextStyle(
            color: foreground,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

class HabitAction extends StatelessWidget {
  const HabitAction(this.label, {super.key, this.outlined = false});

  final String label;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 38),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: outlined ? Colors.transparent : habitClay,
        border: outlined ? Border.all(color: habitClay, width: 1.5) : null,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: outlined ? habitClay : Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
