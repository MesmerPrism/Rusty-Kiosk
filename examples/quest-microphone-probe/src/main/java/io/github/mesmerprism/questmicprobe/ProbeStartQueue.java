package io.github.mesmerprism.questmicprobe;

import java.util.function.BooleanSupplier;
import java.util.function.Consumer;

/** Orders an armed start and the corresponding Stop under one lock. */
final class ProbeStartQueue {
    record Request(int source, boolean keyword, long deadline) {}

    private Request pending;

    synchronized void arm(int source, boolean keyword, long deadline) {
        pending = new Request(source, keyword, deadline);
    }

    synchronized void dispatch(long now, Consumer<Request> start) {
        Request request = pending;
        pending = null;
        if (request != null && request.deadline() >= now) start.accept(request);
    }

    synchronized boolean stop(BooleanSupplier stopSession) {
        boolean cancelled = pending != null;
        pending = null;
        return stopSession.getAsBoolean() || cancelled;
    }
}
