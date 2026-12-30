package com.trinadhthatakula.wadb;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import kotlin.Metadata;
import kotlin.UByte;
import kotlin.jvm.internal.Intrinsics;

/* compiled from: ShellOutput.kt */
@Metadata(d1 = {"\u0000:\n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0000\n\u0002\u0010\b\n\u0002\b\u0003\n\u0002\u0018\u0002\n\u0002\b\u0002\n\u0002\u0018\u0002\n\u0002\b\u0006\n\u0002\u0010\u000b\n\u0000\n\u0002\u0010\u0002\n\u0000\n\u0002\u0010\u0012\n\u0000\n\u0002\u0018\u0002\n\u0000\b\u0000\u0018\u00002\u00020\u0001B\u000f\u0012\u0006\u0010\u0002\u001a\u00020\u0003¢\u0006\u0004\b\u0004\u0010\u0005J\u000e\u0010\u0012\u001a\u00020\u00132\u0006\u0010\u0014\u001a\u00020\u0015J\u0006\u0010\u0016\u001a\u00020\u0017R\u000e\u0010\u0002\u001a\u00020\u0003X\u0082\u0004¢\u0006\u0002\n\u0000R\u000e\u0010\u0006\u001a\u00020\u0007X\u0082\u0004¢\u0006\u0002\n\u0000R\u000e\u0010\b\u001a\u00020\u0007X\u0082\u0004¢\u0006\u0002\n\u0000R\u0016\u0010\t\u001a\n \u000b*\u0004\u0018\u00010\n0\nX\u0082\u0004¢\u0006\u0002\n\u0000R\u000e\u0010\f\u001a\u00020\u0003X\u0082\u000e¢\u0006\u0002\n\u0000R\u000e\u0010\r\u001a\u00020\u0003X\u0082\u000e¢\u0006\u0002\n\u0000R\u0012\u0010\u000e\u001a\u0004\u0018\u00010\u0003X\u0082\u000e¢\u0006\u0004\n\u0002\u0010\u000fR\u000e\u0010\u0010\u001a\u00020\u0011X\u0082\u000e¢\u0006\u0002\n\u0000¨\u0006\u0018"}, d2 = {"Lcom/trinadhthatakula/wadb/ShellOutput;", "", "limit", "", "<init>", "(I)V", "stdout", "Ljava/io/ByteArrayOutputStream;", "stderr", "header", "Ljava/nio/ByteBuffer;", "kotlin.jvm.PlatformType", "remaining", "channel", "exitCode", "Ljava/lang/Integer;", "truncated", "", "accept", "", "bytes", "", "result", "Lcom/trinadhthatakula/wadb/WadbShellResult;", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
/* loaded from: classes.dex */
public final class ShellOutput {
    private int channel;
    private Integer exitCode;
    private final int limit;
    private int remaining;
    private boolean truncated;
    private final ByteArrayOutputStream stdout = new ByteArrayOutputStream();
    private final ByteArrayOutputStream stderr = new ByteArrayOutputStream();
    private final ByteBuffer header = ByteBuffer.allocate(5).order(ByteOrder.LITTLE_ENDIAN);

    public ShellOutput(int i) {
        this.limit = i;
    }

    public final void accept(byte[] bytes) throws IOException {
        int i;
        Intrinsics.checkNotNullParameter(bytes, "bytes");
        int i2 = 0;
        while (i2 < bytes.length) {
            if (this.exitCode != null) {
                throw new IOException("Unexpected output after shell exit.");
            }
            if (this.remaining == 0) {
                int min = Math.min(this.header.remaining(), bytes.length - i2);
                this.header.put(bytes, i2, min);
                i2 += min;
                if (this.header.hasRemaining()) {
                    return;
                }
                this.header.flip();
                this.channel = this.header.get();
                this.remaining = this.header.getInt();
                this.header.clear();
                int i3 = this.channel;
                if (1 > i3 || i3 >= 4 || (i = this.remaining) < 0 || (i3 == 3 && i != 1)) {
                    throw new IOException("Invalid shell-v2 frame.");
                }
            }
            int min2 = Math.min(this.remaining, bytes.length - i2);
            if (min2 != 0) {
                if (this.channel == 3) {
                    this.exitCode = Integer.valueOf(bytes[i2] & UByte.MAX_VALUE);
                } else {
                    int min3 = Math.min(min2, (this.limit - this.stdout.size()) - this.stderr.size());
                    (this.channel == 1 ? this.stdout : this.stderr).write(bytes, i2, min3);
                    if (min3 < min2) {
                        this.truncated = true;
                    }
                }
                i2 += min2;
                this.remaining -= min2;
            }
        }
    }

    public final WadbShellResult result() throws IOException {
        if (this.remaining != 0 || this.header.position() != 0) {
            throw new IOException("Incomplete shell-v2 frame.");
        }
        String byteArrayOutputStream = this.stdout.toString("UTF-8");
        Intrinsics.checkNotNullExpressionValue(byteArrayOutputStream, "toString(...)");
        String byteArrayOutputStream2 = this.stderr.toString("UTF-8");
        Intrinsics.checkNotNullExpressionValue(byteArrayOutputStream2, "toString(...)");
        Integer num = this.exitCode;
        if (num != null) {
            return new WadbShellResult(byteArrayOutputStream, byteArrayOutputStream2, num.intValue(), this.truncated);
        }
        throw new IOException("Shell closed without an exit status.");
    }
}
