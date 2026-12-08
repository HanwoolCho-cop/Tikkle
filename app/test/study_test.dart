import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haru_nihongo/study.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'notification opens the matching slot and replaces dates in the past',
    () {
      const today = '2026-12-08';
      final past = QuizLink.parse({
        'type': 'quiz',
        'date': '2026-12-07',
        'slot': 'noon',
      }, today: today);
      expect(past?.slot, QuizSlot.noon);
      expect(past?.date, today);
      expect(
        QuizLink.parse({
          'type': 'quiz',
          'date': '2026-12-09',
          'slot': 'noon',
        }, today: today),
        isNull,
      );
      expect(
        QuizLink.parse({
          'type': 'unknown',
          'date': today,
          'slot': 'noon',
        }, today: today),
        isNull,
      );
    },
  );

  test('today uses the Korean date on the UTC day boundary', () {
    expect(studyDate(DateTime.utc(2026, 12, 7, 14, 59)), '2026-12-07');
    expect(studyDate(DateTime.utc(2026, 12, 7, 15)), '2026-12-08');
  });

  test(
    'quiz progress resumes and completion is separate from the lesson',
    () async {
      final course = await Course.load();
      String? recorded;
      Future<void> write(String value) async => recorded = value;
      final store = StudyStore(course, write, {}, date: () => '2026-12-08');
      final lesson = course.lessons.first;
      const quiz = QuizLink(QuizSlot.noon, '2026-12-08');

      expect(course.kana.length, 46);
      expect(course.lessons.length, 7);
      expect(store.lessonFor(quiz).id, lesson.id);
      store.updateQuiz(quiz, const QuizDraft(choice: '낮 인사', revealed: true));
      store.finishUnit(lesson, 0);
      await store.flushed();
      final initial = jsonDecode(recorded!) as Json;
      final resumed = StudyStore(
        course,
        write,
        initial,
        date: () => '2026-12-08',
      );

      expect(resumed.draft(quiz).choice, '낮 인사');
      expect(resumed.nextUnit(lesson), 1);
      resumed.finishQuiz(quiz);
      resumed.finishQuiz(quiz);
      expect(resumed.finishedQuizzes, 1);
      expect(resumed.hasStudied(quiz.date), isTrue);
      expect(resumed.finishedLessons, 0);
      for (var i = 1; i < Course.units.length; i++) {
        resumed.finishUnit(lesson, i);
      }
      expect(resumed.finishedLessons, 1);
      expect(resumed.activeLesson.id, course.lessons[1].id);
      expect(resumed.lessonFor(quiz).id, lesson.id);
      await resumed.flushed();
    },
  );
}
