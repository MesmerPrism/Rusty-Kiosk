package io.github.mesmerprism.questmicprobe;

import static org.junit.Assert.*;
import org.junit.Test;

public final class KeywordWindowTest {
    @Test
    public void splitsTheStreamAtFocusChanges() {
        KeywordWindow window = new KeywordWindow();
        assertEquals(KeywordWindow.Decision.FEED, window.observe(false, true));
        assertEquals(KeywordWindow.Decision.FEED, window.observe(false, true));
        assertEquals(KeywordWindow.Decision.RESET_AND_FEED, window.observe(false, false));
        assertEquals(KeywordWindow.Decision.FEED, window.observe(false, false));
    }

    @Test
    public void rejectsMutedOrUnknownInputAndDropsPartialKeywords() {
        KeywordWindow window = new KeywordWindow();
        assertEquals(KeywordWindow.Decision.SKIP, window.observe(null, true));
        assertEquals(KeywordWindow.Decision.FEED, window.observe(false, true));
        assertEquals(KeywordWindow.Decision.RESET_AND_SKIP, window.observe(true, true));
        assertEquals(KeywordWindow.Decision.SKIP, window.observe(true, false));
        assertEquals(KeywordWindow.Decision.FEED, window.observe(false, false));
    }
}
