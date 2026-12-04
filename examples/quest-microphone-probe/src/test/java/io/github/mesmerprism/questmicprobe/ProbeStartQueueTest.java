package io.github.mesmerprism.questmicprobe;

import static org.junit.Assert.*;
import org.junit.Test;

public final class ProbeStartQueueTest {
    @Test
    public void stopCancelsAnArmedRequestBeforeFocusArrives() {
        ProbeStartQueue queue = new ProbeStartQueue();
        queue.arm(1, true, 15);
        assertTrue(queue.stop(() -> false));
        queue.dispatch(10, request -> fail("Cancelled request started"));
    }

    @Test
    public void anExpiredRequestCannotStart() {
        ProbeStartQueue queue = new ProbeStartQueue();
        queue.arm(1, true, 15);
        queue.dispatch(16, request -> fail("Expired request started"));
        assertFalse(queue.stop(() -> false));
    }
}
