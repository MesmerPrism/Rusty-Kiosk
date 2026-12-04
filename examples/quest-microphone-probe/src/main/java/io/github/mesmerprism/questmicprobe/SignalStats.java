package io.github.mesmerprism.questmicprobe;

import org.json.JSONException;
import org.json.JSONObject;

/** Summarizes one diagnostic window without keeping or exposing PCM. */
final class SignalStats {
    long samples;
    long eligibleSamples;
    long nonzeroSamples;
    long silencedReads;
    long unknownReads;
    long squareSum;
    int peak;
    int keywordDetections;
    long lastKeywordElapsedMs = -1;

    void add(short[] pcm, int count, Boolean silenced) {
        samples += count;
        if (silenced == null) {
            unknownReads++;
            return;
        }
        if (silenced) {
            silencedReads++;
            return;
        }
        eligibleSamples += count;
        for (int i = 0; i < count; i++) {
            int value = pcm[i];
            if (value != 0) nonzeroSamples++;
            peak = Math.max(peak, Math.abs(value));
            squareSum += (long) value * value;
        }
    }

    void detectKeyword(long elapsedMs) {
        keywordDetections++;
        lastKeywordElapsedMs = elapsedMs;
    }

    JSONObject toJson() throws JSONException {
        double rms = eligibleSamples == 0 ? 0 : Math.sqrt((double) squareSum / eligibleSamples);
        return new JSONObject().put("samples", samples).put("eligibleSamples", eligibleSamples)
                .put("nonzeroSamples", nonzeroSamples).put("silencedReads", silencedReads)
                .put("unknownRoutingReads", unknownReads).put("peakPcm16", peak).put("rmsPcm16", rms)
                .put("keywordDetections", keywordDetections)
                .put("lastKeywordElapsedMs", lastKeywordElapsedMs);
    }
}
