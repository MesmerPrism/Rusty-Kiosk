package io.github.mesmerprism.questmicprobe;

import android.content.Context;
import java.io.IOException;
import java.io.InputStream;
import java.util.concurrent.atomic.AtomicBoolean;
import org.json.JSONException;
import org.json.JSONObject;

/** Fixed synthetic PCM smoke test. Never opens the mic. */
final class KeywordSelfTest {
    private static final AtomicBoolean running = new AtomicBoolean();
    static volatile String receipt = "{\"state\":\"idle\"}";

    static boolean start(Context context) {
        if (!KeywordDetector.available() || !running.compareAndSet(false, true)) return false;
        receipt = "{\"state\":\"running\"}";
        new Thread(() -> test(context.getApplicationContext()), "Quest keyword fixtures").start();
        return true;
    }

    private static void test(Context context) {
        try (KeywordDetector detector = new KeywordDetector(context)) {
            int positive = count(context, detector, "keyword/positive.pcm");
            detector.reset();
            int negative = count(context, detector, "keyword/negative.pcm");
            JSONObject result = new JSONObject().put("state", positive == 1 && negative == 0 ? "pass" : "fail")
                    .put("positiveDetections", positive).put("negativeDetections", negative);
            receipt = result.toString();
        } catch (IOException | RuntimeException | LinkageError failure) {
            receipt = "{\"state\":\"error\",\"detail\":" + JSONObject.quote(failure.toString()) + "}";
        } catch (JSONException failure) {
            throw new IllegalStateException(failure);
        } finally {
            running.set(false);
        }
    }

    private static int count(Context context, KeywordDetector detector, String path) throws IOException {
        int detections = 0;
        short[] pcm = new short[960];
        byte[] bytes = new byte[pcm.length * 2];
        try (InputStream input = context.getAssets().open(path)) {
            int read;
            while ((read = input.readNBytes(bytes, 0, bytes.length)) > 0) {
                if (read % 2 != 0) throw new IOException("Incomplete PCM sample");
                for (int i = 0; i < read / 2; i++) {
                    pcm[i] = (short) ((bytes[2 * i] & 255) | ((bytes[2 * i + 1] & 255) << 8));
                }
                if (detector.accept(pcm, read / 2)) detections++;
            }
        }
        return detections;
    }
}
