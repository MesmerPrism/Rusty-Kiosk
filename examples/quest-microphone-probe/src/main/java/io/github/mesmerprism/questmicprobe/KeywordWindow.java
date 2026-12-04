package io.github.mesmerprism.questmicprobe;

/** Discard partial phrases at routing or focus boundaries. */
final class KeywordWindow {
    enum Decision { FEED, SKIP, RESET_AND_FEED, RESET_AND_SKIP }

    private Boolean previousFocus;

    Decision observe(Boolean silenced, boolean focused) {
        if (!Boolean.FALSE.equals(silenced)) {
            boolean needsReset = previousFocus != null;
            previousFocus = null;
            return needsReset ? Decision.RESET_AND_SKIP : Decision.SKIP;
        }
        boolean changed = previousFocus != null && previousFocus != focused;
        previousFocus = focused;
        return changed ? Decision.RESET_AND_FEED : Decision.FEED;
    }
}
