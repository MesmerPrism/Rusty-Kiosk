package io.github.mesmerprism.questwifidirectstatus;

/** Tracks independent asynchronous replies; an empty payload is still a reply. */
final class P2pReadback {
  private Integer p2pState;
  private Boolean groupPresent;
  private Boolean groupReportsLocalOwner;
  private Integer frequencyMhz;
  private boolean connectionReply;
  private Boolean groupFormed;
  private Boolean connectionReportsLocalOwner;

  void observeP2pState(int value) {
    p2pState = value;
  }

  void observeGroup(boolean present, Boolean localOwner, Integer frequency) {
    groupPresent = present;
    groupReportsLocalOwner = localOwner;
    frequencyMhz = frequency;
  }

  void observeConnection(Boolean formed, Boolean localOwner) {
    connectionReply = true;
    groupFormed = formed;
    connectionReportsLocalOwner = localOwner;
  }

  boolean complete() { return p2pState != null && groupPresent != null && connectionReply; }
  Integer p2pState() { return p2pState; }
  Boolean groupPresent() { return groupPresent; }
  Boolean groupReportsLocalOwner() { return groupReportsLocalOwner; }
  Integer frequencyMhz() { return frequencyMhz; }
  boolean connectionReply() { return connectionReply; }
  Boolean groupFormed() { return groupFormed; }
  Boolean connectionReportsLocalOwner() { return connectionReportsLocalOwner; }
}
