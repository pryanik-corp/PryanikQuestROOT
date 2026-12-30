package com.trinadhthatakula.wadb.internal.spake2;

import com.trinadhthatakula.wadb.internal.spake2.Curve25519;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Arrays;
import kotlin.Metadata;
import kotlin.UByte;
import kotlin.collections.ArraysKt;
import kotlin.enums.EnumEntries;
import kotlin.enums.EnumEntriesKt;
import kotlin.jvm.internal.DefaultConstructorMarker;
import kotlin.jvm.internal.Intrinsics;
import kotlin.text.CharsKt;

/* compiled from: Spake2.kt */
@Metadata(d1 = {"\u0000>\n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0010\u0012\n\u0002\b\u0002\n\u0002\u0018\u0002\n\u0002\b\u0003\n\u0002\u0018\u0002\n\u0002\b\u0005\n\u0002\u0010\u000b\n\u0002\b\t\n\u0002\u0010\u0002\n\u0000\n\u0002\u0018\u0002\n\u0002\b\b\b\u0000\u0018\u0000 %2\u00020\u0001:\u0002$%B+\b\u0007\u0012\u0006\u0010\u0002\u001a\u00020\u0003\u0012\u0006\u0010\u0004\u001a\u00020\u0005\u0012\u0006\u0010\u0006\u001a\u00020\u0005\u0012\b\b\u0002\u0010\u0007\u001a\u00020\bВў\u0006\u0004\b\t\u0010\nJ\u000e\u0010\u0017\u001a\u00020\u00052\u0006\u0010\u0018\u001a\u00020\u0005J\u000e\u0010\u0019\u001a\u00020\u00052\u0006\u0010\u001a\u001a\u00020\u0005J\u0006\u0010\u001b\u001a\u00020\u001cJ\u0014\u0010\u001d\u001a\u00020\u001c*\u00020\u001e2\u0006\u0010\u001f\u001a\u00020\u0005H\u0002J\u0018\u0010 \u001a\n !*\u0004\u0018\u00010\u00050\u00052\u0006\u0010\u001f\u001a\u00020\u0005H\u0002J\u0010\u0010\"\u001a\u00020\u00052\u0006\u0010#\u001a\u00020\u0005H\u0002R\u000e\u0010\u0002\u001a\u00020\u0003X\u0082\u0004Вў\u0006\u0002\n\u0000R\u000e\u0010\u0007\u001a\u00020\bX\u0082\u0004Вў\u0006\u0002\n\u0000R\u000e\u0010\u0004\u001a\u00020\u0005X\u0082\u0004Вў\u0006\u0002\n\u0000R\u000e\u0010\u0006\u001a\u00020\u0005X\u0082\u0004Вў\u0006\u0002\n\u0000R\u000e\u0010\u000b\u001a\u00020\fX\u0082\u000eВў\u0006\u0002\n\u0000R\u000e\u0010\r\u001a\u00020\u0005X\u0082\u000eВў\u0006\u0002\n\u0000R\u000e\u0010\u000e\u001a\u00020\u0005X\u0082\u000eВў\u0006\u0002\n\u0000R\u000e\u0010\u000f\u001a\u00020\u0005X\u0082\u000eВў\u0006\u0002\n\u0000R\u000e\u0010\u0010\u001a\u00020\u0005X\u0082\u000eВў\u0006\u0002\n\u0000R\u001a\u0010\u0011\u001a\u00020\u0012X\u0086\u000eВў\u0006\u000e\n\u0000\u001a\u0004\b\u0013\u0010\u0014\"\u0004\b\u0015\u0010\u0016ВЁ\u0006&"}, d2 = {"Lcom/trinadhthatakula/wadb/internal/spake2/Spake2Context;", "", "role", "Lcom/trinadhthatakula/wadb/internal/spake2/Spake2Role;", "myName", "", "theirName", "random", "Ljava/security/SecureRandom;", "<init>", "(Lcom/trinadhthatakula/wadb/internal/spake2/Spake2Role;[B[BLjava/security/SecureRandom;)V", "state", "Lcom/trinadhthatakula/wadb/internal/spake2/Spake2Context$State;", "privateKey", "passwordScalar", "passwordHash", "myMessage", "disablePasswordScalarHack", "", "getDisablePasswordScalarHack", "()Z", "setDisablePasswordScalarHack", "(Z)V", "generateMessage", "password", "processMessage", "theirMessage", "destroy", "", "updateWithLength", "Ljava/security/MessageDigest;", "data", "sha512", "kotlin.jvm.PlatformType", "doubled", "n", "State", "Companion", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
/* loaded from: classes.dex */
public final class Spake2Context {

    /* renamed from: Companion, reason: from kotlin metadata */
    public static final Companion INSTANCE;
    private static final Curve25519.Point M;
    private static final Curve25519.Point N;
    private boolean disablePasswordScalarHack;
    private byte[] myMessage;
    private final byte[] myName;
    private byte[] passwordHash;
    private byte[] passwordScalar;
    private byte[] privateKey;
    private final SecureRandom random;
    private final Spake2Role role;
    private State state;
    private final byte[] theirName;

    /* JADX WARN: 'this' call moved to the top of the method (can break code semantics) */
    public Spake2Context(Spake2Role role, byte[] myName, byte[] theirName) {
        this(role, myName, theirName, null, 8, null);
        Intrinsics.checkNotNullParameter(role, "role");
        Intrinsics.checkNotNullParameter(myName, "myName");
        Intrinsics.checkNotNullParameter(theirName, "theirName");
    }

    public Spake2Context(Spake2Role role, byte[] myName, byte[] theirName, SecureRandom random) {
        Intrinsics.checkNotNullParameter(role, "role");
        Intrinsics.checkNotNullParameter(myName, "myName");
        Intrinsics.checkNotNullParameter(theirName, "theirName");
        Intrinsics.checkNotNullParameter(random, "random");
        this.role = role;
        this.random = random;
        byte[] copyOf = Arrays.copyOf(myName, myName.length);
        Intrinsics.checkNotNullExpressionValue(copyOf, "copyOf(...)");
        this.myName = copyOf;
        byte[] copyOf2 = Arrays.copyOf(theirName, theirName.length);
        Intrinsics.checkNotNullExpressionValue(copyOf2, "copyOf(...)");
        this.theirName = copyOf2;
        this.state = State.INIT;
        this.privateKey = new byte[32];
        this.passwordScalar = new byte[32];
        this.passwordHash = new byte[0];
        this.myMessage = new byte[0];
    }

    public /* synthetic */ Spake2Context(Spake2Role spake2Role, byte[] bArr, byte[] bArr2, SecureRandom secureRandom, int i, DefaultConstructorMarker defaultConstructorMarker) {
        this(spake2Role, bArr, bArr2, (i & 8) != 0 ? new SecureRandom() : secureRandom);
    }

    private static final class State {
        static final State INIT = new State();
        static final State MSG_GENERATED = new State();
        static final State KEY_GENERATED = new State();
        static final State DESTROYED = new State();

        private State() {
        }
    }

    public final boolean getDisablePasswordScalarHack() {
        return this.disablePasswordScalarHack;
    }

    public final void setDisablePasswordScalarHack(boolean z) {
        this.disablePasswordScalarHack = z;
    }

    public final byte[] generateMessage(byte[] password) {
        Intrinsics.checkNotNullParameter(password, "password");
        if (this.state != State.INIT) {
            throw new IllegalStateException("generateMessage can only be called once".toString());
        }
        byte[] bArr = new byte[64];
        this.random.nextBytes(bArr);
        this.privateKey = Curve25519.INSTANCE.timesEight(Curve25519.INSTANCE.reduce(bArr));
        java.util.Arrays.fill(bArr, (byte) 0);
        Curve25519.Point multiply = Curve25519.INSTANCE.multiply(Curve25519.INSTANCE.getBASE(), this.privateKey);
        byte[] sha512 = sha512(password);
        Intrinsics.checkNotNullExpressionValue(sha512, "sha512(...)");
        this.passwordHash = sha512;
        byte[] reduce = Curve25519.INSTANCE.reduce(this.passwordHash);
        if (!this.disablePasswordScalarHack) {
            byte[] l = Curve25519.INSTANCE.getL();
            byte[] copyOf = Arrays.copyOf(l, l.length);
            Intrinsics.checkNotNullExpressionValue(copyOf, "copyOf(...)");
            for (int i = 0; i < 3; i++) {
                Curve25519.INSTANCE.addIf(reduce, copyOf, -((reduce[0] >>> i) & 1));
                copyOf = doubled(copyOf);
            }
        }
        this.passwordScalar = reduce;
        this.myMessage = Curve25519.INSTANCE.encode(Curve25519.INSTANCE.add(multiply, Curve25519.INSTANCE.multiply(this.role == Spake2Role.ALICE ? M : N, this.passwordScalar)));
        this.state = State.MSG_GENERATED;
        byte[] bArr2 = this.myMessage;
        byte[] copyOf2 = Arrays.copyOf(bArr2, bArr2.length);
        Intrinsics.checkNotNullExpressionValue(copyOf2, "copyOf(...)");
        return copyOf2;
    }

    public final byte[] processMessage(byte[] theirMessage) {
        Intrinsics.checkNotNullParameter(theirMessage, "theirMessage");
        if (this.state != State.MSG_GENERATED) {
            throw new IllegalStateException("call generateMessage first, and processMessage only once".toString());
        }
        if (theirMessage.length != 32) {
            throw new IllegalArgumentException("message must be 32 bytes".toString());
        }
        Curve25519.Point decode = Curve25519.INSTANCE.decode(theirMessage);
        if (decode == null) {
            throw new IllegalArgumentException("peer message is not a curve point");
        }
        byte[] encode = Curve25519.INSTANCE.encode(Curve25519.INSTANCE.multiply(Curve25519.INSTANCE.add(decode, Curve25519.INSTANCE.negate(Curve25519.INSTANCE.multiply(this.role == Spake2Role.ALICE ? N : M, this.passwordScalar))), this.privateKey));
        MessageDigest messageDigest;
        try {
            messageDigest = MessageDigest.getInstance("SHA-512");
        } catch (java.security.NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
        if (this.role == Spake2Role.ALICE) {
            Intrinsics.checkNotNull(messageDigest);
            updateWithLength(messageDigest, this.myName);
            updateWithLength(messageDigest, this.theirName);
            updateWithLength(messageDigest, this.myMessage);
            updateWithLength(messageDigest, theirMessage);
        } else {
            Intrinsics.checkNotNull(messageDigest);
            updateWithLength(messageDigest, this.theirName);
            updateWithLength(messageDigest, this.myName);
            updateWithLength(messageDigest, theirMessage);
            updateWithLength(messageDigest, this.myMessage);
        }
        updateWithLength(messageDigest, encode);
        updateWithLength(messageDigest, this.passwordHash);
        this.state = State.KEY_GENERATED;
        byte[] digest = messageDigest.digest();
        java.util.Arrays.fill(encode, (byte) 0);
        Intrinsics.checkNotNull(digest);
        return digest;
    }

    public final void destroy() {
        java.util.Arrays.fill(this.privateKey, (byte) 0);
        java.util.Arrays.fill(this.passwordScalar, (byte) 0);
        java.util.Arrays.fill(this.passwordHash, (byte) 0);
        java.util.Arrays.fill(this.myMessage, (byte) 0);
        java.util.Arrays.fill(this.myName, (byte) 0);
        java.util.Arrays.fill(this.theirName, (byte) 0);
        this.state = State.DESTROYED;
    }

    private final void updateWithLength(MessageDigest messageDigest, byte[] bArr) {
        byte[] bArr2 = new byte[8];
        long length = bArr.length;
        for (int i = 0; i < 8; i++) {
            bArr2[i] = (byte) (255 & length);
            length >>>= 8;
        }
        messageDigest.update(bArr2);
        messageDigest.update(bArr);
    }

    private final byte[] sha512(byte[] data) {
        try {
            return MessageDigest.getInstance("SHA-512").digest(data);
        } catch (java.security.NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    private final byte[] doubled(byte[] n) {
        byte[] bArr = new byte[32];
        int i = 0;
        for (int i2 = 0; i2 < 32; i2++) {
            int i3 = i | ((n[i2] & 0xFF) << 1);
            bArr[i2] = (byte) i3;
            i = i3 >>> 8;
        }
        return bArr;
    }

    /* compiled from: Spake2.kt */
    @Metadata(d1 = {"\u0000 \n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0002\b\u0003\n\u0002\u0018\u0002\n\u0002\b\u0002\n\u0002\u0010\u0012\n\u0000\n\u0002\u0010\u000e\n\u0000\b\u0086\u0003\u0018\u00002\u00020\u0001B\t\b\u0002Вў\u0006\u0004\b\u0002\u0010\u0003J\u0010\u0010\u0007\u001a\u00020\b2\u0006\u0010\t\u001a\u00020\nH\u0002R\u000e\u0010\u0004\u001a\u00020\u0005X\u0082\u0004Вў\u0006\u0002\n\u0000R\u000e\u0010\u0006\u001a\u00020\u0005X\u0082\u0004Вў\u0006\u0002\n\u0000ВЁ\u0006\u000b"}, d2 = {"Lcom/trinadhthatakula/wadb/internal/spake2/Spake2Context$Companion;", "", "<init>", "()V", "M", "Lcom/trinadhthatakula/wadb/internal/spake2/Curve25519$Point;", "N", "hex", "", "s", "", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
    public static final class Companion {
        public /* synthetic */ Companion(DefaultConstructorMarker defaultConstructorMarker) {
            this();
        }

        private Companion() {
        }

        /* JADX INFO: Access modifiers changed from: private */
        public final byte[] hex(String s) {
            int length = s.length() / 2;
            byte[] bArr = new byte[length];
            for (int i = 0; i < length; i++) {
                int i2 = i * 2;
                String substring = s.substring(i2, i2 + 2);
                Intrinsics.checkNotNullExpressionValue(substring, "substring(...)");
                bArr[i] = (byte) Integer.parseInt(substring, CharsKt.checkRadix(16));
            }
            return bArr;
        }
    }

    static {
        Companion companion = new Companion(null);
        INSTANCE = companion;
        Curve25519.Point decode = Curve25519.INSTANCE.decode(companion.hex("5ada7e4bf6ddd9adb6626d32131c6b5c51a1e347a3478f53cfcf441b88eed12e"));
        Intrinsics.checkNotNull(decode);
        M = decode;
        Curve25519.Point decode2 = Curve25519.INSTANCE.decode(companion.hex("10e3df0ae37d8e7a99b5fe74b44672103dbddcbd06af680d71329a11693bc778"));
        Intrinsics.checkNotNull(decode2);
        N = decode2;
    }
}
