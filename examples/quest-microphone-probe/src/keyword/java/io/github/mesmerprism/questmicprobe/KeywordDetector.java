package io.github.mesmerprism.questmicprobe;

import android.content.Context;
import com.k2fsa.sherpa.onnx.KeywordSpotter;
import com.k2fsa.sherpa.onnx.KeywordSpotterConfig;
import com.k2fsa.sherpa.onnx.OnlineModelConfig;
import com.k2fsa.sherpa.onnx.OnlineStream;
import com.k2fsa.sherpa.onnx.OnlineTransducerModelConfig;

final class KeywordDetector implements AutoCloseable {
    private static final String ASSETS = "keyword/";
    private final KeywordSpotter spotter;
    private OnlineStream stream;
    private final float[] samples = new float[960];

    static boolean available() { return true; }

    KeywordDetector(Context context) {
        OnlineTransducerModelConfig transducer = new OnlineTransducerModelConfig();
        transducer.setEncoder(ASSETS + "encoder.onnx");
        transducer.setDecoder(ASSETS + "decoder.onnx");
        transducer.setJoiner(ASSETS + "joiner.onnx");

        OnlineModelConfig model = new OnlineModelConfig();
        model.setTransducer(transducer);
        model.setTokens(ASSETS + "tokens.txt");
        model.setModelType("zipformer2");
        model.setNumThreads(1);

        KeywordSpotterConfig config = new KeywordSpotterConfig();
        config.setModelConfig(model);
        config.setKeywordsFile(ASSETS + "keywords.txt");
        config.setKeywordsScore(1.0f);
        config.setKeywordsThreshold(0.25f);
        config.setMaxActivePaths(4);
        config.setNumTrailingBlanks(1);

        spotter = new KeywordSpotter(context.getAssets(), config);
        try {
            stream = spotter.createStream("");
        } catch (RuntimeException | LinkageError failure) {
            spotter.release();
            throw failure;
        }
    }

    boolean accept(short[] pcm, int count) {
        // Sherpa resamples the headset's 48 kHz audio to the model's 16 kHz.
        float[] input = count == samples.length ? samples : new float[count];
        for (int i = 0; i < count; i++) input[i] = pcm[i] / 32768.0f;
        stream.acceptWaveform(input, 48_000);
        while (spotter.isReady(stream)) {
            spotter.decode(stream);
            if ("HELLO_WORLD".equals(spotter.getResult(stream).getKeyword())) {
                spotter.reset(stream);
                return true;
            }
        }
        return false;
    }

    void reset() {
        OnlineStream previous = stream;
        stream = spotter.createStream("");
        previous.release();
    }

    @Override public void close() {
        try {
            stream.release();
        } finally {
            spotter.release();
        }
    }
}
