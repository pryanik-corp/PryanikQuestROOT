package com.trinadhthatakula.wadb.internal.spake2;

import java.math.BigInteger;
import java.util.Arrays;
import kotlin.KotlinVersion;
import kotlin.Metadata;
import kotlin.UByte;
import kotlin.collections.ArraysKt;
import kotlin.jvm.internal.Intrinsics;
import kotlin.uuid.Uuid;

/* compiled from: Curve25519.kt */
@Metadata(d1 = {"\u0000J\n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0002\b\u0003\n\u0002\u0010\u0016\n\u0002\b\u0002\n\u0002\u0018\u0002\n\u0002\b\t\n\u0002\u0010\u0012\n\u0002\b\u0007\n\u0002\u0010\u0002\n\u0002\b\u0005\n\u0002\u0010\t\n\u0002\b\u0004\n\u0002\u0010\b\n\u0000\n\u0002\u0010\u000b\n\u0002\b\b\n\u0002\u0018\u0002\n\u0002\b\u0014\bГЂ\u0002\u0018\u00002\u00020\u0001:\u0001CB\t\b\u0002Вў\u0006\u0004\b\u0002\u0010\u0003J\b\u0010\u0004\u001a\u00020\u0005H\u0002J\u0010\u0010\u0006\u001a\u00020\u00052\u0006\u0010\u0007\u001a\u00020\bH\u0002J\u0018\u0010\u0016\u001a\u00020\u00052\u0006\u0010\u0017\u001a\u00020\u00052\u0006\u0010\u0018\u001a\u00020\u0005H\u0002J\u0010\u0010\u0019\u001a\u00020\u001a2\u0006\u0010\u001b\u001a\u00020\u0005H\u0002J \u0010\u001c\u001a\u00020\u001a2\u0006\u0010\u001d\u001a\u00020\u00052\u0006\u0010\u001e\u001a\u00020\u00052\u0006\u0010\u001f\u001a\u00020 H\u0002J\u0018\u0010!\u001a\u00020\u001a2\u0006\u0010\u001b\u001a\u00020\u00122\u0006\u0010\"\u001a\u00020\u0005H\u0002J\u0018\u0010#\u001a\u00020\u001a2\u0006\u0010\u001b\u001a\u00020\u00052\u0006\u0010\"\u001a\u00020\u0012H\u0002J\u0010\u0010$\u001a\u00020%2\u0006\u0010\u0018\u001a\u00020\u0005H\u0002J\u0018\u0010&\u001a\u00020'2\u0006\u0010\u0018\u001a\u00020\u00052\u0006\u0010\u001f\u001a\u00020\u0005H\u0002J \u0010(\u001a\u00020\u001a2\u0006\u0010\u001b\u001a\u00020\u00052\u0006\u0010\u0018\u001a\u00020\u00052\u0006\u0010\u001f\u001a\u00020\u0005H\u0002J \u0010)\u001a\u00020\u001a2\u0006\u0010\u001b\u001a\u00020\u00052\u0006\u0010\u0018\u001a\u00020\u00052\u0006\u0010\u001f\u001a\u00020\u0005H\u0002J \u0010*\u001a\u00020\u001a2\u0006\u0010\u001b\u001a\u00020\u00052\u0006\u0010\u0018\u001a\u00020\u00052\u0006\u0010\u001f\u001a\u00020\u0005H\u0002J\u0018\u0010+\u001a\u00020\u001a2\u0006\u0010\u001b\u001a\u00020\u00052\u0006\u0010\u0018\u001a\u00020\u0005H\u0002J\u0018\u0010,\u001a\u00020\u001a2\u0006\u0010\u001b\u001a\u00020\u00052\u0006\u0010-\u001a\u00020\u0005H\u0002J\u0018\u0010.\u001a\u00020\u001a2\u0006\u0010\u001b\u001a\u00020\u00052\u0006\u0010-\u001a\u00020\u0005H\u0002J\b\u0010/\u001a\u000200H\u0002J\u0018\u00101\u001a\u00020\u001a2\u0006\u0010\u001d\u001a\u0002002\u0006\u0010\u001e\u001a\u000200H\u0002J \u00102\u001a\u00020\u001a2\u0006\u0010\u001d\u001a\u0002002\u0006\u0010\u001e\u001a\u0002002\u0006\u0010\u001f\u001a\u00020 H\u0002J\u0016\u0010(\u001a\u0002002\u0006\u0010\u001d\u001a\u0002002\u0006\u0010\u001e\u001a\u000200J\u000e\u00103\u001a\u0002002\u0006\u0010\u001d\u001a\u000200J\u0016\u00104\u001a\u0002002\u0006\u0010\u001e\u001a\u0002002\u0006\u00105\u001a\u00020\u0012J\u000e\u00106\u001a\u00020\u00122\u0006\u0010\u001d\u001a\u000200J\u0010\u00107\u001a\u0004\u0018\u0001002\u0006\u00108\u001a\u00020\u0012J\u000e\u0010<\u001a\u00020\u00122\u0006\u0010=\u001a\u00020\u0012J\u000e\u0010>\u001a\u00020\u00122\u0006\u0010\"\u001a\u00020\u0012J\u001e\u0010?\u001a\u00020\u001a2\u0006\u0010@\u001a\u00020\u00122\u0006\u0010A\u001a\u00020\u00122\u0006\u0010B\u001a\u00020%R\u0016\u0010\t\u001a\n \n*\u0004\u0018\u00010\b0\bX\u0082\u0004Вў\u0006\u0002\n\u0000R\u000e\u0010\u000b\u001a\u00020\u0005X\u0082\u0004Вў\u0006\u0002\n\u0000R\u000e\u0010\f\u001a\u00020\u0005X\u0082\u0004Вў\u0006\u0002\n\u0000R\u0016\u0010\r\u001a\n \n*\u0004\u0018\u00010\b0\bX\u0082\u0004Вў\u0006\u0002\n\u0000R\u000e\u0010\u000e\u001a\u00020\u0005X\u0082\u0004Вў\u0006\u0002\n\u0000R\u000e\u0010\u000f\u001a\u00020\u0005X\u0082\u0004Вў\u0006\u0002\n\u0000R\u000e\u0010\u0010\u001a\u00020\u0005X\u0082\u0004Вў\u0006\u0002\n\u0000R\u0011\u0010\u0011\u001a\u00020\u0012Вў\u0006\b\n\u0000\u001a\u0004\b\u0013\u0010\u0014R\u000e\u0010\u0015\u001a\u00020\u0005X\u0082\u0004Вў\u0006\u0002\n\u0000R\u0011\u00109\u001a\u000200Вў\u0006\b\n\u0000\u001a\u0004\b:\u0010;ВЁ\u0006D"}, d2 = {"Lcom/trinadhthatakula/wadb/internal/spake2/Curve25519;", "", "<init>", "()V", "gf", "", "gfOf", "v", "Ljava/math/BigInteger;", "P", "kotlin.jvm.PlatformType", "GF0", "GF1", "D_BIG", "D", "D2", "SQRT_M1", "L", "", "getL", "()[B", "L_LIMBS", "set", "r", "a", "carry", "", "o", "select", "p", "q", "b", "", "pack25519", "n", "unpack25519", "parity", "", "notEqual", "", "add", "sub", "mul", "square", "invert", "i", "pow2523", "identity", "Lcom/trinadhthatakula/wadb/internal/spake2/Curve25519$Point;", "addInPlace", "conditionalSwap", "negate", "multiply", "s", "encode", "decode", "bytes", "BASE", "getBASE", "()Lcom/trinadhthatakula/wadb/internal/spake2/Curve25519$Point;", "reduce", "bytes64", "timesEight", "addIf", "dest", "src", "mask", "Point", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
/* loaded from: classes.dex */
public final class Curve25519 {
    private static final Point BASE;
    private static final long[] D;
    private static final long[] D2;
    private static final BigInteger D_BIG;
    private static final long[] GF0;
    private static final long[] GF1;
    public static final Curve25519 INSTANCE;
    private static final byte[] L;
    private static final long[] L_LIMBS;
    private static final BigInteger P;
    private static final long[] SQRT_M1;

    private Curve25519() {
    }

    private final long[] gf() {
        return new long[16];
    }

    private final long[] gfOf(BigInteger v) {
        long[] gf = gf();
        for (int i = 0; i < 16; i++) {
            gf[i] = v.shiftRight(i * 16).longValue() & 65535;
        }
        return gf;
    }

    static {
        Curve25519 curve25519 = new Curve25519();
        INSTANCE = curve25519;
        BigInteger subtract = BigInteger.ONE.shiftLeft(KotlinVersion.MAX_COMPONENT_VALUE).subtract(BigInteger.valueOf(19L));
        P = subtract;
        GF0 = curve25519.gf();
        long[] gf = curve25519.gf();
        int i = 0;
        gf[0] = 1;
        GF1 = gf;
        BigInteger D_BIG2 = BigInteger.valueOf(-121665L).mod(subtract).multiply(BigInteger.valueOf(121666L).modInverse(subtract)).mod(subtract);
        D_BIG = D_BIG2;
        Intrinsics.checkNotNullExpressionValue(D_BIG2, "D_BIG");
        D = curve25519.gfOf(D_BIG2);
        BigInteger mod = D_BIG2.shiftLeft(1).mod(subtract);
        Intrinsics.checkNotNullExpressionValue(mod, "mod(...)");
        D2 = curve25519.gfOf(mod);
        BigInteger modPow = BigInteger.valueOf(2L).modPow(subtract.subtract(BigInteger.ONE).shiftRight(2), subtract);
        Intrinsics.checkNotNullExpressionValue(modPow, "modPow(...)");
        SQRT_M1 = curve25519.gfOf(modPow);
        BigInteger add = BigInteger.ONE.shiftLeft(252).add(new BigInteger("27742317777372353535851937790883648493"));
        byte[] bArr = new byte[32];
        for (int i2 = 0; i2 < 32; i2++) {
            bArr[i2] = (byte) add.shiftRight(i2 * 8).intValue();
        }
        L = bArr;
        long[] jArr = new long[32];
        for (int i3 = 0; i3 < 32; i3++) {
            jArr[i3] = L[i3] & 255;
        }
        L_LIMBS = jArr;
        Curve25519 curve255192 = INSTANCE;
        byte[] bArr2 = new byte[32];
        while (i < 32) {
            bArr2[i] = i == 0 ? (byte) 88 : (byte) 102;
            i++;
        }
        Point decode = curve255192.decode(bArr2);
        if (decode == null) {
            throw new IllegalStateException("base point".toString());
        }
        BASE = decode;
    }

    public final byte[] getL() {
        return L;
    }

    private final long[] set(long[] r, long[] a) {
        System.arraycopy(a, 0, r, 0, a.length);
        return r;
    }

    private final void carry(long[] o) {
        for (int i = 0; i < 16; i++) {
            long j = o[i] + 65536;
            o[i] = j;
            long j2 = j >> 16;
            if (i < 15) {
                int i2 = i + 1;
                o[i2] = o[i2] + (j2 - 1);
            } else {
                o[0] = o[0] + (38 * (j2 - 1));
            }
            o[i] = o[i] - (j2 << 16);
        }
    }

    private final void select(long[] p, long[] q, long b) {
        long j = ~(b - 1);
        for (int i = 0; i < 16; i++) {
            long j2 = p[i];
            long j3 = (q[i] ^ j2) & j;
            p[i] = j2 ^ j3;
            q[i] = q[i] ^ j3;
        }
    }

    private final void pack25519(byte[] o, long[] n) {
        long[] copyOf = Arrays.copyOf(n, n.length);
        Intrinsics.checkNotNullExpressionValue(copyOf, "copyOf(...)");
        long[] gf = gf();
        carry(copyOf);
        carry(copyOf);
        carry(copyOf);
        int i = 0;
        while (true) {
            if (i >= 2) {
                break;
            }
            gf[0] = copyOf[0] - 65517;
            for (int i2 = 1; i2 < 15; i2++) {
                int i3 = i2 - 1;
                gf[i2] = (copyOf[i2] - 65535) - (1 & (gf[i3] >> 16));
                gf[i3] = 65535 & gf[i3];
            }
            long j = copyOf[15] - 32767;
            long j2 = gf[14];
            long j3 = j - ((j2 >> 16) & 1);
            gf[15] = j3;
            gf[14] = 65535 & j2;
            select(copyOf, gf, 1 - ((j3 >> 16) & 1));
            i++;
        }
        for (int i4 = 0; i4 < 16; i4++) {
            int i5 = i4 * 2;
            long j4 = copyOf[i4];
            o[i5] = (byte) (j4 & 255);
            o[i5 + 1] = (byte) ((j4 >> 8) & 255);
        }
    }

    private final void unpack25519(long[] o, byte[] n) {
        for (int i = 0; i < 16; i++) {
            int i2 = i * 2;
            o[i] = (n[i2] & 255) + ((255 & n[i2 + 1]) << 8);
        }
        o[15] = o[15] & 32767;
    }

    private final int parity(long[] a) {
        byte[] bArr = new byte[32];
        pack25519(bArr, a);
        return bArr[0] & 1;
    }

    private final boolean notEqual(long[] a, long[] b) {
        byte[] bArr = new byte[32];
        byte[] bArr2 = new byte[32];
        pack25519(bArr, a);
        pack25519(bArr2, b);
        int i = 0;
        for (int i2 = 0; i2 < 32; i2++) {
            i |= bArr[i2] ^ bArr2[i2];
        }
        return i != 0;
    }

    private final void add(long[] o, long[] a, long[] b) {
        for (int i = 0; i < 16; i++) {
            o[i] = a[i] + b[i];
        }
    }

    private final void sub(long[] o, long[] a, long[] b) {
        for (int i = 0; i < 16; i++) {
            o[i] = a[i] - b[i];
        }
    }

    private final void mul(long[] o, long[] a, long[] b) {
        long[] jArr = new long[31];
        for (int i = 0; i < 16; i++) {
            for (int i2 = 0; i2 < 16; i2++) {
                int i3 = i + i2;
                jArr[i3] = jArr[i3] + (a[i] * b[i2]);
            }
        }
        for (int i4 = 0; i4 < 15; i4++) {
            jArr[i4] = jArr[i4] + (38 * jArr[i4 + 16]);
        }
        for (int i5 = 0; i5 < 16; i5++) {
            o[i5] = jArr[i5];
        }
        carry(o);
        carry(o);
    }

    private final void square(long[] o, long[] a) {
        mul(o, a, a);
    }

    private final void invert(long[] o, long[] i) {
        long[] copyOf = Arrays.copyOf(i, i.length);
        Intrinsics.checkNotNullExpressionValue(copyOf, "copyOf(...)");
        for (int i2 = 253; -1 < i2; i2--) {
            square(copyOf, copyOf);
            if (i2 != 2 && i2 != 4) {
                mul(copyOf, copyOf, i);
            }
        }
        set(o, copyOf);
    }

    private final void pow2523(long[] o, long[] i) {
        long[] copyOf = Arrays.copyOf(i, i.length);
        Intrinsics.checkNotNullExpressionValue(copyOf, "copyOf(...)");
        for (int i2 = 250; -1 < i2; i2--) {
            square(copyOf, copyOf);
            if (i2 != 1) {
                mul(copyOf, copyOf, i);
            }
        }
        set(o, copyOf);
    }

    /* compiled from: Curve25519.kt */
    @Metadata(d1 = {"\u0000\u0016\n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0000\n\u0002\u0010\u0011\n\u0002\u0010\u0016\n\u0002\b\b\u0018\u00002\u00020\u0001B\u0017\b\u0000\u0012\f\u0010\u0002\u001a\b\u0012\u0004\u0012\u00020\u00040\u0003Вў\u0006\u0004\b\u0005\u0010\u0006J\r\u0010\n\u001a\u00020\u0000H\u0000Вў\u0006\u0002\b\u000bR\u001c\u0010\u0002\u001a\b\u0012\u0004\u0012\u00020\u00040\u0003X\u0080\u0004Вў\u0006\n\n\u0002\u0010\t\u001a\u0004\b\u0007\u0010\bВЁ\u0006\f"}, d2 = {"Lcom/trinadhthatakula/wadb/internal/spake2/Curve25519$Point;", "", "c", "", "", "<init>", "([[J)V", "getC$wadb", "()[[J", "[[J", "copy", "copy$wadb", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
    public static final class Point {
        private final long[][] c;

        public Point(long[][] c) {
            Intrinsics.checkNotNullParameter(c, "c");
            this.c = c;
        }

        /* renamed from: getC$wadb, reason: from getter */
        public final long[][] getC() {
            return this.c;
        }

        public final Point copy$wadb() {
            long[][] jArr = new long[4][];
            for (int i = 0; i < 4; i++) {
                long[] jArr2 = this.c[i];
                long[] copyOf = Arrays.copyOf(jArr2, jArr2.length);
                Intrinsics.checkNotNullExpressionValue(copyOf, "copyOf(...)");
                jArr[i] = copyOf;
            }
            return new Point(jArr);
        }
    }

    private final Point identity() {
        long[] gf = gf();
        long[] jArr = GF1;
        long[] copyOf = Arrays.copyOf(jArr, jArr.length);
        Intrinsics.checkNotNullExpressionValue(copyOf, "copyOf(...)");
        long[] copyOf2 = Arrays.copyOf(jArr, jArr.length);
        Intrinsics.checkNotNullExpressionValue(copyOf2, "copyOf(...)");
        return new Point(new long[][]{gf, copyOf, copyOf2, gf()});
    }

    private final void addInPlace(Point p, Point q) {
        long[] gf = gf();
        long[] gf2 = gf();
        long[] gf3 = gf();
        long[] gf4 = gf();
        long[] gf5 = gf();
        long[] gf6 = gf();
        long[] gf7 = gf();
        long[] gf8 = gf();
        long[] gf9 = gf();
        long[][] c = p.getC();
        long[] jArr = c[0];
        long[] jArr2 = c[1];
        long[] jArr3 = c[2];
        long[] jArr4 = c[3];
        long[][] c2 = q.getC();
        long[] jArr5 = c2[0];
        long[] jArr6 = c2[1];
        long[] jArr7 = c2[2];
        long[] jArr8 = c2[3];
        sub(gf, jArr2, jArr);
        sub(gf5, jArr6, jArr5);
        mul(gf, gf, gf5);
        add(gf2, jArr, jArr2);
        add(gf5, jArr5, jArr6);
        mul(gf2, gf2, gf5);
        mul(gf3, jArr4, jArr8);
        mul(gf3, gf3, D2);
        mul(gf4, jArr3, jArr7);
        add(gf4, gf4, gf4);
        sub(gf6, gf2, gf);
        sub(gf7, gf4, gf3);
        add(gf8, gf4, gf3);
        add(gf9, gf2, gf);
        mul(jArr, gf6, gf7);
        mul(jArr2, gf9, gf8);
        mul(jArr3, gf8, gf7);
        mul(jArr4, gf6, gf9);
    }

    private final void conditionalSwap(Point p, Point q, long b) {
        for (int i = 0; i < 4; i++) {
            select(p.getC()[i], q.getC()[i], b);
        }
    }

    public final Point add(Point p, Point q) {
        Intrinsics.checkNotNullParameter(p, "p");
        Intrinsics.checkNotNullParameter(q, "q");
        Point copy$wadb = p.copy$wadb();
        INSTANCE.addInPlace(copy$wadb, q);
        return copy$wadb;
    }

    public final Point negate(Point p) {
        Intrinsics.checkNotNullParameter(p, "p");
        Point copy$wadb = p.copy$wadb();
        long[] jArr = copy$wadb.getC()[0];
        long[] jArr2 = GF0;
        sub(jArr, jArr2, copy$wadb.getC()[0]);
        sub(copy$wadb.getC()[3], jArr2, copy$wadb.getC()[3]);
        return copy$wadb;
    }

    public final Point multiply(Point q, byte[] s) {
        Intrinsics.checkNotNullParameter(q, "q");
        Intrinsics.checkNotNullParameter(s, "s");
        if (s.length != 32) {
            throw new IllegalArgumentException("Failed requirement.".toString());
        }
        Point identity = identity();
        Point copy$wadb = q.copy$wadb();
        for (int i = KotlinVersion.MAX_COMPONENT_VALUE; -1 < i; i--) {
            long j = (s[i >>> 3] >>> (i & 7)) & 1;
            conditionalSwap(identity, copy$wadb, j);
            addInPlace(copy$wadb, identity);
            addInPlace(identity, identity);
            conditionalSwap(identity, copy$wadb, j);
        }
        return identity;
    }

    public final byte[] encode(Point p) {
        Intrinsics.checkNotNullParameter(p, "p");
        long[] gf = gf();
        long[] gf2 = gf();
        long[] gf3 = gf();
        invert(gf, p.getC()[2]);
        mul(gf2, p.getC()[0], gf);
        mul(gf3, p.getC()[1], gf);
        byte[] bArr = new byte[32];
        pack25519(bArr, gf3);
        bArr[31] = (byte) ((parity(gf2) << 7) ^ bArr[31]);
        return bArr;
    }

    public final Point decode(byte[] bytes) {
        Intrinsics.checkNotNullParameter(bytes, "bytes");
        if (bytes.length != 32) {
            throw new IllegalArgumentException("Failed requirement.".toString());
        }
        long[] gf = gf();
        long[] gf2 = gf();
        long[] jArr = GF1;
        long[] copyOf = Arrays.copyOf(jArr, jArr.length);
        Intrinsics.checkNotNullExpressionValue(copyOf, "copyOf(...)");
        long[] gf3 = gf();
        long[] gf4 = gf();
        long[] gf5 = gf();
        long[] gf6 = gf();
        long[] gf7 = gf();
        long[] gf8 = gf();
        long[] gf9 = gf();
        long[] gf10 = gf();
        unpack25519(gf2, bytes);
        square(gf4, gf2);
        mul(gf5, gf4, D);
        sub(gf4, gf4, copyOf);
        add(gf5, copyOf, gf5);
        square(gf6, gf5);
        square(gf7, gf6);
        mul(gf8, gf7, gf6);
        mul(gf10, gf8, gf4);
        mul(gf10, gf10, gf5);
        pow2523(gf10, gf10);
        mul(gf10, gf10, gf4);
        mul(gf10, gf10, gf5);
        mul(gf10, gf10, gf5);
        mul(gf, gf10, gf5);
        square(gf9, gf);
        mul(gf9, gf9, gf5);
        if (notEqual(gf9, gf4)) {
            mul(gf, gf, SQRT_M1);
        }
        square(gf9, gf);
        mul(gf9, gf9, gf5);
        if (notEqual(gf9, gf4)) {
            return null;
        }
        if (parity(gf) != ((bytes[31] >>> 7) & 1)) {
            sub(gf, GF0, gf);
        }
        mul(gf3, gf, gf2);
        return new Point(new long[][]{gf, gf2, copyOf, gf3});
    }

    public final Point getBASE() {
        return BASE;
    }

    public final byte[] reduce(byte[] bytes64) {
        long j;
        Intrinsics.checkNotNullParameter(bytes64, "bytes64");
        if (bytes64.length != 64) {
            throw new IllegalArgumentException("Failed requirement.".toString());
        }
        long[] jArr = new long[64];
        int i = 0;
        for (int i2 = 0; i2 < 64; i2++) {
            jArr[i2] = 255 & bytes64[i2];
        }
        int i3 = 63;
        while (true) {
            j = 0;
            if (31 >= i3) {
                break;
            }
            int i4 = i3 - 32;
            int i5 = i4;
            long j2 = 0;
            while (i5 < i3 - 12) {
                long j3 = jArr[i5] + (j2 - ((16 * jArr[i3]) * L_LIMBS[i5 - i4]));
                jArr[i5] = j3;
                j2 = (Uuid.SIZE_BITS + j3) >> 8;
                jArr[i5] = j3 - (j2 << 8);
                i5++;
            }
            jArr[i5] = jArr[i5] + j2;
            jArr[i3] = 0;
            i3--;
        }
        for (int i6 = 0; i6 < 32; i6++) {
            long j4 = jArr[i6] + (j - ((jArr[31] >> 4) * L_LIMBS[i6]));
            jArr[i6] = j4;
            j = j4 >> 8;
            jArr[i6] = j4 & 255;
        }
        for (int i7 = 0; i7 < 32; i7++) {
            jArr[i7] = jArr[i7] - (L_LIMBS[i7] * j);
        }
        byte[] bArr = new byte[32];
        while (i < 32) {
            int i8 = i + 1;
            jArr[i8] = jArr[i8] + (jArr[i] >> 8);
            bArr[i] = (byte) (jArr[i] & 255);
            i = i8;
        }
        return bArr;
    }

    public final byte[] timesEight(byte[] n) {
        Intrinsics.checkNotNullParameter(n, "n");
        byte[] bArr = new byte[32];
        int i = 0;
        for (int i2 = 0; i2 < 32; i2++) {
            int i3 = n[i2] & 0xFF;
            bArr[i2] = (byte) (i | (i3 << 3));
            i = i3 >>> 5;
        }
        return bArr;
    }

    public final void addIf(byte[] dest, byte[] src, int mask) {
        Intrinsics.checkNotNullParameter(dest, "dest");
        Intrinsics.checkNotNullParameter(src, "src");
        int i = 0;
        for (int i2 = 0; i2 < 32; i2++) {
            int i3 = (dest[i2] & KotlinVersion.MAX_COMPONENT_VALUE) + (src[i2] & KotlinVersion.MAX_COMPONENT_VALUE & mask) + i;
            dest[i2] = (byte) i3;
            i = i3 >>> 8;
        }
    }
}
