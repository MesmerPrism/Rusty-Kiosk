package io.github.mesmerprism.questmicprobe;

import android.Manifest;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.pm.ServiceInfo;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.AudioRecordingConfiguration;
import android.media.AudioTimestamp;
import android.media.MediaRecorder;
import android.os.IBinder;
import android.os.SystemClock;
import org.json.JSONException;
import org.json.JSONObject;

public final class ProbeService extends Service {
    private static final int RATE = 48_000;
    private static final long DURATION_MS = 16_000;
    private static final long KEYWORD_DURATION_MS = 45_000;
    private static final String STOP = "io.github.mesmerprism.questmicprobe.STOP";
    private static final String CHANNEL = "microphone-probe";
    private static final Object recorderStart = new Object();
    private static ProbeService current;
    static volatile boolean active;
    static volatile String receipt = "{\"state\":\"idle\"}";
    private volatile boolean stopped;

    static void signalStop() {
        synchronized (recorderStart) {
            if (current != null) current.stopped = true;
        }
    }

    @Override public int onStartCommand(Intent intent, int flags, int startId) {
        if (intent != null && STOP.equals(intent.getAction())) {
            signalStop();
            if (!active) stopSelf();
            return START_NOT_STICKY;
        }
        if (active) return START_NOT_STICKY;
        int source = intent == null ? -1 : intent.getIntExtra("source", -1);
        if (source != MediaRecorder.AudioSource.MIC && source != MediaRecorder.AudioSource.VOICE_RECOGNITION) {
            stopSelf();
            return START_NOT_STICKY;
        }
        boolean keyword = intent.getBooleanExtra("keyword", false);
        if (keyword && !KeywordDetector.available()) {
            reportStartFailure(source, "Offline keyword assets are not installed");
            stopSelf();
            return START_NOT_STICKY;
        }
        synchronized (recorderStart) {
            try {
                startForeground(1, notification(keyword), ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE);
            } catch (RuntimeException error) {
                reportStartFailure(source, error.getClass().getSimpleName());
                stopSelf();
                return START_NOT_STICKY;
            }
            current = this;
            active = true;
        }
        new Thread(() -> capture(source, keyword), "Quest microphone probe").start();
        return START_NOT_STICKY;
    }

    private Notification notification(boolean keyword) {
        NotificationManager manager = getSystemService(NotificationManager.class);
        manager.createNotificationChannel(new NotificationChannel(CHANNEL, "Microphone check",
                NotificationManager.IMPORTANCE_LOW));
        PendingIntent stop = PendingIntent.getService(this, 0,
                new Intent(this, ProbeService.class).setAction(STOP), PendingIntent.FLAG_IMMUTABLE);
        return new Notification.Builder(this, CHANNEL)
                .setContentTitle("Quest microphone check")
                .setContentText(keyword ? "Listening for Hello world" : "Measuring live input levels")
                .setSmallIcon(android.R.drawable.ic_btn_speak_now)
                .addAction(new Notification.Action.Builder(null, "Stop", stop).build())
                .setOngoing(true)
                .build();
    }

    private void capture(int source, boolean keyword) {
        long started = SystemClock.elapsedRealtime();
        long nextReport = started;
        long firstFrame = -1;
        long lastFrame = -1;
        SignalStats focused = new SignalStats();
        SignalStats background = new SignalStats();
        String errorName = "";
        AudioRecord recorder = null;
        KeywordDetector detector = null;
        KeywordWindow keywordWindow = new KeywordWindow();
        boolean modelLoaded = false;
        try {
            if (stopped) return;
            if (keyword) {
                detector = new KeywordDetector(this);
                modelLoaded = true;
            }
            synchronized (recorderStart) {
                if (stopped) return;
                if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                    throw new SecurityException("Microphone permission is required");
                }
                int minBuffer = AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO,
                        AudioFormat.ENCODING_PCM_16BIT);
                if (minBuffer <= 0) throw new IllegalStateException("PCM format unavailable");
                recorder = new AudioRecord.Builder().setAudioSource(source)
                        .setAudioFormat(new AudioFormat.Builder().setSampleRate(RATE)
                                .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                                .setChannelMask(AudioFormat.CHANNEL_IN_MONO).build())
                        .setBufferSizeInBytes(Math.max(minBuffer, RATE / 5)).build();
                recorder.startRecording();
                if (recorder.getRecordingState() != AudioRecord.RECORDSTATE_RECORDING) {
                    throw new IllegalStateException("Recorder did not start");
                }
            }
            short[] pcm = new short[960];
            AudioTimestamp timestamp = new AudioTimestamp();
            long deadline = SystemClock.elapsedRealtime() + (keyword ? KEYWORD_DURATION_MS : DURATION_MS);
            while (!stopped && SystemClock.elapsedRealtime() < deadline) {
                int count = recorder.read(pcm, 0, pcm.length, AudioRecord.READ_NON_BLOCKING);
                if (count < 0) throw new IllegalStateException("AudioRecord read " + count);
                if (count > 0) {
                    AudioRecordingConfiguration config = recorder.getActiveRecordingConfiguration();
                    boolean windowFocused = ProbeActivity.windowFocused;
                    Boolean silenced = config == null ? null : config.isClientSilenced();
                    SignalStats stats = windowFocused ? focused : background;
                    stats.add(pcm, count, silenced);
                    if (detector != null) {
                        KeywordWindow.Decision decision = keywordWindow.observe(silenced, windowFocused);
                        if (decision == KeywordWindow.Decision.RESET_AND_FEED ||
                                decision == KeywordWindow.Decision.RESET_AND_SKIP) {
                            detector.reset();
                        }
                        if ((decision == KeywordWindow.Decision.FEED ||
                                decision == KeywordWindow.Decision.RESET_AND_FEED) &&
                                detector.accept(pcm, count)) {
                            stats.detectKeyword(SystemClock.elapsedRealtime() - started);
                        }
                    }
                    if (recorder.getTimestamp(timestamp, AudioTimestamp.TIMEBASE_MONOTONIC) == AudioRecord.SUCCESS) {
                        if (firstFrame < 0) firstFrame = timestamp.framePosition;
                        lastFrame = timestamp.framePosition;
                    }
                }
                long now = SystemClock.elapsedRealtime();
                if (now >= nextReport) {
                    report("running", source, now - started, firstFrame, lastFrame, focused, background, modelLoaded, "");
                    nextReport = now + 1000;
                }
                SystemClock.sleep(10);
            }
        } catch (RuntimeException | LinkageError error) {
            errorName = error.getClass().getSimpleName() + ": " + error.getMessage();
        } finally {
            if (recorder != null) {
                try {
                    recorder.release();
                } catch (RuntimeException error) {
                    errorName = errorName.isEmpty() ? "release: " + error.getMessage()
                            : errorName + "; release: " + error.getMessage();
                }
            }
            if (detector != null) {
                try {
                    detector.close();
                } catch (RuntimeException | LinkageError error) {
                    errorName = errorName.isEmpty() ? "keyword release: " + error.getMessage()
                            : errorName + "; keyword release: " + error.getMessage();
                }
            }
            report(errorName.isEmpty() ? (stopped ? "stopped" : "finished") : "error", source,
                    SystemClock.elapsedRealtime() - started, firstFrame, lastFrame, focused, background, modelLoaded, errorName);
            stopForeground(STOP_FOREGROUND_REMOVE);
            stopSelf();
            synchronized (recorderStart) {
                if (current == this) {
                    current = null;
                    active = false;
                }
            }
        }
    }

    static void reportStartFailure(int source, String detail) {
        report("error", source, 0, -1, -1, new SignalStats(), new SignalStats(), false, detail);
    }

    private static void report(String state, int source, long elapsed, long firstFrame, long lastFrame,
                               SignalStats focused, SignalStats background, boolean modelLoaded, String error) {
        try {
            receipt = new JSONObject().put("state", state).put("source", source)
                    .put("elapsedMs", elapsed).put("sampleRate", RATE).put("keywordModelLoaded", modelLoaded)
                    .put("firstAudioFrame", firstFrame).put("lastAudioFrame", lastFrame)
                    .put("windowFocused", focused.toJson()).put("windowNotFocused", background.toJson())
                    .put("error", error).toString();
        } catch (JSONException failure) {
            throw new IllegalStateException(failure);
        }
    }

    @Override public void onDestroy() {
        synchronized (recorderStart) {
            stopped = true;
        }
        super.onDestroy();
    }
    @Override public IBinder onBind(Intent intent) { return null; }
}
