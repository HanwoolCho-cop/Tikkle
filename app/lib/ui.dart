import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'alerts.dart';
import 'study.dart';

const ink = Color(0xff272239);
const purple = Color(0xff5d3c99);
const muted = Color(0xff685f78);
const lilac = Color(0xffeee6f9);
const paper = Color(0xfff8f7fc);
const border = Color(0xffe8e2ef);
const pagePadding = EdgeInsets.fromLTRB(18, 19, 18, 28);
const pageTitle = TextStyle(
  fontSize: 27,
  fontWeight: FontWeight.w800,
  color: ink,
  height: 1.18,
);
const sectionTitle = TextStyle(
  fontSize: 19,
  fontWeight: FontWeight.w800,
  color: ink,
);
const caption = TextStyle(color: muted, fontSize: 13, height: 1.42);

ThemeData haruTheme() => ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: purple,
    primary: purple,
    surface: Colors.white,
  ),
  scaffoldBackgroundColor: paper,
  appBarTheme: const AppBarTheme(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    foregroundColor: ink,
  ),
  navigationBarTheme: const NavigationBarThemeData(
    backgroundColor: Colors.white,
    indicatorColor: lilac,
    surfaceTintColor: Colors.transparent,
    height: 68,
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 46),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      textStyle: const TextStyle(fontWeight: FontWeight.w700),
    ),
  ),
  inputDecorationTheme: const InputDecorationThemeData(
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
    ),
    enabledBorder: OutlineInputBorder(
      borderSide: BorderSide(color: border),
      borderRadius: BorderRadius.all(Radius.circular(12)),
    ),
  ),
);

extension SlotAppearance on QuizSlot {
  IconData get icon => switch (this) {
    QuizSlot.morning => Icons.wb_sunny_outlined,
    QuizSlot.noon => Icons.headphones,
    QuizSlot.evening => Icons.nightlight_outlined,
  };

  Color get foreground => switch (this) {
    QuizSlot.morning => const Color(0xff8a5014),
    QuizSlot.noon => purple,
    QuizSlot.evening => const Color(0xff963e63),
  };

  Color get background => switch (this) {
    QuizSlot.morning => const Color(0xffffeedc),
    QuizSlot.noon => lilac,
    QuizSlot.evening => const Color(0xfffae7f0),
  };
}

class Panel extends StatelessWidget {
  const Panel({
    required this.child,
    this.padding = const EdgeInsets.all(15),
    super.key,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: border),
      borderRadius: BorderRadius.circular(17),
    ),
    child: child,
  );
}

class SoundButton extends StatelessWidget {
  const SoundButton(this.asset, {this.label = '음성 듣기', super.key});
  final String asset, label;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: () async {
      try {
        await Device.play(asset);
      } on PlatformException {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('음성을 재생할 수 없어요.')));
        }
      }
    },
    icon: const Icon(Icons.volume_up_outlined, size: 19),
    label: Text(label),
  );
}
