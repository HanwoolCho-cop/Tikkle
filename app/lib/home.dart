import 'dart:async';

import 'package:flutter/material.dart';

import 'alerts.dart';
import 'study.dart';
import 'ui.dart';

String clockLabel(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

class TodayPage extends StatelessWidget {
  const TodayPage({
    super.key,
    required this.store,
    required this.openQuiz,
    required this.openLesson,
  });
  final StudyStore store;
  final ValueChanged<QuizLink> openQuiz;
  final ValueChanged<Lesson> openLesson;

  @override
  Widget build(BuildContext context) {
    final lesson = store.activeLesson;
    final number = store.course.lessons.indexOf(lesson) + 1;
    final date = store.today;
    final now = DateTime.parse(date);
    final finished = QuizSlot.values
        .where((slot) => store.quizDone(QuizLink(slot, date)))
        .length;
    return ListView(
      key: const PageStorageKey('today'),
      padding: pagePadding,
      children: [
        Row(
          children: [
            const Expanded(child: Text('오늘의 일본어', style: pageTitle)),
            const Icon(Icons.calendar_today_outlined, color: muted, size: 15),
            const SizedBox(width: 5),
            Text('${now.month}월 ${now.day}일', style: caption),
          ],
        ),
        const SizedBox(height: 14),
        _LessonHero(
          day: number,
          lesson: lesson,
          progress: store.unitCount(lesson),
          onOpen: () => openLesson(lesson),
        ),
        const SizedBox(height: 23),
        Row(
          children: [
            const Expanded(child: Text('오늘의 퀴즈', style: sectionTitle)),
            Text('$finished / 3 완료', style: caption),
          ],
        ),
        const SizedBox(height: 9),
        for (final slot in QuizSlot.values) ...[
          _QuizTile(
            slot: slot,
            time: store.time(slot),
            done: store.quizDone(QuizLink(slot, date)),
            action: () => openQuiz(QuizLink(slot, date)),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 6),
        RecentDays(store: store),
      ],
    );
  }
}

class _LessonHero extends StatelessWidget {
  const _LessonHero({
    required this.day,
    required this.lesson,
    required this.progress,
    required this.onOpen,
  });
  final int day, progress;
  final Lesson lesson;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(23),
    child: Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xff3d275e), Color(0xff64459f)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
        ),
        Positioned(
          right: -3,
          bottom: -23,
          child: ExcludeSemantics(
            child: Transform.rotate(
              angle: -.16,
              child: const Text(
                'あ',
                style: TextStyle(
                  color: Color(0x25ffffff),
                  fontSize: 148,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(19),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '과정 $day일차 · 소단원 $progress/6',
                style: const TextStyle(
                  color: Color(0xfff1defe),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                lesson.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 27,
                  fontWeight: FontWeight.w900,
                  height: 1.12,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                lesson.goal,
                style: const TextStyle(
                  color: Color(0xfff3e9fe),
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 15),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xff49326d),
                ),
                onPressed: onOpen,
                icon: const Icon(Icons.menu_book_outlined, size: 19),
                label: Text(progress == 0 ? '본학습 시작' : '본학습 이어하기'),
              ),
              const SizedBox(height: 7),
              const Text(
                '소단원 약 5분 · 전체 약 30분',
                style: TextStyle(color: Color(0xffead9fb), fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _QuizTile extends StatelessWidget {
  const _QuizTile({
    required this.slot,
    required this.time,
    required this.done,
    required this.action,
  });
  final QuizSlot slot;
  final int? time;
  final bool done;
  final VoidCallback action;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(17),
      side: const BorderSide(color: border),
    ),
    child: InkWell(
      onTap: action,
      borderRadius: BorderRadius.circular(17),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: slot.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(slot.icon, color: slot.foreground, size: 22),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${slot.period}${time == null ? '' : ' · ${clockLabel(time!)}'}',
                    style: TextStyle(
                      color: slot.foreground,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    slot.title,
                    style: const TextStyle(
                      fontSize: 16,
                      color: ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            Text(done ? '완료' : '2~3분', style: caption),
            const SizedBox(width: 7),
            Icon(
              done ? Icons.check_circle_outline : Icons.chevron_right,
              color: slot.foreground,
            ),
          ],
        ),
      ),
    ),
  );
}

class RecentDays extends StatelessWidget {
  const RecentDays({super.key, required this.store});
  final StudyStore store;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.parse(store.today);
    final dates = List.generate(
      7,
      (index) => now.subtract(Duration(days: 6 - index)),
    );
    final count = dates
        .where(
          (date) => store.hasStudied(date.toIso8601String().substring(0, 10)),
        )
        .length;
    const names = ['월', '화', '수', '목', '금', '토', '일'];
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('최근 7일', style: sectionTitle),
          const SizedBox(height: 4),
          Text('$count일 학습', style: caption),
          const SizedBox(height: 11),
          Row(
            children: [
              for (final date in dates)
                Expanded(
                  child: Column(
                    children: [
                      Text(names[date.weekday - 1], style: caption),
                      const SizedBox(height: 5),
                      Icon(
                        store.hasStudied(
                              date.toIso8601String().substring(0, 10),
                            )
                            ? Icons.check_circle
                            : Icons.circle_outlined,
                        color:
                            store.hasStudied(
                              date.toIso8601String().substring(0, 10),
                            )
                            ? purple
                            : const Color(0xffc2b5d2),
                        size: 22,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class CoursePage extends StatelessWidget {
  const CoursePage({super.key, required this.store, required this.onOpen});
  final StudyStore store;
  final ValueChanged<Lesson> onOpen;

  @override
  Widget build(BuildContext context) => ListView(
    key: const PageStorageKey('course'),
    padding: pagePadding,
    children: [
      const Text('본학습', style: pageTitle),
      const SizedBox(height: 7),
      const Text('1주차 · 히라가나와 첫인사', style: caption),
      const SizedBox(height: 14),
      for (final (i, lesson) in store.course.lessons.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Panel(
            padding: EdgeInsets.zero,
            child: ListTile(
              onTap: () => onOpen(lesson),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 4,
              ),
              leading: CircleAvatar(
                backgroundColor: lilac,
                foregroundColor: purple,
                child: Text('${i + 1}'),
              ),
              title: Text(
                lesson.title,
                style: const TextStyle(color: ink, fontWeight: FontWeight.w800),
              ),
              subtitle: Text(lesson.goal, style: caption),
              trailing: Text('${store.unitCount(lesson)}/6', style: caption),
            ),
          ),
        ),
    ],
  );
}

class KanaPage extends StatefulWidget {
  const KanaPage({super.key, required this.store});
  final StudyStore store;
  @override
  State<KanaPage> createState() => _KanaPageState();
}

class _KanaPageState extends State<KanaPage> {
  bool kata = false, savedOnly = false;
  String query = '';

  Future<void> details(Kana letter) async {
    final katakana = kata;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: pagePadding,
          child: ListenableBuilder(
            listenable: widget.store,
            builder: (context, child) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${katakana ? letter.kata : letter.hira} · ${letter.reading}',
                  style: pageTitle,
                ),
                const SizedBox(height: 7),
                Text(
                  '${katakana ? letter.loan : letter.word} · ${katakana ? letter.loanMeaning : letter.meaning}',
                  style: sectionTitle,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    SoundButton(letter.id, label: '글자 발음'),
                    SoundButton(
                      '${letter.id}-${katakana ? 'kata' : 'hira'}',
                      label: '단어 발음',
                    ),
                    FilledButton.tonalIcon(
                      icon: Icon(
                        widget.store.saved(letter.id, katakana)
                            ? Icons.star
                            : Icons.star_border,
                      ),
                      onPressed: () =>
                          widget.store.saveKana(letter.id, katakana),
                      label: Text(
                        widget.store.saved(letter.id, katakana) ? '저장됨' : '저장',
                      ),
                    ),
                  ],
                ),
                if (letter.hira == 'を' || letter.hira == 'ん')
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      letter.hira == 'ん'
                          ? 'ん/ン은 보통 단어 첫머리에 오지 않아요.'
                          : katakana
                          ? 'ヲタク는 オタク를 변형한 표기예요.'
                          : 'を는 목적어 뒤에 붙는 조사로 주로 사용해요.',
                      style: caption,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await Device.stop();
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.store.course.kana.where((letter) {
      return (!savedOnly || widget.store.saved(letter.id, kata)) &&
          (query.isEmpty ||
              [
                kata ? letter.kata : letter.hira,
                kata ? letter.loan : letter.word,
                kata ? letter.loanMeaning : letter.meaning,
                letter.reading,
              ].any((value) => value.contains(query)));
    }).toList();
    return ListView(
      key: const PageStorageKey('kana'),
      padding: pagePadding,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        const Text('가나 단어장', style: pageTitle),
        const SizedBox(height: 5),
        const Text('기본 글자 92자 · 글자와 예시 단어의 발음을 들어요.', style: caption),
        const SizedBox(height: 13),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('히라가나')),
            ButtonSegment(value: true, label: Text('가타카나')),
          ],
          selected: {kata},
          onSelectionChanged: (v) => setState(() => kata = v.single),
        ),
        const SizedBox(height: 10),
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            labelText: '글자·단어·뜻 검색',
          ),
          onChanged: (text) => setState(() => query = text.trim()),
        ),
        Row(
          children: [
            Expanded(child: Text('${visible.length}자', style: caption)),
            FilterChip(
              label: const Text('저장한 글자'),
              selected: savedOnly,
              onSelected: (v) => setState(() => savedOnly = v),
            ),
          ],
        ),
        if (visible.isEmpty)
          const Panel(child: Text('조건에 맞는 글자가 없어요.', style: caption))
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final width = (constraints.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final letter in visible)
                    SizedBox(
                      width: width,
                      child: Material(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: border),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => details(letter),
                          child: Padding(
                            padding: const EdgeInsets.all(9),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color: lilac,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    kata ? letter.kata : letter.hira,
                                    style: const TextStyle(
                                      color: purple,
                                      fontSize: 23,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        kata ? letter.loan : letter.word,
                                        style: const TextStyle(
                                          color: ink,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        kata
                                            ? letter.loanMeaning
                                            : letter.meaning,
                                        style: caption,
                                      ),
                                    ],
                                  ),
                                ),
                                if (widget.store.saved(letter.id, kata))
                                  const Icon(
                                    Icons.star,
                                    color: purple,
                                    size: 13,
                                    semanticLabel: '저장됨',
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

class PreferencesPage extends StatefulWidget {
  const PreferencesPage({super.key, required this.store, required this.alerts});
  final StudyStore store;
  final Alerts alerts;

  @override
  State<PreferencesPage> createState() => _PreferencesPageState();
}

class _PreferencesPageState extends State<PreferencesPage> {
  bool pending = false;
  String? notice;

  Future<void> run(Future<String?> Function() action) async {
    setState(() {
      pending = true;
      notice = null;
    });
    String? result;
    try {
      result = await action();
    } catch (_) {
      result = '설정을 적용할 수 없어요. 연결 상태를 확인한 뒤 다시 시도해 주세요.';
    }
    if (mounted) {
      setState(() {
        pending = false;
        notice = result;
      });
    }
  }

  Future<void> edit(QuizSlot slot) async {
    final minute = widget.store.time(slot) ?? slot.defaultMinute;
    final value = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (value != null && mounted) update(slot, value.hour * 60 + value.minute);
  }

  void update(QuizSlot slot, int? minute) {
    widget.store.setTime(slot, minute);
    if (widget.store.reminders) {
      unawaited(
        run(() async {
          await widget.alerts.sync();
          return '알림 시간을 저장했어요.';
        }),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    key: const PageStorageKey('preferences'),
    padding: pagePadding,
    children: [
      const Text('내 기록과 알림', style: pageTitle),
      const SizedBox(height: 13),
      RecentDays(store: widget.store),
      const SizedBox(height: 9),
      Panel(
        child: Text(
          '본학습 ${widget.store.finishedLessons}일차 완료 · 퀴즈 ${widget.store.finishedQuizzes}개',
          style: sectionTitle,
        ),
      ),
      const SizedBox(height: 21),
      const Text('퀴즈 알림', style: sectionTitle),
      const SizedBox(height: 4),
      const Text('한국 시간 · 알림별로 시간과 사용 여부를 정할 수 있어요.', style: caption),
      const SizedBox(height: 8),
      Panel(
        padding: const EdgeInsets.symmetric(horizontal: 9),
        child: Column(
          children: [
            for (final slot in QuizSlot.values)
              ListTile(
                leading: Icon(slot.icon, color: slot.foreground),
                title: Text('${slot.period} · ${slot.title}'),
                subtitle: Text(switch (widget.store.time(slot)) {
                  final int value => clockLabel(value),
                  null => '꺼짐',
                }),
                onTap: pending ? null : () => edit(slot),
                trailing: Switch(
                  value: widget.store.time(slot) != null,
                  onChanged: pending
                      ? null
                      : (value) =>
                            update(slot, value ? slot.defaultMinute : null),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (widget.alerts.connected)
        FilledButton(
          onPressed: pending
              ? null
              : () => run(() async {
                  final newValue = !widget.store.reminders;
                  final allowed = await widget.alerts.setEnabled(newValue);
                  return allowed
                      ? (newValue ? '예약 알림을 켰어요.' : '예약 알림을 껐어요.')
                      : '기기의 알림 권한을 확인해 주세요.';
                }),
          child: Text(widget.store.reminders ? '예약 알림 끄기' : '예약 알림 켜기'),
        )
      else
        const Text('이 빌드에서는 기기 시험 알림을 사용할 수 있어요.', style: caption),
      OutlinedButton.icon(
        onPressed: pending
            ? null
            : () => run(() async {
                final available = QuizSlot.values.where(
                  (slot) => widget.store.time(slot) != null,
                );
                final allowed = await widget.alerts.test(
                  available.isEmpty ? QuizSlot.morning : available.first,
                );
                return allowed
                    ? '알림창을 열어 시험 알림을 눌러 보세요.'
                    : '기기의 알림 권한을 허용해 주세요.';
              }),
        icon: const Icon(Icons.notifications_active_outlined),
        label: const Text('시험 알림 보내기'),
      ),
      if (notice case final message?) Text(message, style: caption),
      if (widget.store.storageError)
        const Text('최근 기록을 기기에 저장하지 못했어요.', style: caption),
      const SizedBox(height: 15),
      const Text(
        '일본어 연습 음성 · Open JTalk / HTS Voice Mei, MMDAgent Project Team · CC BY 3.0',
        style: caption,
      ),
    ],
  );
}
