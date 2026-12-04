package io.github.mesmerprism.questwifidirectgrouptest;

import java.util.concurrent.atomic.AtomicReference;

final class GroupTrial {
  private static final AtomicReference<GroupTrial> ACTIVE_TRIAL = new AtomicReference<>();
  final String networkName;
  boolean creationDispatched;
  boolean creationRejected;
  boolean ownedGroupSeen;

  GroupTrial(String run) {
    networkName = "DIRECT-KS-" + run;
  }

  static boolean valid(String run, String band) {
    return run != null && run.matches("[0-9a-f]{16}")
        && ("auto".equals(band) || "2ghz".equals(band) || "5ghz".equals(band));
  }

  boolean owns(String network, boolean isOwner) {
    return creationDispatched && isOwner && networkName.equals(network);
  }

  boolean canVerifyClear() {
    return !creationDispatched || creationRejected || ownedGroupSeen;
  }

  boolean claimProcess() {
    return ACTIVE_TRIAL.compareAndSet(null, this);
  }

  void releaseProcess(boolean settled) {
    if (settled) ACTIVE_TRIAL.compareAndSet(this, null);
  }
}
