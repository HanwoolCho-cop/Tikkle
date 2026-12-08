import 'dart:async';
import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'study.dart';

class Device {
  static const channel = MethodChannel('haru/device');

  static Future<void> play(String asset) =>
      channel.invokeMethod<void>('play', {'asset': asset});
  static Future<void> stop() => channel.invokeMethod<void>('stop');
  static Future<bool> permission() async =>
      await channel.invokeMethod<bool>('permission') ?? false;
}

class Alerts {
  Alerts(this.store);
  final StudyStore store;
  FirebaseMessaging? _firebase;
  String? _fid;
  SupabaseClient? _supabase;
  final _links = StreamController<QuizLink>.broadcast();
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Future<void> _remoteChanges = Future.value();

  Stream<QuizLink> get links => _links.stream;
  bool get connected => _firebase != null && _supabase != null;

  Future<void> initialize() async {
    Device.channel.setMethodCallHandler((call) async {
      if (call.method == 'openQuiz' && call.arguments is Map) {
        _handle((call.arguments as Map).cast<Object?, Object?>());
      }
    });
    const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    if (supabaseUrl.isEmpty || supabaseKey.isEmpty) return;

    try {
      await Firebase.initializeApp();
      _firebase = FirebaseMessaging.instance;
      await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
      _supabase = Supabase.instance.client;
      _subscriptions.add(
        FirebaseMessaging.onMessageOpenedApp.listen(
          (message) => _handle(message.data),
        ),
      );
      _subscriptions.add(
        _firebase!.onRegistered.listen((fid) {
          if (_fid == fid) return;
          _fid = fid;
          if (store.reminders) {
            unawaited(sync().catchError((Object _) {}));
          }
        }, onError: (Object _) {}),
      );
    } catch (_) {
      _firebase = null;
      _supabase = null;
    }
  }

  Future<QuizLink?> initialLink() async {
    final preview = await Device.channel.invokeMapMethod<Object?, Object?>(
      'initialPreview',
    );
    if (preview != null) return QuizLink.parse(preview);
    try {
      final message = await _firebase?.getInitialMessage();
      return message == null ? null : QuizLink.parse(message.data);
    } catch (_) {
      return null;
    }
  }

  void _handle(Map<Object?, Object?> payload) {
    final link = QuizLink.parse(payload);
    if (link != null && !_links.isClosed) _links.add(link);
  }

  Future<bool> test(QuizSlot slot) async {
    if (!await Device.permission()) return false;
    await Device.channel.invokeMethod<void>(
      'preview',
      QuizLink(slot, store.today).toMap(),
    );
    return true;
  }

  Future<bool> setEnabled(bool enabled) async {
    if (!connected) return false;
    if (enabled && !await Device.permission()) return false;
    await _serialize(() async {
      if (enabled) {
        final device = store.installation ?? _deviceId();
        store.setReminders(false, device: device);
        await store.flushed();
        await _saveRegistration(device, true);
        store.setReminders(true);
        await _sendCompleted();
      } else {
        final device = store.installation;
        final user = _supabase!.auth.currentUser?.id;
        if (device != null && user != null) {
          await _supabase!
              .from('quiz_devices')
              .update({'enabled': false})
              .eq('id', device)
              .eq('user_id', user);
        }
        store.setReminders(false);
        _fid = null;
        unawaited(_firebase!.unregister().catchError((Object _) {}));
      }
      await store.flushed();
    });
    return true;
  }

  Future<void> sync() => _serialize(() async {
    if (!connected || _supabase!.auth.currentUser == null) return;
    await _sendCompleted();
    if (store.reminders && store.installation != null) {
      await _saveRegistration(store.installation!, true);
    }
  });

  Future<void> syncCompleted() => _serialize(() async {
    if (connected) await _sendCompleted();
  });

  Future<void> _serialize(Future<void> Function() action) {
    final pending = _remoteChanges.then((_) => action());
    _remoteChanges = pending.catchError((Object _) {});
    return pending;
  }

  Future<void> _saveRegistration(String device, bool enabled) async {
    final auth = _supabase!.auth;
    final user = auth.currentUser ?? (await auth.signInAnonymously()).user;
    if (user == null) throw StateError('Could not start the device session');
    final fid = _fid ?? await _register();
    if (fid.isEmpty) throw StateError('FCM registration is unavailable');
    await _supabase!.from('quiz_devices').upsert({
      'id': device,
      'user_id': user.id,
      'fcm_fid': fid,
      'enabled': enabled,
      ...store.schedule,
    }, onConflict: 'id');
  }

  Future<String> _register() async {
    final messaging = _firebase!;
    final registered = messaging.onRegistered.first.timeout(
      const Duration(seconds: 20),
    );
    final result = await Future.wait<Object?>([
      registered,
      messaging.register(),
    ]);
    return result.first as String;
  }

  Future<void> _sendCompleted() async {
    final user = _supabase!.auth.currentUser;
    final completed = store.recentCompletions;
    if (user == null || completed.isEmpty) return;
    await _supabase!
        .from('quiz_completions')
        .upsert(
          [
            for (final item in completed)
              {
                'user_id': user.id,
                'quiz_date': item.date,
                'slot': item.slot.name,
              },
          ],
          onConflict: 'user_id,quiz_date,slot',
          ignoreDuplicates: true,
        );
  }

  static String _deviceId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Future<void> dispose() async {
    Device.channel.setMethodCallHandler(null);
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _links.close();
  }
}
