package io.github.mesmerprism.questwifidirectgrouptest;

import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.net.wifi.p2p.WifiP2pConfig;
import android.net.wifi.p2p.WifiP2pManager;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.util.Log;
import android.widget.TextView;
import java.util.UUID;
import org.json.JSONException;
import org.json.JSONObject;

public final class GroupActivity extends Activity {
  private static final String TAG = "QuestWifiDirectGroupTest";
  private static final long PREFLIGHT_MS = 4_000;
  private static final long CREATE_MS = 18_000;
  private static final long HOLD_MS = 12_000;
  private static final long CLEANUP_MS = 18_000;
  private static final long POLL_MS = 400;

  private enum Phase { PREFLIGHT, CREATE, HOLD, CLEANUP, TERMINAL }
  private final Handler main = new Handler(Looper.getMainLooper());
  private final Runnable timeout = this::onTimeout;
  private WifiP2pManager manager;
  private WifiP2pManager.Channel channel;
  private TextView view;
  private String run;
  private String band;
  private GroupTrial trial;
  private Phase phase = Phase.PREFLIGHT;
  private boolean removeDispatched;
  private boolean verifiedFormation;
  private Integer frequency;
  private static final String SCHEMA = "quest-helper.wifi-direct-group-test.v1";

  @Override protected void onCreate(Bundle state) {
    super.onCreate(state);
    view = new TextView(this);
    view.setText("Preparing a temporary Wi-Fi Direct group");
    setContentView(view);
    run = getIntent().getStringExtra("run_id");
    band = getIntent().getStringExtra("band");
    if (state != null || !GroupTrial.valid(run, band)) {
      run = null;
      band = null;
      finishTrial("invalid_invocation", false);
      return;
    }
    trial = new GroupTrial(run);
    if (!trial.claimProcess()) {
      finishTrial("process_trial_busy", false);
      return;
    }
    manager = getSystemService(WifiP2pManager.class);
    if (manager == null || !getPackageManager().hasSystemFeature(PackageManager.FEATURE_WIFI_DIRECT)
        || checkSelfPermission(Manifest.permission.NEARBY_WIFI_DEVICES) != PackageManager.PERMISSION_GRANTED) {
      finishTrial("platform_unavailable", false);
      return;
    }
    try {
      channel = manager.initialize(this, main.getLooper(), () -> finishTrial(
          trial.creationDispatched ? "cleanup_pending_channel_lost" : "channel_lost", false));
      if (channel == null) {
        finishTrial("channel_unavailable", false);
        return;
      }
      setDeadline(PREFLIGHT_MS);
      manager.requestGroupInfo(channel, group -> {
        if (phase != Phase.PREFLIGHT) return;
        if (group != null) {
          finishTrial("preexisting_group_refused", false);
          return;
        }
        observeConnectionClear(Phase.PREFLIGHT, this::createGroup);
      });
    } catch (RuntimeException error) {
      finishTrial("preflight_query_error", false);
    }
  }

  private void observeConnectionClear(Phase expected, Runnable action) {
    try {
      manager.requestConnectionInfo(channel, info -> {
        if (phase != expected) return;
        if (info != null && !info.groupFormed) action.run();
        else if (expected == Phase.CLEANUP) pollLater(expected);
        else finishTrial("connection_not_clear", false);
      });
    } catch (RuntimeException error) {
      if (expected == Phase.CLEANUP) pollLater(expected);
      else finishTrial("connection_query_error", false);
    }
  }

  private void createGroup() {
    if (checkSelfPermission(Manifest.permission.NEARBY_WIFI_DEVICES) != PackageManager.PERMISSION_GRANTED) {
      finishTrial("creation_permission_lost", false);
      return;
    }
    try {
      WifiP2pConfig.Builder builder = new WifiP2pConfig.Builder()
          .setNetworkName(trial.networkName)
          .enablePersistentMode(false)
          .setPassphrase(UUID.randomUUID().toString().replace("-", ""));
      if ("2ghz".equals(band)) builder.setGroupOperatingBand(WifiP2pConfig.GROUP_OWNER_BAND_2GHZ);
      if ("5ghz".equals(band)) builder.setGroupOperatingBand(WifiP2pConfig.GROUP_OWNER_BAND_5GHZ);
      WifiP2pConfig config = builder.build();
      phase = Phase.CREATE;
      setDeadline(CREATE_MS);
      trial.creationDispatched = true;
      manager.createGroup(channel, config, new WifiP2pManager.ActionListener() {
        @Override public void onSuccess() {
          if (phase == Phase.CREATE) inspectGroup(Phase.CREATE);
        }
        @Override public void onFailure(int reason) {
          if (phase == Phase.TERMINAL) return;
          trial.creationRejected = true;
          publish("creation_rejected", reason, null);
          beginCleanup();
        }
      });
    } catch (RuntimeException error) {
      if (trial.creationDispatched) beginCleanup();
      else finishTrial("configuration_rejected", false);
    }
  }

  private void inspectGroup(Phase expected) {
    if (checkSelfPermission(Manifest.permission.NEARBY_WIFI_DEVICES) != PackageManager.PERMISSION_GRANTED) {
      finishTrial("cleanup_pending_permission_lost", false);
      return;
    }
    try {
      manager.requestGroupInfo(channel, group -> {
        if (phase != expected) return;
        if (group == null) {
          if (expected == Phase.CLEANUP && trial.canVerifyClear()) {
            observeConnectionClear(expected, () -> finishTrial(
                verifiedFormation && removeDispatched ? "group_removed" : "group_clear_unverified_trial", true));
          } else pollLater(expected);
          return;
        }
        if (!trial.owns(group.getNetworkName(), group.isGroupOwner())) {
          finishTrial("foreign_group_refused_cleanup_pending", false);
          return;
        }
        trial.ownedGroupSeen = true;
        if (expected == Phase.CLEANUP) {
          if (!removeDispatched) removeOwnedGroup();
          pollLater(expected);
          return;
        }
        frequency = group.getFrequency() > 0 ? group.getFrequency() : null;
        try {
          manager.requestConnectionInfo(channel, info -> {
            if (phase != Phase.CREATE) return;
            if (info == null || !info.groupFormed || !info.isGroupOwner) {
              pollLater(Phase.CREATE);
              return;
            }
            verifiedFormation = true;
            phase = Phase.HOLD;
            publish("group_observed", null, null);
            setDeadline(HOLD_MS);
          });
        } catch (RuntimeException error) {
          beginCleanup();
        }
      });
    } catch (RuntimeException error) {
      if (expected == Phase.CLEANUP) pollLater(expected);
      else beginCleanup();
    }
  }

  private void removeOwnedGroup() {
    removeDispatched = true;
    try {
      manager.removeGroup(channel, new WifiP2pManager.ActionListener() {
        @Override public void onSuccess() { }
        @Override public void onFailure(int reason) {
          if (phase == Phase.CLEANUP) publish("remove_rejected", reason, null);
        }
      });
    } catch (RuntimeException error) {
      publish("remove_query_error", null, null);
    }
  }

  private void beginCleanup() {
    if (phase == Phase.CLEANUP || phase == Phase.TERMINAL) return;
    phase = Phase.CLEANUP;
    setDeadline(CLEANUP_MS);
    inspectGroup(Phase.CLEANUP);
  }

  private void pollLater(Phase expected) {
    main.postDelayed(() -> {
      if (phase == expected) inspectGroup(expected);
    }, POLL_MS);
  }

  private void setDeadline(long delay) {
    main.removeCallbacks(timeout);
    main.postDelayed(timeout, delay);
  }

  private void onTimeout() {
    switch (phase) {
      case PREFLIGHT -> finishTrial("preflight_timeout", false);
      case CREATE, HOLD -> beginCleanup();
      case CLEANUP -> finishTrial("cleanup_pending_timeout", false);
      case TERMINAL -> { }
    }
  }

  private void finishTrial(String status, boolean clear) {
    if (phase == Phase.TERMINAL) return;
    phase = Phase.TERMINAL;
    main.removeCallbacksAndMessages(null);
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
    if (trial != null) {
      trial.releaseProcess(!"failed".equals(channelClose) && (clear || !trial.creationDispatched));
    }
    publish(status, null, channelClose + (clear ? "_group_clear" : ""));
  }

  private void publish(String status, Integer failure, String terminal) {
    try {
      JSONObject result = new JSONObject().put("schema", SCHEMA)
          .put("run_id", valueOrNull(run)).put("band_requested", valueOrNull(band))
          .put("status", status).put("elapsed_ms", SystemClock.elapsedRealtime())
          .put("creation_dispatched", trial != null && trial.creationDispatched)
          .put("frequency_mhz", valueOrNull(frequency)).put("detail_code", valueOrNull(failure))
          .put("terminal", valueOrNull(terminal));
      Log.i(TAG, result.toString());
      view.setText(result.toString(2));
    } catch (JSONException failureToEncodePrimitives) {
      throw new IllegalStateException(failureToEncodePrimitives);
    }
  }

  private static Object valueOrNull(Object value) {
    return value == null ? JSONObject.NULL : value;
  }

  @Override protected void onStop() {
    if (phase == Phase.PREFLIGHT) finishTrial("activity_stopped_before_create", false);
    else if (phase == Phase.CREATE || phase == Phase.HOLD) beginCleanup();
    super.onStop();
  }
}
