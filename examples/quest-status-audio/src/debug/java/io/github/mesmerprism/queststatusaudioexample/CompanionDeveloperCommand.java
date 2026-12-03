package io.github.mesmerprism.queststatusaudioexample;

/** Methods accepted by the standalone debug adapter. */
record CompanionDeveloperCommand(Action action, String argument) {
    private static final String EMPTY_ID = "00000000000000000000000000000000";

    enum Action {
        STATUS, START, STOP_SESSION, IDENTIFY, STOP_PLAYBACK, RECEIPT, PAIRING_STATUS,
        PAIRING_APPROVE, PAIRING_REJECT, FORGET_BROWSER, FORGET_BROWSERS
    }

    static CompanionDeveloperCommand parse(String method, String argument) {
        Action action = switch (method == null ? "" : method) {
            case "status" -> Action.STATUS;
            case "start" -> Action.START;
            case "stop-session" -> Action.STOP_SESSION;
            case "identify" -> Action.IDENTIFY;
            case "stop-playback" -> Action.STOP_PLAYBACK;
            case "receipt" -> Action.RECEIPT;
            case "pairing-status" -> Action.PAIRING_STATUS;
            case "pairing-approve" -> Action.PAIRING_APPROVE;
            case "pairing-reject" -> Action.PAIRING_REJECT;
            case "forget-browser" -> Action.FORGET_BROWSER;
            case "forget-browsers" -> Action.FORGET_BROWSERS;
            default -> throw new IllegalArgumentException("Invalid developer method");
        };
        boolean valid = switch (action) {
            case STATUS, START, STOP_SESSION, PAIRING_STATUS -> argument == null;
            case IDENTIFY, STOP_PLAYBACK, RECEIPT -> id(argument) && !EMPTY_ID.equals(argument);
            case PAIRING_REJECT, FORGET_BROWSER -> id(argument);
            case PAIRING_APPROVE -> argument != null && argument.length() == 39
                    && argument.matches("[a-f0-9]{32}:[0-9]{6}");
            case FORGET_BROWSERS -> "all".equals(argument);
        };
        if (!valid) throw new IllegalArgumentException("Invalid developer argument");
        return new CompanionDeveloperCommand(action, argument);
    }

    private static boolean id(String value) {
        return value != null && value.length() == 32 && value.matches("[a-f0-9]{32}");
    }
}
