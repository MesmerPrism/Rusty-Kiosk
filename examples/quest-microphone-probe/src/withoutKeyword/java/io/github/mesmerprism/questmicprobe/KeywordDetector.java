package io.github.mesmerprism.questmicprobe;

import android.content.Context;

final class KeywordDetector implements AutoCloseable {
    static boolean available() { return false; }
    KeywordDetector(Context context) { throw new IllegalStateException("Keyword assets not installed"); }
    boolean accept(short[] pcm, int count) { throw new IllegalStateException("Keyword assets not installed"); }
    void reset() { throw new IllegalStateException("Keyword assets not installed"); }
    @Override public void close() {}
}
