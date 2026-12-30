package com.trinadhthatakula.wadb;

final class SneakyThrow {
    private SneakyThrow() {
    }

    @SuppressWarnings("unchecked")
    private static <E extends Throwable> void raise(Throwable t) throws E {
        throw (E) t;
    }

    static RuntimeException rethrow(Throwable t) {
        SneakyThrow.<RuntimeException>raise(t);
        return new RuntimeException(t);
    }
}
