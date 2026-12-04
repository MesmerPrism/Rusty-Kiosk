package io.github.mesmerprism.questmicprobe;

import static org.junit.Assert.assertEquals;
import org.junit.Test;

public final class SignalStatsTest {
    @Test
    public void distinguishesZeroSignalFromPolicySilenceAndLiveSignal() {
        SignalStats stats = new SignalStats();
        stats.add(new short[]{0, 0, 123}, 2, false);
        stats.add(new short[]{16, -12}, 2, true);
        stats.add(new short[]{-20, 0, 6}, 3, false);

        assertEquals(7, stats.samples);
        assertEquals(5, stats.eligibleSamples);
        assertEquals(2, stats.nonzeroSamples);
        assertEquals(1, stats.silencedReads);
        assertEquals(20, stats.peak);
        assertEquals(436, stats.squareSum);
    }

    @Test
    public void silenceAndUnknownRoutingStayDistinct() {
        SignalStats stats = new SignalStats();
        stats.add(new short[]{4}, 1, null);
        stats.add(new short[]{0}, 1, false);
        assertEquals(2, stats.samples);
        assertEquals(1, stats.eligibleSamples);
        assertEquals(1, stats.unknownReads);
        assertEquals(0, stats.nonzeroSamples);
    }
}
