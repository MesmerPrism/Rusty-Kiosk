package io.github.mesmerprism.questwifidirectgrouptest;

final class GroupTrial {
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
}
