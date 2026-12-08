package app.harunihongo.haru_nihongo;

import android.Manifest;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.res.AssetFileDescriptor;
import android.media.AudioAttributes;
import android.media.MediaPlayer;
import android.os.Build;
import android.os.Bundle;

import java.io.IOException;
import java.util.HashMap;
import java.util.Map;

import io.flutter.FlutterInjector;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

public final class MainActivity extends FlutterActivity {
    private static final String CHANNEL = "haru_quiz";
    private static final String PREVIEW = "app.harunihongo.daily.PREVIEW_QUIZ";
    private static final int PERMISSION_REQUEST = 810;
    private MethodChannel bridge;
    private MethodChannel.Result permissionReply;
    private Map<String, String> pendingPreview;
    private boolean previewReady;
    private MediaPlayer player;

    @Override
    protected void onCreate(Bundle state) {
        pendingPreview = readPreview(getIntent());
        super.onCreate(state);
    }

    @Override
    public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        NotificationChannel channel = new NotificationChannel(
            CHANNEL, "하루 일본어 퀴즈", NotificationManager.IMPORTANCE_DEFAULT);
        getSystemService(NotificationManager.class).createNotificationChannel(channel);
        bridge = new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "haru/device");
        bridge.setMethodCallHandler((call, reply) -> {
            switch (call.method) {
                case "permission":
                    requestNotificationPermission(reply);
                    break;
                case "initialPreview":
                    previewReady = true;
                    reply.success(pendingPreview);
                    pendingPreview = null;
                    break;
                case "preview":
                    showPreview(call.argument("slot"), call.argument("date"), reply);
                    break;
                case "play":
                    play(call.argument("asset"), reply);
                    break;
                case "stop":
                    stop();
                    reply.success(null);
                    break;
                default:
                    reply.notImplemented();
            }
        });
    }

    private void requestNotificationPermission(MethodChannel.Result reply) {
        if (Build.VERSION.SDK_INT < 33
            || checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
            reply.success(getSystemService(NotificationManager.class).areNotificationsEnabled());
            return;
        }
        if (permissionReply != null) {
            reply.success(false);
            return;
        }
        permissionReply = reply;
        requestPermissions(new String[] {Manifest.permission.POST_NOTIFICATIONS}, PERMISSION_REQUEST);
    }

    @Override
    public void onRequestPermissionsResult(int code, String[] permissions, int[] results) {
        super.onRequestPermissionsResult(code, permissions, results);
        if (code == PERMISSION_REQUEST && permissionReply != null) {
            permissionReply.success(results.length > 0 && results[0] == PackageManager.PERMISSION_GRANTED);
            permissionReply = null;
        }
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        Map<String, String> payload = readPreview(intent);
        if (payload == null) return;
        if (previewReady) {
            bridge.invokeMethod("openQuiz", payload);
        } else {
            pendingPreview = payload;
        }
    }

    private Map<String, String> readPreview(Intent intent) {
        if (intent == null || !PREVIEW.equals(intent.getAction())) return null;
        Map<String, String> payload = new HashMap<>();
        payload.put("type", "quiz");
        payload.put("slot", intent.getStringExtra("slot"));
        payload.put("date", intent.getStringExtra("date"));
        intent.setAction(null);
        return payload;
    }

    private void showPreview(String slot, String date, MethodChannel.Result reply) {
        NotificationManager manager = getSystemService(NotificationManager.class);
        if (!manager.areNotificationsEnabled()) {
            reply.error("PERMISSION", "Notifications are disabled", null);
            return;
        }
        String title;
        if ("morning".equals(slot)) title = "아침 회상 카드";
        else if ("noon".equals(slot)) title = "점심 듣기 퀴즈";
        else if ("evening".equals(slot)) title = "저녁 상황 말하기";
        else {
            reply.error("SLOT", "Unknown quiz slot", null);
            return;
        }
        Intent open = new Intent(this, MainActivity.class)
            .setAction(PREVIEW)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP
                | Intent.FLAG_ACTIVITY_SINGLE_TOP)
            .putExtra("slot", slot)
            .putExtra("date", date);
        PendingIntent content = PendingIntent.getActivity(this, slot.hashCode(), open,
            PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        Notification notification = new Notification.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_quiz_notification)
            .setContentTitle(title)
            .setContentText("시험 알림 · 탭해서 오늘 퀴즈 열기")
            .setContentIntent(content)
            .setAutoCancel(true)
            .build();
        manager.notify("test-" + slot, 1, notification);
        reply.success(null);
    }

    private void play(String asset, MethodChannel.Result reply) {
        if (asset == null || !asset.matches("[a-z0-9-]+")) {
            reply.error("AUDIO", "Invalid clip", null);
            return;
        }
        stop();
        try {
            String key = FlutterInjector.instance().flutterLoader()
                .getLookupKeyForAsset("assets/audio/" + asset + ".mp3");
            try (AssetFileDescriptor file = getAssets().openFd(key)) {
                player = new MediaPlayer();
                player.setAudioAttributes(new AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build());
                player.setDataSource(file.getFileDescriptor(), file.getStartOffset(), file.getLength());
                player.setOnPreparedListener(ready -> { if (player == ready) ready.start(); });
                player.setOnCompletionListener(done -> { if (player == done) stop(); });
                player.setOnErrorListener((failed, what, extra) -> {
                    if (player == failed) stop();
                    return true;
                });
                player.prepareAsync();
            }
            reply.success(null);
        } catch (IOException | IllegalArgumentException | IllegalStateException error) {
            stop();
            reply.error("AUDIO", "Could not play the bundled clip", null);
        }
    }

    private void stop() {
        if (player != null) {
            MediaPlayer current = player;
            player = null;
            current.release();
        }
    }

    @Override
    protected void onStop() {
        stop();
        super.onStop();
    }
}
