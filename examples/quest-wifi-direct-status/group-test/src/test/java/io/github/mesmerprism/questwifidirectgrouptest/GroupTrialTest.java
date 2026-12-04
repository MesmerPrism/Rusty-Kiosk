package io.github.mesmerprism.questwifidirectgrouptest;

import static org.junit.Assert.*;
import org.junit.Test;

public final class GroupTrialTest {
  @Test public void acceptsFixedBandsAndExactRunIdentity() {
    assertTrue(GroupTrial.valid("0123456789abcdef", "auto"));
    assertTrue(GroupTrial.valid("0123456789abcdef", "2ghz"));
    assertTrue(GroupTrial.valid("0123456789abcdef", "5ghz"));
    assertFalse(GroupTrial.valid("0123456789abcdef", "5765"));
    assertFalse(GroupTrial.valid("bad nonce", "auto"));
  }

  @Test public void onlyExactLocalOwnerGroupCanBeRemoved() {
    GroupTrial trial = new GroupTrial("0123456789abcdef");
    assertFalse(trial.owns(trial.networkName, true));
    trial.creationDispatched = true;
    assertTrue(trial.owns(trial.networkName, true));
    assertFalse(trial.owns(trial.networkName, false));
    assertFalse(trial.owns("DIRECT-OO-foreign", true));
  }

  @Test public void emptyReadbackCannotSettleUnresolvedCreation() {
    GroupTrial trial = new GroupTrial("0123456789abcdef");
    trial.creationDispatched = true;
    assertFalse(trial.canVerifyClear());
    trial.ownedGroupSeen = true;
    assertTrue(trial.canVerifyClear());
    trial.ownedGroupSeen = false;
    trial.creationRejected = true;
    assertTrue(trial.canVerifyClear());
  }

  @Test public void anotherActivityCannotEnterOrReleaseAnUnsettledProcessTrial() {
    GroupTrial first = new GroupTrial("0123456789abcdef");
    GroupTrial intruder = new GroupTrial("0123456789abc001");
    assertTrue(first.claimProcess());
    try {
      first.releaseProcess(false);
      intruder.releaseProcess(true);
      assertFalse(intruder.claimProcess());
    } finally {
      first.releaseProcess(true);
    }
    assertTrue(intruder.claimProcess());
    intruder.releaseProcess(true);
  }
}
