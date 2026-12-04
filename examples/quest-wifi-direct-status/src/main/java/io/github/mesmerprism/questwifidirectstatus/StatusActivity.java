package io.github.mesmerprism.questwifidirectstatus;

import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.net.wifi.p2p.WifiP2pManager;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.util.Log;
import android.widget.TextView;
import org.json.JSONException;
import org.json.JSONObject;

public final class StatusActivity extends Activity {
  private static final String TAG = "QuestWifiDirectStatus";
  private static final long QUERY_TIMEOUT_MS = 4_000;

  private final Handler main = new Handler(Looper.getMainLooper());
  private final P2pReadback readback = new P2pReadback();
  private final Runnable timeout = () -> complete("timeout");
  private TextView output;
  private WifiP2pManager.Channel channel;
  private boolean featureAdvertised;
  private boolean managerAvailable;
  private boolean nearbyPermissionGranted;
  private boolean channelOpened;
  private boolean terminal;
  private long startedMs;

  @Override protected void onCreate(Bundle state) {
    super.onCreate(state);
    output = new TextView(this);
    output.setText("Reading Wi-Fi Direct status…");
    output.setTextIsSelectable(true);
    setContentView(output);
    observe();
  }

  private void observe() {
    startedMs = SystemClock.elapsedRealtime();
    featureAdvertised = getPackageManager().hasSystemFeature(PackageManager.FEATURE_WIFI_DIRECT);
    WifiP2pManager manager = getSystemService(WifiP2pManager.class);
    managerAvailable = manager != null;
    nearbyPermissionGranted = checkSelfPermission(Manifest.permission.NEARBY_WIFI_DEVICES)
        == PackageManager.PERMISSION_GRANTED;
    if (!featureAdvertised || !managerAvailable) {
      complete("unavailable");
      return;
    }
    if (!nearbyPermissionGranted) {
      complete("nearby_permission_missing");
      return;
    }
    try {
      channel = manager.initialize(this, main.getLooper(), () -> complete("channel_disconnected"));
      channelOpened = channel != null;
      if (!channelOpened) {
        complete("channel_unavailable");
        return;
      }
      main.postDelayed(timeout, QUERY_TIMEOUT_MS);
      manager.requestP2pState(channel, state -> {
        if (terminal) return;
        readback.observeP2pState(state);
        finishWhenComplete();
      });
      manager.requestGroupInfo(channel, group -> {
        if (terminal) return;
        readback.observeGroup(group != null, group == null ? null : group.isGroupOwner(),
            group == null || group.getFrequency() <= 0 ? null : group.getFrequency());
        finishWhenComplete();
      });
      manager.requestConnectionInfo(channel, connection -> {
        if (terminal) return;
        readback.observeConnection(connection == null ? null : connection.groupFormed,
            connection == null ? null : connection.isGroupOwner);
        finishWhenComplete();
      });
    } catch (SecurityException denied) {
      complete("platform_permission_denied");
    } catch (RuntimeException failed) {
      complete("platform_query_failed");
    }
  }

  private void finishWhenComplete() {
    if (readback.complete()) complete("complete");
  }

  private void complete(String status) {
    if (terminal) return;
    terminal = true;
    main.removeCallbacks(timeout);
    String channelClose = "not_open";
    if (channel != null) {
      try {
        channel.close();
        channelClose = "returned";
      } catch (RuntimeException error) {
        channelClose = "failed";
      } finally {
        channel = null;
      }
    }
    try {
      JSONObject receipt = new JSONObject()
          .put("schema", "quest-helper.wifi-direct-app-status.v1")
          .put("status", status)
          .put("started_elapsed_ms", startedMs)
          .put("finished_elapsed_ms", SystemClock.elapsedRealtime())
          .put("feature_advertised", featureAdvertised)
          .put("manager_available", managerAvailable)
          .put("nearby_permission_granted", nearbyPermissionGranted)
          .put("channel_opened", channelOpened)
          .put("channel_close", channelClose)
          .put("p2p_state", valueOrNull(readback.p2pState()))
          .put("group_present", valueOrNull(readback.groupPresent()))
          .put("group_reports_local_owner", valueOrNull(readback.groupReportsLocalOwner()))
          .put("group_frequency_mhz", valueOrNull(readback.frequencyMhz()))
          .put("connection_reply", readback.connectionReply())
          .put("connection_group_formed", valueOrNull(readback.groupFormed()))
          .put("connection_reports_local_owner", valueOrNull(readback.connectionReportsLocalOwner()));
      Log.i(TAG, receipt.toString());
      output.setText(receipt.toString(2));
    } catch (JSONException cannotEncodePrimitiveFields) {
      throw new IllegalStateException(cannotEncodePrimitiveFields);
    }
  }

  private static Object valueOrNull(Object value) {
    return value == null ? JSONObject.NULL : value;
  }

  @Override protected void onStop() {
    complete("activity_stopped");
    super.onStop();
  }
}
