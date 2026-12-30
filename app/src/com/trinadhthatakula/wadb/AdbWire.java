package com.trinadhthatakula.wadb;

import java.io.DataInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.Arrays;
import java.util.Iterator;
import java.util.List;
import kotlin.Metadata;
import kotlin.UByte;
import kotlin.Unit;
import kotlin.jvm.functions.Function0;
import kotlin.jvm.functions.Function1;
import kotlin.jvm.internal.DefaultConstructorMarker;
import kotlin.jvm.internal.Intrinsics;
import kotlin.text.Charsets;
import kotlin.text.StringsKt;

/* compiled from: AdbWire.kt */
@Metadata(d1 = {"\u0000Z\n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0002\b\u0003\n\u0002\u0018\u0002\n\u0000\n\u0002\u0010\b\n\u0002\b\u0002\n\u0002\u0010\u0002\n\u0002\b\u0003\n\u0002\u0010\u000e\n\u0000\n\u0002\u0010\u000b\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0002\u0010\u0012\n\u0000\n\u0002\u0018\u0002\n\u0002\b\u0006\n\u0002\u0018\u0002\n\u0002\b\f\b\u0000\u0018\u0000 -2\u00020\u0001:\u0003+,-B\u0017\u0012\u0006\u0010\u0002\u001a\u00020\u0003\u0012\u0006\u0010\u0004\u001a\u00020\u0005Вў\u0006\u0004\b\u0006\u0010\u0007J\u0006\u0010\r\u001a\u00020\u000eJ\u0006\u0010\u000f\u001a\u00020\u000eJ<\u0010\u0010\u001a\u00020\u000e2\u0006\u0010\u0011\u001a\u00020\u00122\b\b\u0002\u0010\u0013\u001a\u00020\u00142\u000e\b\u0002\u0010\u0015\u001a\b\u0012\u0004\u0012\u00020\u000e0\u00162\u0012\u0010\u0017\u001a\u000e\u0012\u0004\u0012\u00020\u0019\u0012\u0004\u0012\u00020\u000e0\u0018J\u000e\u0010\u001a\u001a\u00020\u001b2\u0006\u0010\u0011\u001a\u00020\u0012J\u0016\u0010\u001c\u001a\u00020\u000e2\u0006\u0010\u001d\u001a\u00020\u001b2\u0006\u0010\u001e\u001a\u00020\u0019J \u0010\u001f\u001a\u0004\u0018\u00010\u00192\u0006\u0010\u001d\u001a\u00020\u001b2\u000e\b\u0002\u0010 \u001a\b\u0012\u0004\u0012\u00020\u000e0\u0016J\u0010\u0010!\u001a\u00020\"2\u0006\u0010#\u001a\u00020\u000bH\u0002J\b\u0010$\u001a\u00020\"H\u0002J*\u0010%\u001a\u00020\u000e2\u0006\u0010&\u001a\u00020\u000b2\u0006\u0010'\u001a\u00020\u000b2\u0006\u0010(\u001a\u00020\u000b2\b\b\u0002\u0010\u001e\u001a\u00020\u0019H\u0002J\u0010\u0010)\u001a\u00020\u000b2\u0006\u0010*\u001a\u00020\u0019H\u0002R\u000e\u0010\u0004\u001a\u00020\u0005X\u0082\u0004Вў\u0006\u0002\n\u0000R\u000e\u0010\b\u001a\u00020\tX\u0082\u0004Вў\u0006\u0002\n\u0000R\u000e\u0010\n\u001a\u00020\u000bX\u0082\u000eВў\u0006\u0002\n\u0000R\u000e\u0010\f\u001a\u00020\u000bX\u0082\u000eВў\u0006\u0002\n\u0000ВЁ\u0006."}, d2 = {"Lcom/trinadhthatakula/wadb/AdbWire;", "", "input", "Ljava/io/InputStream;", "output", "Ljava/io/OutputStream;", "<init>", "(Ljava/io/InputStream;Ljava/io/OutputStream;)V", "reader", "Ljava/io/DataInputStream;", "nextStream", "", "peerMax", "requestTls", "", "acceptConnection", "readService", "service", "", "closeStdin", "", "onOpen", "Lkotlin/Function0;", "onData", "Lkotlin/Function1;", "", "openStream", "Lcom/trinadhthatakula/wadb/AdbWire$Stream;", "writeStream", "stream", "data", "readStream", "onWriteAcknowledged", "receiveFor", "Lcom/trinadhthatakula/wadb/AdbWire$Packet;", "local", "receive", "send", "type", "first", "second", "checksum", "bytes", "Stream", "Packet", "Companion", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
/* loaded from: classes.dex */
public final class AdbWire {

    @Deprecated
    public static final int CLSE = 1163086915;

    @Deprecated
    public static final int CNXN = 1314410051;
    private static final Companion Companion = new Companion(null);

    @Deprecated
    public static final int MAX_DATA = 262144;

    @Deprecated
    public static final int OKAY = 1497451343;

    @Deprecated
    public static final int OPEN = 1313165391;

    @Deprecated
    public static final int STLS = 1397511251;

    @Deprecated
    public static final int STLS_VERSION = 16777216;

    @Deprecated
    public static final int VERSION = 16777217;

    @Deprecated
    public static final int WRTE = 1163154007;
    private int nextStream;
    private final OutputStream output;
    private int peerMax;
    private final DataInputStream reader;

    public AdbWire(InputStream input, OutputStream output) {
        Intrinsics.checkNotNullParameter(input, "input");
        Intrinsics.checkNotNullParameter(output, "output");
        this.output = output;
        this.reader = new DataInputStream(input);
        this.nextStream = 1;
        this.peerMax = MAX_DATA;
    }

    public final void requestTls() throws IOException {
        byte[] bytes = "host::features=shell_v2\u0000".getBytes(Charsets.UTF_8);
        Intrinsics.checkNotNullExpressionValue(bytes, "getBytes(...)");
        send(CNXN, VERSION, MAX_DATA, bytes);
        Packet receive = receive();
        if (receive.getType() == 1397511251 && receive.getFirst() == 16777216) {
            if (receive.getData().length == 0) {
                send$default(this, STLS, STLS_VERSION, 0, null, 8, null);
                return;
            }
        }
        throw new IOException("The endpoint did not offer secure wireless debugging.");
    }

    public final void acceptConnection() throws IOException {
        Object obj;
        String removePrefix;
        Packet receive = receive();
        String trimEnd = StringsKt.trimEnd(StringsKt.decodeToString(receive.getData()), '\0');
        Iterator it = StringsKt.split((CharSequence) StringsKt.substringAfter(trimEnd, "::", ""), new char[]{';'}, false, 0).iterator();
        while (true) {
            if (!it.hasNext()) {
                obj = null;
                break;
            } else {
                obj = it.next();
                if (StringsKt.startsWith((CharSequence) obj, (CharSequence) "features=", false)) {
                    break;
                }
            }
        }
        String str = (String) obj;
        List split$default = (str == null || (removePrefix = StringsKt.removePrefix(str, (CharSequence) "features=")) == null) ? null : StringsKt.split((CharSequence) removePrefix, new char[]{','}, false, 0);
        if (receive.getType() != 1314410051 || receive.getFirst() < 16777217 || receive.getSecond() < 4096 || !StringsKt.startsWith((CharSequence) trimEnd, (CharSequence) "device::", false) || split$default == null || !split$default.contains("shell_v2")) {
            throw new IOException("The device did not accept a shell-v2 connection.");
        }
        this.peerMax = Math.min(MAX_DATA, receive.getSecond());
    }

    /* JADX WARN: Multi-variable type inference failed */
    public static /* synthetic */ void readService$default(AdbWire adbWire, String str, boolean z, Function0 function0, Function1 function1, int i, Object obj) throws IOException {
        if ((i & 2) != 0) {
            z = false;
        }
        if ((i & 4) != 0) {
            function0 = new Function0() { // from class: com.trinadhthatakula.wadb.AdbWire$$ExternalSyntheticLambda1
                @Override // kotlin.jvm.functions.Function0
                public final Object invoke() {
                    Unit unit;
                    unit = Unit.INSTANCE;
                    return unit;
                }
            };
        }
        adbWire.readService(str, z, function0, function1);
    }

    public final void readService(String service, boolean closeStdin, Function0<Unit> onOpen, Function1<? super byte[], Unit> onData) throws IOException {
        Intrinsics.checkNotNullParameter(service, "service");
        Intrinsics.checkNotNullParameter(onOpen, "onOpen");
        Intrinsics.checkNotNullParameter(onData, "onData");
        Stream openStream = openStream(service);
        onOpen.invoke();
        if (closeStdin) {
            writeStream(openStream, new byte[]{4, 0, 0, 0, 0});
        }
        while (true) {
            Object chunk = readStream$default(this, openStream, null, 2, null);
            if (chunk == null) {
                return;
            } else {
                onData.invoke((byte[]) chunk);
            }
        }
    }

    /* compiled from: AdbWire.kt */
    @Metadata(d1 = {"\u0000 \n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0000\n\u0002\u0010\b\n\u0002\b\n\n\u0002\u0010\u000b\n\u0002\b\u0003\n\u0002\u0010\u000e\n\u0000\b\u0086\b\u0018\u00002\u00020\u0001B\u0017\u0012\u0006\u0010\u0002\u001a\u00020\u0003\u0012\u0006\u0010\u0004\u001a\u00020\u0003Вў\u0006\u0004\b\u0005\u0010\u0006J\t\u0010\n\u001a\u00020\u0003HГ†\u0003J\t\u0010\u000b\u001a\u00020\u0003HГ†\u0003J\u001d\u0010\f\u001a\u00020\u00002\b\b\u0002\u0010\u0002\u001a\u00020\u00032\b\b\u0002\u0010\u0004\u001a\u00020\u0003HГ†\u0001J\u0014\u0010\r\u001a\u00020\u000e2\b\u0010\u000f\u001a\u0004\u0018\u00010\u0001HГ–\u0083\u0004J\n\u0010\u0010\u001a\u00020\u0003HГ–\u0081\u0004J\n\u0010\u0011\u001a\u00020\u0012HГ–\u0081\u0004R\u0011\u0010\u0002\u001a\u00020\u0003Вў\u0006\b\n\u0000\u001a\u0004\b\u0007\u0010\bR\u0011\u0010\u0004\u001a\u00020\u0003Вў\u0006\b\n\u0000\u001a\u0004\b\t\u0010\bВЁ\u0006\u0013"}, d2 = {"Lcom/trinadhthatakula/wadb/AdbWire$Stream;", "", "local", "", "remote", "<init>", "(II)V", "getLocal", "()I", "getRemote", "component1", "component2", "copy", "equals", "", "other", "hashCode", "toString", "", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
    public static final /* data */ class Stream {
        private final int local;
        private final int remote;

        public static /* synthetic */ Stream copy$default(Stream stream, int i, int i2, int i3, Object obj) {
            if ((i3 & 1) != 0) {
                i = stream.local;
            }
            if ((i3 & 2) != 0) {
                i2 = stream.remote;
            }
            return stream.copy(i, i2);
        }

        public final Stream copy(int local, int remote) {
            return new Stream(local, remote);
        }

        public boolean equals(Object other) {
            if (this == other) {
                return true;
            }
            if (!(other instanceof Stream)) {
                return false;
            }
            Stream stream = (Stream) other;
            return this.local == stream.local && this.remote == stream.remote;
        }

        public int hashCode() {
            return (Integer.hashCode(this.local) * 31) + Integer.hashCode(this.remote);
        }

        public String toString() {
            return "Stream(local=" + this.local + ", remote=" + this.remote + ")";
        }

        public Stream(int i, int i2) {
            this.local = i;
            this.remote = i2;
        }

        public final int getLocal() {
            return this.local;
        }

        public final int getRemote() {
            return this.remote;
        }
    }

    public final Stream openStream(String service) throws IOException {
        Intrinsics.checkNotNullParameter(service, "service");
        byte[] bytes = (service + "\u0000").getBytes(Charsets.UTF_8);
        Intrinsics.checkNotNullExpressionValue(bytes, "getBytes(...)");
        if (bytes.length > this.peerMax) {
            throw new IllegalArgumentException("ADB service request is too long.".toString());
        }
        int i = this.nextStream;
        this.nextStream = i + 1;
        send(OPEN, i, 0, bytes);
        Packet receiveFor = receiveFor(i);
        if (receiveFor.getType() != 1497451343 || receiveFor.getFirst() == 0) {
            throw new IOException("The device refused the ADB service.");
        }
        return new Stream(i, receiveFor.getFirst());
    }

    public final void writeStream(Stream stream, byte[] data) throws IOException {
        Intrinsics.checkNotNullParameter(stream, "stream");
        Intrinsics.checkNotNullParameter(data, "data");
        if (data.length > this.peerMax) {
            throw new IllegalArgumentException("Failed requirement.".toString());
        }
        send(WRTE, stream.getLocal(), stream.getRemote(), data);
    }

    /* JADX WARN: Multi-variable type inference failed */
    public static /* synthetic */ byte[] readStream$default(AdbWire adbWire, Stream stream, Function0 function0, int i, Object obj) throws IOException {
        if ((i & 2) != 0) {
            function0 = new Function0() { // from class: com.trinadhthatakula.wadb.AdbWire$$ExternalSyntheticLambda0
                @Override // kotlin.jvm.functions.Function0
                public final Object invoke() {
                    Unit unit;
                    unit = Unit.INSTANCE;
                    return unit;
                }
            };
        }
        return adbWire.readStream(stream, function0);
    }

    /* JADX WARN: Code restructure failed: missing block: B:10:0x0033, code lost:
    
        throw new java.io.IOException("Unexpected ADB stream ID.");
     */
    /*
        Code decompiled incorrectly, please refer to instructions dump.
        To view partially-correct add '--show-bad-code' argument
    */
    public final byte[] readStream(Stream r9, Function0<Unit> r10) throws IOException {
        Intrinsics.checkNotNullParameter(r9, "stream");
        Intrinsics.checkNotNullParameter(r10, "onWriteAcknowledged");
        while (true) {
            Packet packet = receiveFor(r9.getLocal());
            int first = packet.getFirst();
            int type = packet.getType();
            if (first != r9.getRemote()) {
                if (type != CLSE || first != 0) {
                    throw new IOException("Unexpected ADB stream ID.");
                }
            }
            if (type == CLSE) {
                send$default(this, CLSE, r9.getLocal(), r9.getRemote(), null, 8, null);
                return null;
            }
            if (type == WRTE) {
                send$default(this, OKAY, r9.getLocal(), r9.getRemote(), null, 8, null);
                return packet.getData();
            }
            if (type == OKAY) {
                r10.invoke();
                continue;
            }
            throw new IOException("Unexpected ADB stream packet.");
        }
    }

    /* compiled from: AdbWire.kt */
    @Metadata(d1 = {"\u0000(\n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0000\n\u0002\u0010\b\n\u0002\b\u0003\n\u0002\u0010\u0012\n\u0002\b\u000e\n\u0002\u0010\u000b\n\u0002\b\u0003\n\u0002\u0010\u000e\n\u0000\b\u0082\b\u0018\u00002\u00020\u0001B'\u0012\u0006\u0010\u0002\u001a\u00020\u0003\u0012\u0006\u0010\u0004\u001a\u00020\u0003\u0012\u0006\u0010\u0005\u001a\u00020\u0003\u0012\u0006\u0010\u0006\u001a\u00020\u0007Вў\u0006\u0004\b\b\u0010\tJ\t\u0010\u0010\u001a\u00020\u0003HГ†\u0003J\t\u0010\u0011\u001a\u00020\u0003HГ†\u0003J\t\u0010\u0012\u001a\u00020\u0003HГ†\u0003J\t\u0010\u0013\u001a\u00020\u0007HГ†\u0003J1\u0010\u0014\u001a\u00020\u00002\b\b\u0002\u0010\u0002\u001a\u00020\u00032\b\b\u0002\u0010\u0004\u001a\u00020\u00032\b\b\u0002\u0010\u0005\u001a\u00020\u00032\b\b\u0002\u0010\u0006\u001a\u00020\u0007HГ†\u0001J\u0014\u0010\u0015\u001a\u00020\u00162\b\u0010\u0017\u001a\u0004\u0018\u00010\u0001HГ–\u0083\u0004J\n\u0010\u0018\u001a\u00020\u0003HГ–\u0081\u0004J\n\u0010\u0019\u001a\u00020\u001aHГ–\u0081\u0004R\u0011\u0010\u0002\u001a\u00020\u0003Вў\u0006\b\n\u0000\u001a\u0004\b\n\u0010\u000bR\u0011\u0010\u0004\u001a\u00020\u0003Вў\u0006\b\n\u0000\u001a\u0004\b\f\u0010\u000bR\u0011\u0010\u0005\u001a\u00020\u0003Вў\u0006\b\n\u0000\u001a\u0004\b\r\u0010\u000bR\u0011\u0010\u0006\u001a\u00020\u0007Вў\u0006\b\n\u0000\u001a\u0004\b\u000e\u0010\u000fВЁ\u0006\u001b"}, d2 = {"Lcom/trinadhthatakula/wadb/AdbWire$Packet;", "", "type", "", "first", "second", "data", "", "<init>", "(III[B)V", "getType", "()I", "getFirst", "getSecond", "getData", "()[B", "component1", "component2", "component3", "component4", "copy", "equals", "", "other", "hashCode", "toString", "", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
    private static final /* data */ class Packet {
        private final byte[] data;
        private final int first;
        private final int second;
        private final int type;

        public static /* synthetic */ Packet copy$default(Packet packet, int i, int i2, int i3, byte[] bArr, int i4, Object obj) {
            if ((i4 & 1) != 0) {
                i = packet.type;
            }
            if ((i4 & 2) != 0) {
                i2 = packet.first;
            }
            if ((i4 & 4) != 0) {
                i3 = packet.second;
            }
            if ((i4 & 8) != 0) {
                bArr = packet.data;
            }
            return packet.copy(i, i2, i3, bArr);
        }

        public final Packet copy(int type, int first, int second, byte[] data) {
            Intrinsics.checkNotNullParameter(data, "data");
            return new Packet(type, first, second, data);
        }

        public boolean equals(Object other) {
            if (this == other) {
                return true;
            }
            if (!(other instanceof Packet)) {
                return false;
            }
            Packet packet = (Packet) other;
            return this.type == packet.type && this.first == packet.first && this.second == packet.second && Intrinsics.areEqual(this.data, packet.data);
        }

        public int hashCode() {
            return (((((Integer.hashCode(this.type) * 31) + Integer.hashCode(this.first)) * 31) + Integer.hashCode(this.second)) * 31) + Arrays.hashCode(this.data);
        }

        public String toString() {
            return "Packet(type=" + this.type + ", first=" + this.first + ", second=" + this.second + ", data=" + Arrays.toString(this.data) + ")";
        }

        public Packet(int i, int i2, int i3, byte[] data) {
            Intrinsics.checkNotNullParameter(data, "data");
            this.type = i;
            this.first = i2;
            this.second = i3;
            this.data = data;
        }

        public final byte[] getData() {
            return this.data;
        }

        public final int getFirst() {
            return this.first;
        }

        public final int getSecond() {
            return this.second;
        }

        public final int getType() {
            return this.type;
        }
    }

    private final Packet receiveFor(int local) throws IOException {
        while (true) {
            Packet receive = receive();
            if (receive.getSecond() == local) {
                return receive;
            }
            int second = receive.getSecond();
            if (1 > second || second >= local || (receive.getType() != 1163086915 && receive.getType() != 1497451343)) {
                break;
            }
        }
        throw new IOException("Unexpected ADB stream ID.");
    }

    private final Packet receive() throws IOException {
        byte[] bArr = new byte[24];
        this.reader.readFully(bArr);
        ByteBuffer order = ByteBuffer.wrap(bArr).order(ByteOrder.LITTLE_ENDIAN);
        int i = order.getInt();
        int i2 = order.getInt();
        int i3 = order.getInt();
        int i4 = order.getInt();
        int i5 = order.getInt();
        if (order.getInt() != (~i) || i4 < 0 || i4 >= 262145) {
            throw new IOException("Invalid ADB packet header.");
        }
        byte[] bArr2 = new byte[i4];
        this.reader.readFully(bArr2);
        if (i5 == 0 || i5 == checksum(bArr2)) {
            return new Packet(i, i2, i3, bArr2);
        }
        throw new IOException("Invalid ADB checksum.");
    }

    static /* synthetic */ void send$default(AdbWire adbWire, int i, int i2, int i3, byte[] bArr, int i4, Object obj) throws IOException {
        if ((i4 & 8) != 0) {
            bArr = new byte[0];
        }
        adbWire.send(i, i2, i3, bArr);
    }

    private final synchronized void send(int type, int first, int second, byte[] data) throws IOException {
        this.output.write(ByteBuffer.allocate(24).order(ByteOrder.LITTLE_ENDIAN).putInt(type).putInt(first).putInt(second).putInt(data.length).putInt(checksum(data)).putInt(~type).array());
        this.output.write(data);
        this.output.flush();
    }

    private final int checksum(byte[] bytes) {
        int i = 0;
        for (byte b : bytes) {
            i += b & 0xFF;
        }
        return i;
    }

    /* compiled from: AdbWire.kt */
    @Metadata(d1 = {"\u0000\u0014\n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0002\b\u0003\n\u0002\u0010\b\n\u0002\b\t\b\u0082\u0003\u0018\u00002\u00020\u0001B\t\b\u0002Вў\u0006\u0004\b\u0002\u0010\u0003R\u000e\u0010\u0004\u001a\u00020\u0005X\u0086TВў\u0006\u0002\n\u0000R\u000e\u0010\u0006\u001a\u00020\u0005X\u0086TВў\u0006\u0002\n\u0000R\u000e\u0010\u0007\u001a\u00020\u0005X\u0086TВў\u0006\u0002\n\u0000R\u000e\u0010\b\u001a\u00020\u0005X\u0086TВў\u0006\u0002\n\u0000R\u000e\u0010\t\u001a\u00020\u0005X\u0086TВў\u0006\u0002\n\u0000R\u000e\u0010\n\u001a\u00020\u0005X\u0086TВў\u0006\u0002\n\u0000R\u000e\u0010\u000b\u001a\u00020\u0005X\u0086TВў\u0006\u0002\n\u0000R\u000e\u0010\f\u001a\u00020\u0005X\u0086TВў\u0006\u0002\n\u0000R\u000e\u0010\r\u001a\u00020\u0005X\u0086TВў\u0006\u0002\n\u0000ВЁ\u0006\u000e"}, d2 = {"Lcom/trinadhthatakula/wadb/AdbWire$Companion;", "", "<init>", "()V", "VERSION", "", "STLS_VERSION", "MAX_DATA", "CNXN", "STLS", "OPEN", "OKAY", "WRTE", "CLSE", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
    private static final class Companion {
        public /* synthetic */ Companion(DefaultConstructorMarker defaultConstructorMarker) {
            this();
        }

        private Companion() {
        }
    }
}
