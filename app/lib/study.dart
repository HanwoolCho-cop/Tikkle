import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef Json = Map<String, dynamic>;

enum QuizSlot {
  morning('아침', '회상 카드', 480),
  noon('점심', '짧은 듣기', 750),
  evening('저녁', '상황 말하기', 1230);

  const QuizSlot(this.period, this.title, this.defaultMinute);
  final String period;
  final String title;
  final int defaultMinute;

  static QuizSlot? parse(Object? value) {
    for (final slot in values) {
      if (slot.name == value) return slot;
    }
    return null;
  }
}

String studyDate([DateTime? at]) => (at ?? DateTime.now())
    .toUtc()
    .add(const Duration(hours: 9))
    .toIso8601String()
    .substring(0, 10);

class QuizLink {
  const QuizLink(this.slot, this.date);
  final QuizSlot slot;
  final String date;

  static QuizLink? parse(Map<Object?, Object?> data, {String? today}) {
    final slot = QuizSlot.parse(data['slot']);
    final date = data['date'];
    if (data['type'] != 'quiz' || slot == null || date is! String) return null;
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) return null;
    final current = today ?? studyDate();
    if (date.compareTo(current) > 0) return null;
    return QuizLink(slot, current);
  }

  Map<String, String> toMap() => {
    'type': 'quiz',
    'slot': slot.name,
    'date': date,
  };
}

class Kana {
  Kana(Json data)
    : id = data['id'] as String,
      hira = data['hira'] as String,
      kata = data['kata'] as String,
      reading = data['reading'] as String,
      word = data['word'] as String,
      meaning = data['meaning'] as String,
      loan = data['loan'] as String,
      loanMeaning = data['loanMeaning'] as String;

  final String id, hira, kata, reading, word, meaning, loan, loanMeaning;
}

class Phrase {
  Phrase(this.id, Json data)
    : text = data['text'] as String,
      meaning = data['meaning'] as String,
      situation = data['situation'] as String;

  final String id, text, meaning, situation;
}

class Lesson {
  Lesson(Json data, Map<String, Kana> kana, Map<String, Phrase> phrases)
    : id = data['id'] as String,
      title = data['title'] as String,
      goal = data['goal'] as String,
      letters = (data['letters'] as List)
          .map((id) => kana[id]!)
          .toList(growable: false),
      target = phrases[data['target']]!,
      listening = phrases[data['listening']]!,
      listeningAnswer = data['listeningAnswer'] as String,
      choices = (data['listeningChoices'] as List).cast<String>();

  final String id, title, goal, listeningAnswer;
  final List<Kana> letters;
  final Phrase target, listening;
  final List<String> choices;
}

class Course {
  Course(Json data) {
    kana = [
      for (final entry in (data['kana'] as List).cast<Json>()) Kana(entry),
    ];
    final letters = {for (final letter in kana) letter.id: letter};
    final phrases = (data['phrases'] as Json).map(
      (id, raw) => MapEntry(id, Phrase(id, raw as Json)),
    );
    lessons = [
      for (final item in (data['lessons'] as List).cast<Json>())
        Lesson(item, letters, phrases),
    ];
  }

  late final List<Kana> kana;
  late final List<Lesson> lessons;
  static const units = [
    '상황 파악',
    '글자와 표현',
    '듣고 따라 하기',
    '기억에서 꺼내기',
    '상황 바꿔 말하기',
    '오늘의 확인',
  ];

  static Future<Course> load() async => Course(
    jsonDecode(await rootBundle.loadString('assets/course.json')) as Json,
  );
}

class QuizDraft {
  const QuizDraft({this.index = 0, this.revealed = false, this.choice});
  final int index;
  final bool revealed;
  final String? choice;

  QuizDraft.fromJson(Json data)
    : index = data['index'] as int? ?? 0,
      revealed = data['revealed'] as bool? ?? false,
      choice = data['choice'] as String?;

  Json toJson() => {'index': index, 'revealed': revealed, 'choice': choice};
}

class StudyStore extends ChangeNotifier {
  StudyStore(this.course, this._write, Json saved, {String Function()? date})
    : _date = date ?? studyDate {
    _units.addAll(
      (saved['units'] as Json? ?? {}).map(
        (id, value) => MapEntry(id, (value as List).cast<int>().toSet()),
      ),
    );
    _quizDays.addAll((saved['quizDays'] as Json? ?? {}).cast<String, String>());
    _drafts.addAll(
      (saved['drafts'] as Json? ?? {}).map(
        (id, value) => MapEntry(id, QuizDraft.fromJson(value as Json)),
      ),
    );
    _completed.addAll((saved['completed'] as List? ?? []).cast<String>());
    _studied.addAll((saved['studied'] as List? ?? []).cast<String>());
    _saved.addAll((saved['kana'] as List? ?? []).cast<String>());
    for (final slot in QuizSlot.values) {
      final times = saved['times'] as Json? ?? {};
      _times[slot] = times.containsKey(slot.name)
          ? times[slot.name] as int?
          : slot.defaultMinute;
    }
    reminders = saved['reminders'] == true;
    installation = saved['installation'] as String?;
  }

  static const storageKey = 'haru.learning.v1';
  final Course course;
  final Future<void> Function(String) _write;
  final String Function() _date;
  final _units = <String, Set<int>>{};
  final _quizDays = <String, String>{};
  final _drafts = <String, QuizDraft>{};
  final _completed = <String>{};
  final _studied = <String>{};
  final _saved = <String>{};
  final _times = <QuizSlot, int?>{};
  Future<void> _writes = Future.value();
  bool storageError = false, reminders = false;
  String? installation;

  String get today => _date();
  Lesson get activeLesson => course.lessons.firstWhere(
    (lesson) => unitCount(lesson) < Course.units.length,
    orElse: () => course.lessons.last,
  );
  int unitCount(Lesson lesson) => _units[lesson.id]?.length ?? 0;
  bool unitDone(Lesson lesson, int index) =>
      _units[lesson.id]?.contains(index) ?? false;
  int get finishedLessons => course.lessons
      .where((day) => unitCount(day) == Course.units.length)
      .length;
  int get finishedQuizzes => _completed.length;
  bool hasStudied(String date) => _studied.contains(date);
  int? time(QuizSlot slot) => _times[slot];
  bool saved(String kanaId, bool katakana) =>
      _saved.contains(_saveKey(kanaId, katakana));

  static Future<StudyStore> load(Course course) async {
    final preferences = SharedPreferencesAsync();
    Future<void> write(String value) =>
        preferences.setString(storageKey, value);
    final stored = await preferences.getString(storageKey);
    if (stored == null) return StudyStore(course, write, {});
    try {
      return StudyStore(course, write, jsonDecode(stored) as Json);
    } on FormatException {
      return StudyStore(course, write, {})..storageError = true;
    } on TypeError {
      return StudyStore(course, write, {})..storageError = true;
    }
  }

  String _saveKey(String id, bool katakana) =>
      '$id|${katakana ? 'kata' : 'hira'}';
  String _quizKey(QuizLink link) => '${link.date}|${link.slot.name}';

  int nextUnit(Lesson lesson) {
    for (var i = 0; i < Course.units.length; i++) {
      if (!unitDone(lesson, i)) return i;
    }
    return 0;
  }

  void finishUnit(Lesson lesson, int unit) {
    _units.putIfAbsent(lesson.id, () => {}).add(unit);
    _studied.add(today);
    _save();
  }

  Lesson lessonFor(QuizLink link) {
    final id = _quizDays[link.date];
    if (id != null) {
      for (final lesson in course.lessons) {
        if (lesson.id == id) return lesson;
      }
    }
    final lesson = activeLesson;
    _quizDays[link.date] = lesson.id;
    _save();
    return lesson;
  }

  bool quizDone(QuizLink link) => _completed.contains(_quizKey(link));
  QuizDraft draft(QuizLink link) =>
      _drafts[_quizKey(link)] ?? const QuizDraft();

  void updateQuiz(QuizLink link, QuizDraft draft) {
    _drafts[_quizKey(link)] = draft;
    _save();
  }

  void finishQuiz(QuizLink link) {
    final key = _quizKey(link);
    _completed.add(key);
    _studied.add(link.date);
    _drafts.remove(key);
    _save();
  }

  List<QuizLink> get recentCompletions {
    final cutoff = studyDate(DateTime.now().subtract(const Duration(days: 7)));
    return [
      for (final key in _completed)
        if (key.split('|') case [final date, final name])
          if (date.compareTo(cutoff) >= 0 && QuizSlot.parse(name) != null)
            QuizLink(QuizSlot.parse(name)!, date),
    ];
  }

  void saveKana(String id, bool katakana) {
    final key = _saveKey(id, katakana);
    if (!_saved.remove(key)) _saved.add(key);
    _save();
  }

  void setTime(QuizSlot slot, int? minute) {
    _times[slot] = minute;
    _save();
  }

  void setReminders(bool enabled, {String? device}) {
    reminders = enabled;
    installation = device ?? installation;
    _save();
  }

  Json get schedule => {
    'morning_minute': time(QuizSlot.morning),
    'noon_minute': time(QuizSlot.noon),
    'evening_minute': time(QuizSlot.evening),
  };

  Future<void> flushed() => _writes;

  void _save() {
    final snapshot = jsonEncode({
      'units': _units.map((id, units) => MapEntry(id, units.toList())),
      'quizDays': _quizDays,
      'drafts': _drafts.map((id, draft) => MapEntry(id, draft.toJson())),
      'completed': _completed.toList(),
      'studied': _studied.toList(),
      'kana': _saved.toList(),
      'times': _times.map((slot, value) => MapEntry(slot.name, value)),
      'reminders': reminders,
      'installation': installation,
    });
    _writes = _writes.then((_) async {
      final failed = storageError;
      try {
        await _write(snapshot);
        storageError = false;
      } catch (_) {
        storageError = true;
      }
      if (failed != storageError) notifyListeners();
    });
    notifyListeners();
  }
}
