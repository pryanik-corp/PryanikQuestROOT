package com.trinadhthatakula.wadb;

import com.trinadhthatakula.wadb.AdbWire;
import java.io.Closeable;
import java.io.IOException;
import java.io.InputStream;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import kotlin.Metadata;
import kotlin.jvm.internal.Intrinsics;
import kotlin.text.Charsets;

/* compiled from: WadbTerminal.kt */
@Metadata(d1 = {"\u0000H\n\u0002\u0018\u0002\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0002\b\u0003\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0002\b\u0003\n\u0002\u0010\u0002\n\u0000\n\u0002\u0010\u000e\n\u0002\b\u0003\n\u0002\u0010\u0012\n\u0002\b\u0002\b\u0007\u0018\u00002\u00020\u0001B!\b\u0000\u0012\u0006\u0010\u0002\u001a\u00020\u0003\u0012\u0006\u0010\u0004\u001a\u00020\u0005\u0012\u0006\u0010\u0006\u001a\u00020\u0007¢\u0006\u0004\b\b\u0010\tJ\u000e\u0010\u0012\u001a\u00020\u00132\u0006\u0010\u0014\u001a\u00020\u0015J\u0006\u0010\u0016\u001a\u00020\u0013J\u0010\u0010\u0017\u001a\u00020\u00132\u0006\u0010\u0018\u001a\u00020\u0019H\u0002J\b\u0010\u001a\u001a\u00020\u0013H\u0016R\u000e\u0010\u0002\u001a\u00020\u0003X\u0082\u0004¢\u0006\u0002\n\u0000R\u000e\u0010\u0004\u001a\u00020\u0005X\u0082\u0004¢\u0006\u0002\n\u0000R\u000e\u0010\u0006\u001a\u00020\u0007X\u0082\u0004¢\u0006\u0002\n\u0000R\u000e\u0010\n\u001a\u00020\u000bX\u0082\u0004¢\u0006\u0002\n\u0000R\u000e\u0010\f\u001a\u00020\rX\u0082\u0004¢\u0006\u0002\n\u0000R\u0011\u0010\u000e\u001a\u00020\u000f¢\u0006\b\n\u0000\u001a\u0004\b\u0010\u0010\u0011¨\u0006\u001b"}, d2 = {"Lcom/trinadhthatakula/wadb/WadbTerminal;", "Ljava/io/Closeable;", "session", "Lcom/trinadhthatakula/wadb/WadbSession;", "wire", "Lcom/trinadhthatakula/wadb/AdbWire;", "stream", "Lcom/trinadhthatakula/wadb/AdbWire$Stream;", "<init>", "(Lcom/trinadhthatakula/wadb/WadbSession;Lcom/trinadhthatakula/wadb/AdbWire;Lcom/trinadhthatakula/wadb/AdbWire$Stream;)V", "closed", "Ljava/util/concurrent/atomic/AtomicBoolean;", "writePermit", "Ljava/util/concurrent/Semaphore;", "output", "Ljava/io/InputStream;", "getOutput", "()Ljava/io/InputStream;", "sendLine", "", "command", "", "interrupt", "write", "bytes", "", "close", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
/* loaded from: classes.dex */
public final class WadbTerminal implements Closeable {
    private final AtomicBoolean closed;
    private final InputStream output;
    private final WadbSession session;
    final AdbWire.Stream stream;
    final AdbWire wire;
    final Semaphore writePermit;

    public WadbTerminal(WadbSession session, AdbWire wire, AdbWire.Stream stream) {
        Intrinsics.checkNotNullParameter(session, "session");
        Intrinsics.checkNotNullParameter(wire, "wire");
        Intrinsics.checkNotNullParameter(stream, "stream");
        this.session = session;
        this.wire = wire;
        this.stream = stream;
        this.closed = new AtomicBoolean(false);
        this.writePermit = new Semaphore(1);
        this.output = new WadbTerminal$output$1(this);
    }

    public final InputStream getOutput() {
        return this.output;
    }

    public final void sendLine(String command) throws IOException {
        Intrinsics.checkNotNullParameter(command, "command");
        byte[] bytes = (command + "\n").getBytes(Charsets.UTF_8);
        Intrinsics.checkNotNullExpressionValue(bytes, "getBytes(...)");
        if (bytes.length > 4001) {
            throw new IllegalArgumentException("Enter a single line of at most 4000 UTF-8 bytes.".toString());
        }
        for (int i = 0; i < command.length(); i++) {
            char c = command.charAt(i);
            if (c == '\0' || c == '\r' || c == '\n') {
                throw new IllegalArgumentException("Enter a single line of at most 4000 UTF-8 bytes.".toString());
            }
        }
        write(bytes);
    }

    public final void interrupt() throws IOException {
        write(new byte[]{3});
    }

    private final void write(byte[] bytes) throws IOException {
        if (this.closed.get()) {
            throw new IOException("Terminal is closed.");
        }
        try {
            if (!this.writePermit.tryAcquire(5L, TimeUnit.SECONDS)) {
                throw new IOException("Terminal input was not acknowledged.");
            }
            if (this.closed.get()) {
                throw new IOException("Terminal is closed.");
            }
            this.wire.writeStream(this.stream, bytes);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IOException("Terminal input interrupted.", e);
        }
    }

    @Override // java.io.Closeable, java.lang.AutoCloseable
    public void close() {
        if (this.closed.compareAndSet(false, true)) {
            this.writePermit.release();
            this.session.close();
        }
    }
}
