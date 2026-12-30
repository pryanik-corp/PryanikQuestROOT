package com.trinadhthatakula.wadb;

import android.content.Context;
import java.io.Closeable;
import java.io.IOException;
import kotlin.Metadata;
import kotlin.Unit;
import kotlin.jvm.JvmStatic;
import kotlin.jvm.functions.Function1;
import kotlin.jvm.internal.Intrinsics;

/* compiled from: Wadb.kt */
@Metadata(d1 = {"\u0000R\n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0002\b\u0003\n\u0002\u0010\b\n\u0000\n\u0002\u0010\u000b\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0002\u0010\u0002\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0002\b\u0003\n\u0002\u0010\u000e\n\u0000\n\u0002\u0018\u0002\n\u0002\b\u0003\n\u0002\u0018\u0002\n\u0002\b\u0004\bÆ\u0002\u0018\u00002\u00020\u0001B\t\b\u0002¢\u0006\u0004\b\u0002\u0010\u0003J\b\u0010\u0006\u001a\u00020\u0007H\u0007J:\u0010\b\u001a\u00020\t2\u0006\u0010\n\u001a\u00020\u000b2\u0014\u0010\f\u001a\u0010\u0012\u0006\u0012\u0004\u0018\u00010\u0005\u0012\u0004\u0012\u00020\u000e0\r2\u0012\u0010\u000f\u001a\u000e\u0012\u0004\u0012\u00020\u0010\u0012\u0004\u0012\u00020\u000e0\rH\u0007JN\u0010\b\u001a\u00020\t2\u0006\u0010\n\u001a\u00020\u000b2\u0014\u0010\f\u001a\u0010\u0012\u0006\u0012\u0004\u0018\u00010\u0005\u0012\u0004\u0012\u00020\u000e0\r2\u0012\u0010\u000f\u001a\u000e\u0012\u0004\u0012\u00020\u0010\u0012\u0004\u0012\u00020\u000e0\r2\u0012\u0010\u0011\u001a\u000e\u0012\u0004\u0012\u00020\u0012\u0012\u0004\u0012\u00020\u000e0\rH\u0007J:\u0010\u0013\u001a\u00020\t2\u0006\u0010\n\u001a\u00020\u000b2\u0014\u0010\f\u001a\u0010\u0012\u0006\u0012\u0004\u0018\u00010\u0005\u0012\u0004\u0012\u00020\u000e0\r2\u0012\u0010\u000f\u001a\u000e\u0012\u0004\u0012\u00020\u0010\u0012\u0004\u0012\u00020\u000e0\rH\u0007JN\u0010\u0013\u001a\u00020\t2\u0006\u0010\n\u001a\u00020\u000b2\u0014\u0010\f\u001a\u0010\u0012\u0006\u0012\u0004\u0018\u00010\u0005\u0012\u0004\u0012\u00020\u000e0\r2\u0012\u0010\u000f\u001a\u000e\u0012\u0004\u0012\u00020\u0010\u0012\u0004\u0012\u00020\u000e0\r2\u0012\u0010\u0011\u001a\u000e\u0012\u0004\u0012\u00020\u0012\u0012\u0004\u0012\u00020\u000e0\rH\u0007J\u0010\u0010\u0014\u001a\u00020\u00072\u0006\u0010\u0015\u001a\u00020\u0016H\u0007J\"\u0010\u0017\u001a\u00020\u00182\u0006\u0010\u0019\u001a\u00020\u00052\u0006\u0010\u0015\u001a\u00020\u00162\b\b\u0002\u0010\u001a\u001a\u00020\u0005H\u0007J4\u0010\u001b\u001a\u00020\u001c2\u0006\u0010\u0019\u001a\u00020\u00052\u0006\u0010\u001d\u001a\u00020\u00162\u0006\u0010\u0015\u001a\u00020\u00162\b\b\u0002\u0010\u001e\u001a\u00020\u00162\b\b\u0002\u0010\u001a\u001a\u00020\u0005H\u0007J\u0010\u0010\u001f\u001a\u00020\u000e2\u0006\u0010\u0015\u001a\u00020\u0016H\u0007R\u000e\u0010\u0004\u001a\u00020\u0005X\u0086T¢\u0006\u0002\n\u0000¨\u0006 "}, d2 = {"Lcom/trinadhthatakula/wadb/Wadb;", "", "<init>", "()V", "MIN_WIRELESS_DEBUGGING_SDK", "", "isSupported", "", "discoverPairingPort", "Ljava/io/Closeable;", "context", "Landroid/content/Context;", "onPortChanged", "Lkotlin/Function1;", "", "onError", "Ljava/io/IOException;", "onUnresolved", "Lcom/trinadhthatakula/wadb/WadbDiscoveryException;", "discoverConnectionPort", "hasIdentity", "identityName", "", "connect", "Lcom/trinadhthatakula/wadb/WadbSession;", "port", "timeoutMillis", "pair", "Lcom/trinadhthatakula/wadb/WadbPairingResult;", "pairingCode", "displayName", "forgetIdentity", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
/* loaded from: classes.dex */
public final class Wadb {
    public static final Wadb INSTANCE = new Wadb();
    public static final int MIN_WIRELESS_DEBUGGING_SDK = 31;

    @JvmStatic
    public static final WadbSession connect(int i, String identityName) throws IOException {
        Intrinsics.checkNotNullParameter(identityName, "identityName");
        return connect$default(i, identityName, 0, 4, null);
    }

    @JvmStatic
    public static final boolean isSupported() {
        return true;
    }

    @JvmStatic
    public static final WadbPairingResult pair(int i, String pairingCode, String identityName) throws IOException {
        Intrinsics.checkNotNullParameter(pairingCode, "pairingCode");
        Intrinsics.checkNotNullParameter(identityName, "identityName");
        return pair$default(i, pairingCode, identityName, null, 0, 24, null);
    }

    @JvmStatic
    public static final WadbPairingResult pair(int i, String pairingCode, String identityName, String displayName) throws IOException {
        Intrinsics.checkNotNullParameter(pairingCode, "pairingCode");
        Intrinsics.checkNotNullParameter(identityName, "identityName");
        Intrinsics.checkNotNullParameter(displayName, "displayName");
        return pair$default(i, pairingCode, identityName, displayName, 0, 16, null);
    }

    private Wadb() {
    }

    @JvmStatic
    public static final Closeable discoverPairingPort(Context context, Function1<? super Integer, Unit> onPortChanged, Function1<? super IOException, Unit> onError) {
        Intrinsics.checkNotNullParameter(context, "context");
        Intrinsics.checkNotNullParameter(onPortChanged, "onPortChanged");
        Intrinsics.checkNotNullParameter(onError, "onError");
        return discoverPairingPort(context, onPortChanged, onError, new Function1() { // from class: com.trinadhthatakula.wadb.Wadb$$ExternalSyntheticLambda1
            @Override // kotlin.jvm.functions.Function1
            public final Object invoke(Object obj) {
                Unit discoverPairingPort$lambda$0;
                discoverPairingPort$lambda$0 = Wadb.discoverPairingPort$lambda$0((WadbDiscoveryException) obj);
                return discoverPairingPort$lambda$0;
            }
        });
    }

    /* JADX INFO: Access modifiers changed from: private */
    public static final Unit discoverPairingPort$lambda$0(WadbDiscoveryException it) {
        Intrinsics.checkNotNullParameter(it, "it");
        return Unit.INSTANCE;
    }

    @JvmStatic
    public static final Closeable discoverPairingPort(Context context, Function1<? super Integer, Unit> onPortChanged, Function1<? super IOException, Unit> onError, Function1<? super WadbDiscoveryException, Unit> onUnresolved) {
        Intrinsics.checkNotNullParameter(context, "context");
        Intrinsics.checkNotNullParameter(onPortChanged, "onPortChanged");
        Intrinsics.checkNotNullParameter(onError, "onError");
        Intrinsics.checkNotNullParameter(onUnresolved, "onUnresolved");
        Context applicationContext = context.getApplicationContext();
        Intrinsics.checkNotNullExpressionValue(applicationContext, "getApplicationContext(...)");
        AdbDiscovery adbDiscovery = new AdbDiscovery(applicationContext, "_adb-tls-pairing._tcp", onPortChanged, onError, onUnresolved, null, 32, null);
        adbDiscovery.start();
        return adbDiscovery;
    }

    @JvmStatic
    public static final Closeable discoverConnectionPort(Context context, Function1<? super Integer, Unit> onPortChanged, Function1<? super IOException, Unit> onError) {
        Intrinsics.checkNotNullParameter(context, "context");
        Intrinsics.checkNotNullParameter(onPortChanged, "onPortChanged");
        Intrinsics.checkNotNullParameter(onError, "onError");
        return discoverConnectionPort(context, onPortChanged, onError, new Function1() { // from class: com.trinadhthatakula.wadb.Wadb$$ExternalSyntheticLambda0
            @Override // kotlin.jvm.functions.Function1
            public final Object invoke(Object obj) {
                Unit discoverConnectionPort$lambda$0;
                discoverConnectionPort$lambda$0 = Wadb.discoverConnectionPort$lambda$0((WadbDiscoveryException) obj);
                return discoverConnectionPort$lambda$0;
            }
        });
    }

    /* JADX INFO: Access modifiers changed from: private */
    public static final Unit discoverConnectionPort$lambda$0(WadbDiscoveryException it) {
        Intrinsics.checkNotNullParameter(it, "it");
        return Unit.INSTANCE;
    }

    @JvmStatic
    public static final Closeable discoverConnectionPort(Context context, Function1<? super Integer, Unit> onPortChanged, Function1<? super IOException, Unit> onError, Function1<? super WadbDiscoveryException, Unit> onUnresolved) {
        Intrinsics.checkNotNullParameter(context, "context");
        Intrinsics.checkNotNullParameter(onPortChanged, "onPortChanged");
        Intrinsics.checkNotNullParameter(onError, "onError");
        Intrinsics.checkNotNullParameter(onUnresolved, "onUnresolved");
        Context applicationContext = context.getApplicationContext();
        Intrinsics.checkNotNullExpressionValue(applicationContext, "getApplicationContext(...)");
        AdbDiscovery adbDiscovery = new AdbDiscovery(applicationContext, "_adb-tls-connect._tcp", onPortChanged, onError, onUnresolved, null, 32, null);
        adbDiscovery.start();
        return adbDiscovery;
    }

    @JvmStatic
    public static final boolean hasIdentity(String identityName) throws IOException {
        Intrinsics.checkNotNullParameter(identityName, "identityName");
        return AdbIdentity.INSTANCE.exists(identityName);
    }

    public static /* synthetic */ WadbSession connect$default(int i, String str, int i2, int i3, Object obj) throws IOException {
        if ((i3 & 4) != 0) {
            i2 = 10000;
        }
        return connect(i, str, i2);
    }

    @JvmStatic
    public static final WadbSession connect(int port, String identityName, int timeoutMillis) throws IOException {
        Intrinsics.checkNotNullParameter(identityName, "identityName");
        if (!isSupported()) {
            throw new IllegalStateException("Check failed.");
        }
        if (1 > port || port >= 65536 || timeoutMillis <= 0) {
            throw new IllegalArgumentException("Failed requirement.".toString());
        }
        return WadbSession.INSTANCE.connect(port, identityName, timeoutMillis);
    }

    public static /* synthetic */ WadbPairingResult pair$default(int i, String str, String str2, String str3, int i2, int i3, Object obj) throws IOException {
        if ((i3 & 8) != 0) {
            str3 = "WADB";
        }
        if ((i3 & 16) != 0) {
            i2 = 10000;
        }
        return pair(i, str, str2, str3, i2);
    }

    @JvmStatic
    public static final WadbPairingResult pair(int port, String pairingCode, String identityName, String displayName, int timeoutMillis) throws IOException {
        int i;
        Intrinsics.checkNotNullParameter(pairingCode, "pairingCode");
        Intrinsics.checkNotNullParameter(identityName, "identityName");
        Intrinsics.checkNotNullParameter(displayName, "displayName");
        if (!isSupported()) {
            throw new IllegalStateException("WADB wireless debugging requires Android 12 or later.".toString());
        }
        if (1 > port || port >= 65536) {
            throw new IllegalArgumentException("Pairing port must be between 1 and 65535.".toString());
        }
        if (pairingCode.length() == 6) {
            boolean allDigits = true;
            for (int k = 0; k < pairingCode.length(); k++) {
                char charAt = pairingCode.charAt(k);
                if (!('0' <= charAt && charAt < ':')) {
                    allDigits = false;
                    break;
                }
            }
            if (allDigits) {
                if (timeoutMillis <= 0) {
                    throw new IllegalArgumentException("The pairing timeout must be positive.".toString());
                }
                return AndroidPairing.INSTANCE.pair(port, pairingCode, identityName, displayName, timeoutMillis);
            }
        }
        throw new IllegalArgumentException("Enter the six digits from Android's pairing dialog.".toString());
    }

    @JvmStatic
    public static final void forgetIdentity(String identityName) throws IOException {
        Intrinsics.checkNotNullParameter(identityName, "identityName");
        if (!isSupported()) {
            throw new IllegalStateException("WADB wireless debugging requires Android 12 or later.".toString());
        }
        AdbIdentity.INSTANCE.forgetIdentity(identityName);
    }
}
