import 'dart:async';

import 'package:flutter/material.dart';

import 'alerts.dart';
import 'home.dart';
import 'lesson_pages.dart';
import 'study.dart';
import 'ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HaruApp());
}

class HaruApp extends StatefulWidget {
  const HaruApp({super.key});
  @override
  State<HaruApp> createState() => _HaruAppState();
}

class _HaruAppState extends State<HaruApp> {
  late var _startup = load();

  Future<(StudyStore, Alerts)> load() async {
    final store = await StudyStore.load(await Course.load());
    final alerts = Alerts(store);
    await alerts.initialize();
    return (store, alerts);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '하루 일본어',
    debugShowCheckedModeBanner: false,
    theme: haruTheme(),
    home: FutureBuilder(
      future: _startup,
      builder: (context, snapshot) {
        if (snapshot.data case (final store, final alerts)) {
          return HaruHome(store: store, alerts: alerts);
        }
        return Scaffold(
          body: Center(
            child: snapshot.hasError
                ? FilledButton(
                    onPressed: () => setState(() => _startup = load()),
                    child: const Text('학습 자료 다시 불러오기'),
                  )
                : const CircularProgressIndicator(
                    semanticsLabel: '학습 자료 불러오는 중',
                  ),
          ),
        );
      },
    ),
  );
}

class HaruHome extends StatefulWidget {
  const HaruHome({super.key, required this.store, required this.alerts});
  final StudyStore store;
  final Alerts alerts;

  @override
  State<HaruHome> createState() => _HaruHomeState();
}

class _HaruHomeState extends State<HaruHome> with WidgetsBindingObserver {
  StreamSubscription<QuizLink>? _links;
  QuizLink? _openedQuiz;
  int tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _links = widget.alerts.links.listen(openQuiz);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final link = await widget.alerts.initialLink();
      if (mounted && link != null) openQuiz(link);
      syncAlerts();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {});
      syncAlerts();
    }
  }

  void syncAlerts() =>
      unawaited(widget.alerts.sync().catchError((Object _) {}));

  Future<void> openQuiz(QuizLink link) async {
    if (!mounted ||
        (_openedQuiz?.date == link.date && _openedQuiz?.slot == link.slot)) {
      return;
    }
    final lesson = widget.store.lessonFor(link);
    final navigator = Navigator.of(context);
    navigator.popUntil((route) => route.isFirst);
    _openedQuiz = link;
    await navigator.push<void>(
      MaterialPageRoute(
        builder: (_) => QuizPage(
          store: widget.store,
          link: link,
          lesson: lesson,
          onConfigureReminders: () => setState(() => tab = 3),
          onComplete: () => unawaited(
            widget.alerts.syncCompleted().catchError((Object _) {}),
          ),
        ),
      ),
    );
    if (identical(_openedQuiz, link)) {
      _openedQuiz = null;
      await Device.stop();
    }
  }

  Future<void> openLesson(Lesson lesson) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LessonPage(store: widget.store, lesson: lesson),
      ),
    );
    if (_openedQuiz == null) await Device.stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _links?.cancel();
    unawaited(widget.alerts.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Row(
        children: [
          ExcludeSemantics(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: purple,
                borderRadius: BorderRadius.all(Radius.circular(10)),
              ),
              child: SizedBox(
                width: 34,
                height: 34,
                child: Center(
                  child: Text(
                    'あ',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(width: 10),
          Text(
            '하루 일본어',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: '알림 설정',
          onPressed: () => setState(() => tab = 3),
          icon: const Icon(Icons.notifications_none),
        ),
        const SizedBox(width: 5),
      ],
    ),
    body: SafeArea(
      top: false,
      bottom: false,
      child: ListenableBuilder(
        listenable: widget.store,
        builder: (context, child) => IndexedStack(
          index: tab,
          children: [
            TodayPage(
              store: widget.store,
              openQuiz: openQuiz,
              openLesson: openLesson,
            ),
            CoursePage(store: widget.store, onOpen: openLesson),
            KanaPage(store: widget.store),
            PreferencesPage(store: widget.store, alerts: widget.alerts),
          ],
        ),
      ),
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: tab,
      onDestinationSelected: (value) => setState(() => tab = value),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: '오늘',
        ),
        NavigationDestination(
          icon: Icon(Icons.menu_book_outlined),
          label: '본학습',
        ),
        NavigationDestination(icon: Icon(Icons.translate), label: '단어장'),
        NavigationDestination(icon: Icon(Icons.tune), label: '내 기록'),
      ],
    ),
  );
}
