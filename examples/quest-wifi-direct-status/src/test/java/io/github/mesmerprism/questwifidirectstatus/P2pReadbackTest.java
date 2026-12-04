package io.github.mesmerprism.questwifidirectstatus;

import static org.junit.Assert.*;
import org.junit.Test;

public final class P2pReadbackTest {
  @Test public void anEmptyGroupReplyIsAValidObservation() {
    P2pReadback state = new P2pReadback();
    state.observeP2pState(2);
    state.observeGroup(false, null, null);
    state.observeConnection(false, false);
    assertTrue(state.complete());
    assertEquals(Boolean.FALSE, state.groupPresent());
    assertEquals(Boolean.FALSE, state.groupFormed());
    assertNull(state.frequencyMhz());
  }

  @Test public void missingReplyDoesNotMeanNoGroup() {
    P2pReadback state = new P2pReadback();
    state.observeP2pState(1);
    state.observeConnection(null, null);
    assertFalse(state.complete());
    assertNull(state.groupPresent());
    assertNull(state.groupFormed());
  }

  @Test public void aMissingConnectionPayloadIsDifferentFromANeverDeliveredCallback() {
    P2pReadback state = new P2pReadback();
    state.observeGroup(false, null, null);
    state.observeP2pState(2);
    assertFalse(state.complete());
    state.observeConnection(null, null);
    assertTrue(state.complete());
    assertNull(state.groupFormed());
  }
}
