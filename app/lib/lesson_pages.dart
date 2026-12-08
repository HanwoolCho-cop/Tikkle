import 'dart:async';

import 'package:flutter/material.dart';

import 'alerts.dart';
import 'study.dart';
import 'ui.dart';

class QuizPage extends StatefulWidget {
  const QuizPage({
    super.key,
    required this.store,
    required this.link,
    required this.lesson,
    required this.onComplete,
    required this.onConfigureReminders,
  });
  final StudyStore store;
  final QuizLink link;
  final Lesson lesson;
  final VoidCallback onComplete;
  final VoidCallback onConfigureReminders;

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  late QuizDraft draft = widget.store.draft(widget.link);
  late bool complete = widget.store.quizDone(widget.link);
  QuizSlot get slot => widget.link.slot;

  void save(QuizDraft value) {
    setState(() => draft = value);
    widget.store.updateQuiz(widget.link, value);
  }

  void finish() {
    widget.store.finishQuiz(widget.link);
    widget.onComplete();
    setState(() => complete = true);
    unawaited(Device.stop());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(slot.title)),
    body: SafeArea(
      child: ListView(
        padding: pagePadding,
        children: [
          Text(
            '${slot.period} 퀴즈 · 약 2~3분',
            style: caption.copyWith(
              color: slot.foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          if (complete)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check_circle, color: slot.foreground, size: 35),
                  const SizedBox(height: 10),
                  const Text('오늘 학습에 기록했어요', style: pageTitle),
                  const SizedBox(height: 9),
                  const Text('아주 짧은 연습도 다음에 다시 떠올리는 데 쓰여요.', style: caption),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('홈으로 돌아가기'),
                  ),
                  if (widget.store.finishedQuizzes == 1 &&
                      !widget.store.reminders)
                    TextButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onConfigureReminders();
                      },
                      icon: const Icon(Icons.notifications_none),
                      label: const Text('매일 퀴즈 알림 설정'),
                    ),
                ],
              ),
            )
          else
            ...switch (slot) {
              QuizSlot.morning => morning(),
              QuizSlot.noon => listening(),
              QuizSlot.evening => speaking(),
            },
        ],
      ),
    ),
  );

  List<Widget> morning() {
    final letters = widget.lesson.letters;
    final card = letters[[1, 4, 0][draft.index.clamp(0, 2)]];
    return [
      Text('이 글자는 어떻게 읽을까요?', style: pageTitle),
      const SizedBox(height: 6),
      Text('카드 ${draft.index + 1} / 3 · 소리를 먼저 떠올려 보세요.', style: caption),
      const SizedBox(height: 17),
      CenterCard(
        tint: slot.background,
        japanese: card.hira,
        answer: draft.revealed ? card.reading : null,
      ),
      const SizedBox(height: 14),
      if (draft.revealed) ...[
        SoundButton(card.id, label: '글자 소리 듣기'),
        FilledButton(
          onPressed: draft.index >= 2
              ? finish
              : () => save(QuizDraft(index: draft.index + 1)),
          child: Text(draft.index >= 2 ? '퀴즈 완료' : '다음 카드'),
        ),
      ] else
        FilledButton(
          onPressed: () => save(QuizDraft(index: draft.index, revealed: true)),
          child: const Text('정답 보기'),
        ),
    ];
  }

  List<Widget> listening() {
    final lesson = widget.lesson;
    return [
      const Text('듣고 뜻을 골라 보세요', style: pageTitle),
      const SizedBox(height: 12),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SoundButton(lesson.listening.id),
            const SizedBox(height: 9),
            for (final option in lesson.choices)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: OutlinedButton(
                  onPressed: draft.choice != null
                      ? null
                      : () => save(QuizDraft(choice: option, revealed: true)),
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    minimumSize: const Size(0, 48),
                  ),
                  child: Text(
                    draft.revealed && option == lesson.listeningAnswer
                        ? '✓ $option'
                        : option,
                    style: TextStyle(
                      color: draft.revealed && option == lesson.listeningAnswer
                          ? purple
                          : ink,
                      fontWeight: option == draft.choice
                          ? FontWeight.w800
                          : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            if (draft.revealed) ...[
              const Divider(),
              Text(
                draft.choice == lesson.listeningAnswer
                    ? '맞았어요!'
                    : '정답은 ${lesson.listeningAnswer}예요.',
                style: sectionTitle,
              ),
              const SizedBox(height: 4),
              Text(
                '${lesson.listening.text} · ${lesson.listening.meaning}',
                style: caption,
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 13),
      if (draft.revealed)
        FilledButton(onPressed: finish, child: const Text('퀴즈 완료')),
    ];
  }

  List<Widget> speaking() {
    final phrase = widget.lesson.target;
    return [
      const Text('한 문장으로 말해 보세요', style: pageTitle),
      const SizedBox(height: 6),
      Text(
        phrase.situation,
        style: const TextStyle(fontSize: 17, color: ink, height: 1.5),
      ),
      const SizedBox(height: 15),
      if (draft.revealed) ...[
        CenterCard(
          tint: slot.background,
          japanese: phrase.text,
          answer: phrase.meaning,
        ),
        const SizedBox(height: 12),
        SoundButton(phrase.id, label: '예문 듣기'),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text('예문을 들은 뒤 화면을 보지 않고 한 번 더 말해 보세요.', style: caption),
        ),
        FilledButton(onPressed: finish, child: const Text('퀴즈 완료')),
      ] else ...[
        const Panel(
          child: Text('먼저 소리 내어 답해 보세요. 조용한 곳에서는 속으로 먼저 문장을 떠올려도 돼요.'),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => save(const QuizDraft(revealed: true)),
          child: const Text('예시 답 확인'),
        ),
      ],
    ];
  }
}

class LessonPage extends StatefulWidget {
  const LessonPage({super.key, required this.store, required this.lesson});
  final StudyStore store;
  final Lesson lesson;

  @override
  State<LessonPage> createState() => _LessonPageState();
}

class _LessonPageState extends State<LessonPage> {
  late int unit = widget.store.nextUnit(widget.lesson);
  bool revealed = false;
  bool courseDayComplete = false;

  void finishUnit() {
    widget.store.finishUnit(widget.lesson, unit);
    unawaited(Device.stop());
    setState(() {
      if (unit == Course.units.length - 1) {
        courseDayComplete = true;
      } else {
        unit++;
        revealed = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final lesson = widget.lesson;
    return Scaffold(
      appBar: AppBar(title: Text(lesson.title)),
      body: SafeArea(
        child: ListView(
          key: ValueKey(unit),
          padding: pagePadding,
          children: [
            Text(
              courseDayComplete ? '본학습 완료' : '소단원 ${unit + 1} / 6 · 약 5분',
              style: caption.copyWith(
                color: purple,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: widget.store.unitCount(lesson) / 6,
              minHeight: 7,
              borderRadius: BorderRadius.circular(6),
              semanticsLabel: '본학습 진행도',
            ),
            const SizedBox(height: 17),
            if (courseDayComplete) ...[
              const Text('오늘 본학습을 마쳤어요', style: pageTitle),
              const SizedBox(height: 8),
              Text(lesson.goal, style: caption),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('홈으로 돌아가기'),
              ),
            ] else ...[
              Text(Course.units[unit], style: pageTitle),
              const SizedBox(height: 12),
              ...parts(lesson),
              const SizedBox(height: 15),
              FilledButton(
                onPressed: (unit == 3 || unit == 4 || unit == 5) && !revealed
                    ? null
                    : finishUnit,
                child: Text(
                  unit == Course.units.length - 1 ? '본학습 완료' : '이 소단원 완료',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> parts(Lesson lesson) {
    final phrase = lesson.target;
    switch (unit) {
      case 0:
        return [
          Panel(
            child: Text(
              phrase.situation,
              style: TextStyle(color: ink, height: 1.5, fontSize: 17),
            ),
          ),
          const SizedBox(height: 9),
          const Text(
            '어떤 상황인지 읽고 인사를 들어 보세요. 한국어 뜻을 떠올린 다음 예문과 대조해요.',
            style: caption,
          ),
          SoundButton(phrase.id, label: '인사 들어보기'),
          Text(phrase.meaning, style: sectionTitle),
        ];
      case 1:
        return [
          const Text('글자를 한 개씩 눌러 소리를 듣고, 순서를 바꿔 다시 읽어 보세요.', style: caption),
          const SizedBox(height: 9),
          Panel(
            child: Column(
              children: [
                for (final card in lesson.letters)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(card.hira, style: sectionTitle),
                    subtitle: Text(
                      '${card.reading} · ${card.word} (${card.meaning})',
                    ),
                    trailing: SoundButton(card.id, label: '듣기'),
                  ),
              ],
            ),
          ),
        ];
      case 2:
        return [
          CenterCard(
            tint: lilac,
            japanese: phrase.text,
            answer: phrase.meaning,
          ),
          const SizedBox(height: 9),
          const Text(
            '한 번 듣고, 두 번째는 소리 내어 따라 해요. 세 번째는 예문을 가리고 같은 표현을 말해 보세요.',
            style: caption,
          ),
          SoundButton(phrase.id, label: '예문 다시 듣기'),
        ];
      case 3:
        return [
          Text(phrase.meaning, style: sectionTitle),
          const SizedBox(height: 9),
          const Text(
            '일본어를 떠올리고 나서 예문을 확인하세요. 문장을 끝까지 기억하기 어렵다면 첫 음절부터 떠올려도 좋아요.',
            style: caption,
          ),
          ...reveal(phrase),
        ];
      case 4:
        return [
          Text(phrase.situation, style: sectionTitle),
          const SizedBox(height: 8),
          const Text('한 번 말한 뒤, 대상이 다른 사람이라고 생각하고 다시 말해 보세요.', style: caption),
          ...reveal(phrase),
        ];
      default:
        return [
          Text(lesson.goal, style: sectionTitle),
          const SizedBox(height: 8),
          const Text(
            '상황을 읽고 한 문장을 말해 보세요. 예문과 뜻을 확인하면 오늘 학습을 마칠 수 있어요.',
            style: caption,
          ),
          ...reveal(phrase),
        ];
    }
  }

  List<Widget> reveal(Phrase phrase) => [
    const SizedBox(height: 12),
    if (revealed) ...[
      CenterCard(tint: lilac, japanese: phrase.text, answer: phrase.meaning),
      SoundButton(phrase.id, label: '예문 듣기'),
    ] else
      OutlinedButton(
        onPressed: () => setState(() => revealed = true),
        child: const Text('예문 확인'),
      ),
  ];
}

class CenterCard extends StatelessWidget {
  const CenterCard({
    super.key,
    required this.tint,
    required this.japanese,
    this.answer,
  });
  final Color tint;
  final String japanese;
  final String? answer;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(17),
    constraints: const BoxConstraints(minHeight: 120),
    decoration: BoxDecoration(
      color: tint,
      borderRadius: BorderRadius.circular(20),
    ),
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          japanese,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 29,
            fontWeight: FontWeight.w800,
            color: ink,
          ),
        ),
        if (answer case final value?) ...[
          const SizedBox(height: 9),
          Semantics(
            liveRegion: true,
            child: Text(
              value,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: purple,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
