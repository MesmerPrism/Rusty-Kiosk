package io.github.mesmerprism.questmicprobe;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.media.MediaRecorder;
import android.os.Bundle;
import android.os.SystemClock;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;
import java.util.concurrent.atomic.AtomicReference;

public final class ProbeActivity extends Activity {
    private record Arm(int source, boolean keyword, long deadline) {}
    private static final AtomicReference<Arm> pending = new AtomicReference<>();
    static volatile boolean windowFocused;
    private static final int REQUEST_PERMISSIONS = 1;
    private int requestedSource;
    private boolean requestedKeyword;
    private TextView status;

    static boolean arm(int source, boolean keyword) {
        if (ProbeService.active || (keyword && !KeywordDetector.available())) return false;
        pending.set(new Arm(source, keyword, SystemClock.elapsedRealtime() + 15_000));
        return true;
    }

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        LinearLayout form = new LinearLayout(this);
        form.setOrientation(LinearLayout.VERTICAL);
        form.setPadding(24, 24, 24, 24);
        status = new TextView(this);
        status.setText("Microphone check for up to 16 seconds. Only sample counts and levels are reported.");
        form.addView(status);
        addButton(form, "Check microphone", () -> start(MediaRecorder.AudioSource.MIC, true, false));
        addButton(form, "Check voice recognition input",
                () -> start(MediaRecorder.AudioSource.VOICE_RECOGNITION, true, false));
        if (KeywordDetector.available()) {
            addButton(form, "Listen for Hello world",
                    () -> start(MediaRecorder.AudioSource.MIC, true, true));
        }
        addButton(form, "Stop", () -> {
            stopService(new Intent(this, ProbeService.class));
            status.setText("Stop requested.");
        });
        addButton(form, "Show latest result", () -> status.setText(ProbeService.receipt));
        setContentView(form);
    }

    private void addButton(LinearLayout form, String label, Runnable action) {
        Button button = new Button(this);
        button.setText(label);
        button.setOnClickListener(view -> action.run());
        form.addView(button);
    }

    @Override protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        if (hasWindowFocus()) startArmed();
    }

    @Override public void onWindowFocusChanged(boolean focused) {
        super.onWindowFocusChanged(focused);
        windowFocused = focused;
        if (focused && status != null) {
            try {
                status.setText(ProbeService.receipt);
                startArmed();
            } catch (IllegalStateException error) {
                status.setText(error.getMessage());
            }
        }
    }

    private void startArmed() {
        Arm request = pending.getAndSet(null);
        if (request != null && request.deadline() >= SystemClock.elapsedRealtime()) {
            start(request.source(), false, request.keyword());
        }
    }

    private void start(int source, boolean ask, boolean keyword) {
        if (ProbeService.active) {
            status.setText("A microphone check is already running.");
            return;
        }
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED ||
                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            status.setText("Microphone and notification permissions are required.");
            if (ask) {
                requestedSource = source;
                requestedKeyword = keyword;
                requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO,
                        Manifest.permission.POST_NOTIFICATIONS}, REQUEST_PERMISSIONS);
            } else {
                ProbeService.reportStartFailure(source, "permissions-required");
            }
            return;
        }
        try {
            startForegroundService(new Intent(this, ProbeService.class).putExtra("source", source)
                    .putExtra("keyword", keyword));
            status.setText("Microphone check requested. Use Stop to end the check.");
        } catch (RuntimeException error) {
            ProbeService.reportStartFailure(source, error.getClass().getSimpleName());
            status.setText(ProbeService.receipt);
        }
    }

    @Override public void onRequestPermissionsResult(int code, String[] permissions, int[] grants) {
        super.onRequestPermissionsResult(code, permissions, grants);
        if (code == REQUEST_PERMISSIONS && hasWindowFocus()) start(requestedSource, false, requestedKeyword);
        else if (code == REQUEST_PERMISSIONS && status != null) {
            status.setText("Return to the probe and press Check to start.");
        }
    }
}
