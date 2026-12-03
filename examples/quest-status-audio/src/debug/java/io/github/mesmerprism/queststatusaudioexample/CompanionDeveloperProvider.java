package io.github.mesmerprism.queststatusaudioexample;

import android.Manifest;
import android.content.ContentProvider;
import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.net.Uri;
import android.os.Binder;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Base64;

import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.FutureTask;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import java.util.concurrent.atomic.AtomicInteger;

import org.json.JSONException;
import org.json.JSONObject;

/** Call-only debugger entry point for the standalone companion. */
public final class CompanionDeveloperProvider extends ContentProvider {
    private static final int SHELL_UID = 2000;
    private static final long CALL_TIMEOUT_MS = 3000;
    private static final int QUEUED = 0;
    private static final int RUNNING = 1;
    private static final int CANCELED = 2;
    private final Handler main = new Handler(Looper.getMainLooper());

    @Override public boolean onCreate() {
        return true;
    }

    @Override public Bundle call(String method, String argument, Bundle extras) {
        Context context = getContext();
        if (context == null || Binder.getCallingUid() != SHELL_UID
                || context.checkCallingPermission(Manifest.permission.DUMP)
                        != PackageManager.PERMISSION_GRANTED
                || (context.getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) == 0) {
            throw new SecurityException("Authorized Android shell required");
        }

        CompanionDeveloperCommand request;
        try {
            if (extras != null && !extras.isEmpty()) return error("invalid-request");
            request = CompanionDeveloperCommand.parse(method, argument);
        } catch (IllegalArgumentException rejected) {
            return error("invalid-request");
        }
        return dispatch(context, request);
    }

    private Bundle dispatch(Context context, CompanionDeveloperCommand request) {
        if (Looper.myLooper() == main.getLooper()) return execute(context, request);

        AtomicInteger phase = new AtomicInteger(QUEUED);
        FutureTask<Bundle> task = new FutureTask<>(() ->
                phase.compareAndSet(QUEUED, RUNNING)
                        ? execute(context, request) : error("operation-timeout"));
        if (!main.post(task)) return error("owner-unavailable");
        try {
            return task.get(CALL_TIMEOUT_MS, TimeUnit.MILLISECONDS);
        } catch (TimeoutException timeout) {
            return cancelOrUnknown(phase, task);
        } catch (InterruptedException interrupted) {
            Thread.currentThread().interrupt();
            return cancelOrUnknown(phase, task);
        } catch (ExecutionException failed) {
            return error("outcome-unknown");
        }
    }

    private Bundle cancelOrUnknown(AtomicInteger phase, FutureTask<Bundle> task) {
        if (!phase.compareAndSet(QUEUED, CANCELED)) return error("outcome-unknown");
        main.removeCallbacks(task);
        task.cancel(false);
        return error("operation-timeout");
    }

    private Bundle execute(Context context, CompanionDeveloperCommand request) {
        try {
            String argument = request.argument();
            return switch (request.action()) {
                case STATUS -> success(status(context));
                case START -> start(context);
                case STOP_SESSION -> stop(context);
                case IDENTIFY -> exchange("command", argument, CompanionProtocol.PLAY);
                case STOP_PLAYBACK -> exchange("command", argument, CompanionProtocol.STOP);
                case RECEIPT -> exchange("receipt", argument, null);
                case PAIRING_STATUS -> success(pairingStatus());
                case PAIRING_APPROVE -> decidePairing(argument.substring(0, 32), argument.substring(33), true);
                case PAIRING_REJECT -> decidePairing(argument, null, false);
                case FORGET_BROWSER -> success(new JSONObject().put("forgotten", CompanionService.forgetBrowser(argument)));
                case FORGET_BROWSERS -> CompanionService.forgetBrowsers()
                        ? success(new JSONObject().put("forgotten", true)) : error("forget-unavailable");
            };
        } catch (SecurityException | IllegalStateException unavailable) {
            return error("operation-unavailable");
        } catch (IllegalArgumentException | JSONException rejected) {
            return error("operation-rejected");
        }
    }

    private static JSONObject status(Context context) throws JSONException {
        CompanionService.Snapshot snapshot = CompanionService.snapshot();
        CompanionService owner = CompanionService.activeSession();
        CompanionStatus sample = owner == null ? null : owner.readSessionStatus();
        int message = snapshot.message();
        boolean discoverable = owner != null && message == R.string.session_ready;
        return new JSONObject()
                .put("active", snapshot.active())
                .put("ready", discoverable || (owner != null && message == R.string.discovery_unavailable))
                .put("bluetooth_discoverable", discoverable)
                .put("remaining_seconds", sample == null ? 0 : sample.remainingSeconds())
                .put("playback", owner == null ? CompanionProtocol.UNAVAILABLE : owner.playbackState())
                .put("battery_percent", sample == null || sample.battery() > 100 ? JSONObject.NULL : sample.battery())
                .put("charging", sample == null ? 0 : sample.charging())
                .put("has_enrollment", CompanionService.hasEnrollment())
                .put("bluetooth_permissions_granted", CompanionService.hasBluetoothPermissions(context))
                .put("state", state(message));
    }

    private static String state(int message) {
        if (message == R.string.session_ready) return "ready";
        if (message == R.string.session_starting) return "starting";
        if (message == R.string.discovery_unavailable) return "discovery-unavailable";
        if (message == R.string.session_expired) return "expired";
        if (message == R.string.permission_needed) return "permission-required";
        if (message == R.string.network_failed) return "network-failed";
        if (message == R.string.bluetooth_failed) return "service-start-failed";
        return "inactive";
    }

    private static Bundle start(Context context) throws JSONException {
        if (!CompanionService.hasBluetoothPermissions(context)) return error("permission-required");
        if (CompanionService.activeSession() != null) {
            return success(new JSONObject().put("dispatched", false));
        }
        Intent request = new Intent(context, CompanionService.class).setAction(CompanionService.START);
        if (context.startForegroundService(request) == null) return error("service-start-failed");
        return success(new JSONObject().put("dispatched", true));
    }

    private static Bundle stop(Context context) throws JSONException {
        CompanionService owner = CompanionService.activeSession();
        if (owner == null) {
            context.stopService(new Intent(context, CompanionService.class));
        } else {
            owner.stopSession();
        }
        return success(new JSONObject().put("stopped", true));
    }

    private static Bundle exchange(String action, String id, Integer opcode) throws JSONException {
        CompanionService owner = CompanionService.activeSession();
        if (owner == null) return error("session-unavailable");
        JSONObject input = new JSONObject().put("id", id);
        if (opcode != null) input.put("opcode", opcode.intValue());
        return success(owner.exchange(action, input));
    }

    private static JSONObject pairingStatus() throws JSONException {
        CompanionService.PairingPrompt prompt = CompanionService.pendingPairing();
        if (prompt == null) return new JSONObject().put("pending", false);
        return new JSONObject().put("pending", true)
                .put("pairing_id", prompt.id())
                .put("comparison_digits", prompt.code())
                .put("headset_confirmed", prompt.headsetConfirmed());
    }

    private static Bundle decidePairing(String identity, String digits, boolean allow) throws JSONException {
        CompanionService.PairingPrompt prompt = CompanionService.pendingPairing();
        if (prompt == null || !prompt.id().equals(identity) || (allow && !prompt.code().equals(digits))
                || !CompanionService.decidePairing(prompt, allow)) {
            return error("pairing-stale");
        }
        return success(new JSONObject().put("pairing_id", identity)
                .put(allow ? "confirmed" : "rejected", true));
    }

    private static Bundle success(JSONObject payload) {
        return result(true, payload.toString());
    }

    private static Bundle error(String error) {
        return result(false, "{\"error\":" + JSONObject.quote(error) + "}");
    }

    private static Bundle result(boolean ok, String payload) {
        Bundle reply = new Bundle();
        reply.putBoolean("ok", ok);
        reply.putString("payload_b64",
                Base64.encodeToString(payload.getBytes(StandardCharsets.UTF_8), Base64.NO_WRAP));
        return reply;
    }

    @Override public String getType(Uri uri) {
        throw new UnsupportedOperationException();
    }

    @Override public Cursor query(Uri uri, String[] projection, String selection,
            String[] selectionArgs, String sortOrder) {
        throw new UnsupportedOperationException();
    }

    @Override public Uri insert(Uri uri, ContentValues values) {
        throw new UnsupportedOperationException();
    }

    @Override public int delete(Uri uri, String selection, String[] selectionArgs) {
        throw new UnsupportedOperationException();
    }

    @Override public int update(Uri uri, ContentValues values, String selection, String[] selectionArgs) {
        throw new UnsupportedOperationException();
    }
}
