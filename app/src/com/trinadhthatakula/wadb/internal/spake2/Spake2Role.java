package com.trinadhthatakula.wadb.internal.spake2;

public final class Spake2Role {
    public static final Spake2Role ALICE = new Spake2Role("ALICE", 0);
    public static final Spake2Role BOB = new Spake2Role("BOB", 1);

    private final String name;
    private final int ordinal;

    private Spake2Role(String name, int ordinal) {
        this.name = name;
        this.ordinal = ordinal;
    }

    public String name() {
        return this.name;
    }

    public int ordinal() {
        return this.ordinal;
    }

    public static Spake2Role valueOf(String str) {
        if ("ALICE".equals(str)) {
            return ALICE;
        }
        if ("BOB".equals(str)) {
            return BOB;
        }
        throw new IllegalArgumentException("No enum constant Spake2Role." + str);
    }

    public static Spake2Role[] values() {
        return new Spake2Role[]{ALICE, BOB};
    }
}
