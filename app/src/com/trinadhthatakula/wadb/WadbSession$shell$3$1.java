package com.trinadhthatakula.wadb;

import kotlin.Unit;
import kotlin.jvm.functions.Function1;
import kotlin.jvm.internal.Intrinsics;

final class WadbSession$shell$3$1 implements Function1<byte[], Unit> {
    private final Object receiver;

    WadbSession$shell$3$1(Object obj) {
        this.receiver = obj;
    }

    @Override // kotlin.jvm.functions.Function1
    public /* bridge */ Unit invoke(byte[] bArr) {
        invoke2(bArr);
        return Unit.INSTANCE;
    }

    public final void invoke2(byte[] p0) {
        Intrinsics.checkNotNullParameter(p0, "p0");
        try {
            ((ShellOutput) this.receiver).accept(p0);
        } catch (java.io.IOException e) {
            throw SneakyThrow.rethrow(e);
        }
    }
}
