package com.trinadhthatakula.wadb;

import com.trinadhthatakula.wadb.AdbWire;
import java.io.IOException;
import java.io.InputStream;
import java.util.concurrent.Semaphore;
import kotlin.Metadata;
import kotlin.UByte;
import kotlin.Unit;
import kotlin.collections.ArraysKt;
import kotlin.jvm.functions.Function0;
import kotlin.jvm.internal.Intrinsics;

/* compiled from: WadbTerminal.kt */
@Metadata(d1 = {"\u0000%\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0010\u0012\n\u0000\n\u0002\u0010\b\n\u0000\n\u0002\u0010\u000b\n\u0002\b\u0005\n\u0002\u0010\u0002\n\u0000*\u0001\u0000\b\n\u0018\u00002\u00020\u0001J\b\u0010\b\u001a\u00020\u0005H\u0016J \u0010\b\u001a\u00020\u00052\u0006\u0010\t\u001a\u00020\u00032\u0006\u0010\n\u001a\u00020\u00052\u0006\u0010\u000b\u001a\u00020\u0005H\u0016J\b\u0010\f\u001a\u00020\rH\u0016R\u000e\u0010\u0002\u001a\u00020\u0003X\u0082\u000e¢\u0006\u0002\n\u0000R\u000e\u0010\u0004\u001a\u00020\u0005X\u0082\u000e¢\u0006\u0002\n\u0000R\u000e\u0010\u0006\u001a\u00020\u0007X\u0082\u000e¢\u0006\u0002\n\u0000¨\u0006\u000e"}, d2 = {"com/trinadhthatakula/wadb/WadbTerminal$output$1", "Ljava/io/InputStream;", "buffer", "", "offset", "", "eof", "", "read", "bytes", "off", "len", "close", "", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
/* loaded from: classes.dex */
public final class WadbTerminal$output$1 extends InputStream {
    private byte[] buffer = new byte[0];
    private boolean eof;
    private int offset;
    final /* synthetic */ WadbTerminal this$0;

    WadbTerminal$output$1(WadbTerminal wadbTerminal) {
        this.this$0 = wadbTerminal;
    }

    @Override // java.io.InputStream
    public int read() throws IOException {
        byte[] bArr = new byte[1];
        if (read(bArr) == -1) {
            return -1;
        }
        return bArr[0] & UByte.MAX_VALUE;
    }

    @Override // java.io.InputStream
    public int read(byte[] bytes, int off, int len) throws IOException {
        AdbWire adbWire;
        AdbWire.Stream stream;
        Intrinsics.checkNotNullParameter(bytes, "bytes");
        if (off < 0 || len < 0 || off > bytes.length - len) {
            throw new IndexOutOfBoundsException();
        }
        if (len == 0) {
            return 0;
        }
        while (true) {
            int i = this.offset;
            byte[] bArr = this.buffer;
            if (i == bArr.length) {
                if (this.eof) {
                    return -1;
                }
                adbWire = this.this$0.wire;
                stream = this.this$0.stream;
                final WadbTerminal wadbTerminal = this.this$0;
                byte[] readStream = adbWire.readStream(stream, new Function0() { // from class: com.trinadhthatakula.wadb.WadbTerminal$output$1$$ExternalSyntheticLambda0
                    @Override // kotlin.jvm.functions.Function0
                    public final Object invoke() {
                        Unit read$lambda$0;
                        read$lambda$0 = WadbTerminal$output$1.read$lambda$0(wadbTerminal);
                        return read$lambda$0;
                    }
                });
                if (readStream == null) {
                    this.eof = true;
                    this.this$0.close();
                    return -1;
                }
                this.buffer = readStream;
                this.offset = 0;
            } else {
                int min = Math.min(len, bArr.length - i);
                byte[] bArr2 = this.buffer;
                int i2 = this.offset;
                ArraysKt.copyInto(bArr2, bytes, off, i2, i2 + min);
                this.offset += min;
                return min;
            }
        }
    }

    /* JADX INFO: Access modifiers changed from: private */
    public static final Unit read$lambda$0(WadbTerminal wadbTerminal) {
        Semaphore semaphore;
        semaphore = wadbTerminal.writePermit;
        semaphore.release();
        return Unit.INSTANCE;
    }

    @Override // java.io.InputStream, java.io.Closeable, java.lang.AutoCloseable
    public void close() {
        this.this$0.close();
    }
}
