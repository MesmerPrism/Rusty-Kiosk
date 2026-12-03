package io.github.mesmerprism.queststatusaudioexample;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertThrows;

import org.junit.Test;

public final class CompanionDeveloperCommandTest {
    private static final String ID = "0123456789abcdef0123456789abcdef";

    @Test public void acceptsOnlyClosedMethodsAndTheirArguments() {
        assertEquals(CompanionDeveloperCommand.Action.STATUS, parse("status", null).action());
        assertEquals(CompanionDeveloperCommand.Action.START, parse("start", null).action());
        assertEquals(CompanionDeveloperCommand.Action.STOP_SESSION, parse("stop-session", null).action());
        assertEquals(CompanionDeveloperCommand.Action.PAIRING_STATUS, parse("pairing-status", null).action());
        assertEquals(ID, parse("identify", ID).argument());
        assertEquals(ID, parse("stop-playback", ID).argument());
        assertEquals(ID, parse("receipt", ID).argument());
        assertEquals(ID + ":001234", parse("pairing-approve", ID + ":001234").argument());
        assertEquals(ID, parse("pairing-reject", ID).argument());
        assertEquals("all", parse("forget-browsers", "all").argument());
    }

    @Test public void rejectsUnknownMethodsAndSuperfluousArguments() {
        rejects(null, null);
        rejects("Status", null);
        rejects("shell", "id");
        rejects("enroll", ID);
        rejects("status", ID);
        rejects("start", "true");
        rejects("stop-session", "force");
        rejects("pairing-status", ID);
    }

    @Test public void rejectsInvalidIdentifiersAndMissingConsent() {
        rejects("identify", "0".repeat(32));
        rejects("identify", ID.toUpperCase(java.util.Locale.ROOT));
        rejects("stop-playback", ID + " ");
        rejects("receipt", null);
        rejects("pairing-approve", ID);
        rejects("pairing-approve", "001234");
        rejects("pairing-approve", ID + ":12345");
        rejects("pairing-approve", ID + ":１２３４５６");
        rejects("pairing-reject", ID + ":001234");
        rejects("forget-browsers", null);
        rejects("forget-browsers", "yes");
    }

    @Test public void forgetsOnlyTheExactLowercaseControllerIdentifier() {
        CompanionDeveloperCommand request = parse("forget-browser", ID);
        assertEquals(ID, request.argument());
        rejects("forget-browser", null);
        rejects("forget-browser", "all");
        rejects("forget-browser", ID.toUpperCase(java.util.Locale.ROOT));
        rejects("forget-browser", ID + ":001234");
        rejects("forget-browser", ID + " ");
    }

    private static CompanionDeveloperCommand parse(String method, String arg) {
        return CompanionDeveloperCommand.parse(method, arg);
    }

    private static void rejects(String method, String arg) {
        assertThrows(IllegalArgumentException.class, () -> parse(method, arg));
    }
}
