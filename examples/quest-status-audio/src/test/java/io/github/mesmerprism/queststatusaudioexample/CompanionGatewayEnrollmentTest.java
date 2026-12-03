package io.github.mesmerprism.queststatusaudioexample;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertThrows;

import java.util.LinkedHashMap;
import java.util.Map;
import org.junit.Test;

public final class CompanionGatewayEnrollmentTest {
    @Test public void acceptsTheEighthEnrollmentAndRejectsTheNinthWithoutChangingExistingEntries() {
        Map<String, String> existing = new LinkedHashMap<>();
        for (int index = 1; index <= 7; index++) {
            existing.put("controller-" + index, "key-" + index);
        }

        Map<String, String> eighth = CompanionGateway.appendEnrollment(existing, "controller-8", "key-8");
        assertEquals(7, existing.size());
        assertEquals(8, eighth.size());
        assertEquals("key-8", eighth.get("controller-8"));
        assertThrows(SecurityException.class,
                () -> CompanionGateway.appendEnrollment(eighth, "controller-9", "key-9"));

        assertEquals(8, eighth.size());
        assertFalse(eighth.containsKey("controller-9"));
        existing.forEach((controller, key) -> assertEquals(key, eighth.get(controller)));
    }
}
