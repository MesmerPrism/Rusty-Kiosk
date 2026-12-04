package io.github.mesmerprism.questmicprobe;

import android.content.ContentProvider;
import android.content.ContentValues;
import android.content.Intent;
import android.database.Cursor;
import android.media.MediaRecorder;
import android.net.Uri;
import android.os.Binder;
import android.os.Bundle;

/** Fixed debug commands on an already authorized ADB transport. */
public final class ProbeOperator extends ContentProvider {
    @Override public boolean onCreate() { return true; }

    @Override public Bundle call(String method, String argument, Bundle extras) {
        if (Binder.getCallingUid() != 2000) throw new SecurityException("ADB shell required");
        if (argument != null || (extras != null && !extras.isEmpty())) {
            throw new IllegalArgumentException("The probe does not accept arguments");
        }
        Bundle result = new Bundle();
        switch (method) {
            case "arm-mic":
                result.putBoolean("armed", ProbeActivity.arm(MediaRecorder.AudioSource.MIC, false));
                break;
            case "arm-voice":
                result.putBoolean("armed", ProbeActivity.arm(MediaRecorder.AudioSource.VOICE_RECOGNITION, false));
                break;
            case "arm-keyword":
                result.putBoolean("armed", ProbeActivity.arm(MediaRecorder.AudioSource.MIC, true));
                break;
            case "keyword-self-test":
                result.putBoolean("started", KeywordSelfTest.start(getContext()));
                break;
            case "keyword-self-test-status":
                result.putString("receipt", KeywordSelfTest.receipt);
                break;
            case "stop":
                result.putBoolean("stopRequested", getContext().stopService(new Intent(getContext(), ProbeService.class)));
                break;
            case "status":
                result.putString("receipt", ProbeService.receipt);
                break;
            default:
                throw new IllegalArgumentException("Unknown probe command");
        }
        return result;
    }

    @Override public Cursor query(Uri uri, String[] projection, String selection, String[] args, String order) {
        throw new UnsupportedOperationException();
    }
    @Override public String getType(Uri uri) { return null; }
    @Override public Uri insert(Uri uri, ContentValues values) { throw new UnsupportedOperationException(); }
    @Override public int delete(Uri uri, String selection, String[] args) { throw new UnsupportedOperationException(); }
    @Override public int update(Uri uri, ContentValues values, String selection, String[] args) {
        throw new UnsupportedOperationException();
    }
}
