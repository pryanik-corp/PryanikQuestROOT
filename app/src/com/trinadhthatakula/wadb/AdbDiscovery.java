package com.trinadhthatakula.wadb;

import android.content.Context;
import android.net.nsd.NsdManager;
import android.net.nsd.NsdServiceInfo;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import java.io.Closeable;
import java.io.IOException;
import java.net.InetAddress;
import java.net.NetworkInterface;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import kotlin.Metadata;
import kotlin.Unit;
import kotlin.collections.ArrayDeque;
import kotlin.collections.ArraysKt;
import kotlin.collections.CollectionsKt;
import kotlin.jvm.functions.Function1;
import kotlin.jvm.functions.Function2;
import kotlin.jvm.internal.DefaultConstructorMarker;
import kotlin.jvm.internal.FunctionReferenceImpl;
import kotlin.jvm.internal.Intrinsics;

/* compiled from: AdbDiscovery.kt */
@Metadata(d1 = {"\u0000j\n\u0002\u0018\u0002\n\u0002\u0018\u0002\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0010\u000e\n\u0000\n\u0002\u0018\u0002\n\u0002\u0010\b\n\u0002\u0010\u0002\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0002\u0018\u0002\n\u0002\u0018\u0002\n\u0002\b\u0003\n\u0002\u0018\u0002\n\u0002\b\u0002\n\u0002\u0018\u0002\n\u0000\n\u0002\u0010%\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0010\u000b\n\u0002\b\u0015\b\u0000\u0018\u00002\u00020\u00012\u00020\u0002:\u00014Bq\u0012\u0006\u0010\u0003\u001a\u00020\u0004\u0012\u0006\u0010\u0005\u001a\u00020\u0006\u0012\u0014\u0010\u0007\u001a\u0010\u0012\u0006\u0012\u0004\u0018\u00010\t\u0012\u0004\u0012\u00020\n0\b\u0012\u0012\u0010\u000b\u001a\u000e\u0012\u0004\u0012\u00020\f\u0012\u0004\u0012\u00020\n0\b\u0012\u0012\u0010\r\u001a\u000e\u0012\u0004\u0012\u00020\u000e\u0012\u0004\u0012\u00020\n0\b\u0012\u001a\b\u0002\u0010\u000f\u001a\u0014\u0012\u0004\u0012\u00020\u0011\u0012\u0004\u0012\u00020\u0012\u0012\u0004\u0012\u00020\n0\u0010¢\u0006\u0004\b\u0013\u0010\u0014J\u0006\u0010$\u001a\u00020\nJ\u0010\u0010%\u001a\u00020\n2\u0006\u0010&\u001a\u00020\u0011H\u0016J\u0010\u0010'\u001a\u00020\n2\u0006\u0010&\u001a\u00020\u0011H\u0016J\b\u0010(\u001a\u00020\nH\u0002J\u0018\u0010)\u001a\u00020\n2\u0006\u0010*\u001a\u00020\u001c2\u0006\u0010+\u001a\u00020\tH\u0002J\u0018\u0010,\u001a\u00020\n2\u0006\u0010*\u001a\u00020\u001c2\u0006\u0010&\u001a\u00020\u0011H\u0002J\u0010\u0010-\u001a\u00020\n2\u0006\u0010\u0005\u001a\u00020\u0006H\u0016J\u0010\u0010.\u001a\u00020\n2\u0006\u0010\u0005\u001a\u00020\u0006H\u0016J\u0018\u0010/\u001a\u00020\n2\u0006\u0010\u0005\u001a\u00020\u00062\u0006\u0010+\u001a\u00020\tH\u0016J\u0018\u00100\u001a\u00020\n2\u0006\u0010\u0005\u001a\u00020\u00062\u0006\u0010+\u001a\u00020\tH\u0016J\u0010\u00101\u001a\u00020\n2\u0006\u00102\u001a\u00020\fH\u0002J\b\u00103\u001a\u00020\nH\u0016R\u000e\u0010\u0005\u001a\u00020\u0006X\u0082\u0004¢\u0006\u0002\n\u0000R\u001c\u0010\u0007\u001a\u0010\u0012\u0006\u0012\u0004\u0018\u00010\t\u0012\u0004\u0012\u00020\n0\bX\u0082\u0004¢\u0006\u0002\n\u0000R\u001a\u0010\u000b\u001a\u000e\u0012\u0004\u0012\u00020\f\u0012\u0004\u0012\u00020\n0\bX\u0082\u0004¢\u0006\u0002\n\u0000R\u001a\u0010\r\u001a\u000e\u0012\u0004\u0012\u00020\u000e\u0012\u0004\u0012\u00020\n0\bX\u0082\u0004¢\u0006\u0002\n\u0000R \u0010\u000f\u001a\u0014\u0012\u0004\u0012\u00020\u0011\u0012\u0004\u0012\u00020\u0012\u0012\u0004\u0012\u00020\n0\u0010X\u0082\u0004¢\u0006\u0002\n\u0000R\u0016\u0010\u0015\u001a\n \u0017*\u0004\u0018\u00010\u00160\u0016X\u0082\u0004¢\u0006\u0002\n\u0000R\u000e\u0010\u0018\u001a\u00020\u0019X\u0082\u0004¢\u0006\u0002\n\u0000R\u001a\u0010\u001a\u001a\u000e\u0012\u0004\u0012\u00020\u0006\u0012\u0004\u0012\u00020\u001c0\u001bX\u0082\u0004¢\u0006\u0002\n\u0000R\u0014\u0010\u001d\u001a\b\u0012\u0004\u0012\u00020\u001c0\u001eX\u0082\u0004¢\u0006\u0002\n\u0000R\u000e\u0010\u001f\u001a\u00020 X\u0082\u000e¢\u0006\u0002\n\u0000R\u0010\u0010!\u001a\u0004\u0018\u00010\u001cX\u0082\u000e¢\u0006\u0002\n\u0000R\u000e\u0010\"\u001a\u00020 X\u0082\u000e¢\u0006\u0002\n\u0000R\u000e\u0010#\u001a\u00020 X\u0082\u000e¢\u0006\u0002\n\u0000¨\u00065"}, d2 = {"Lcom/trinadhthatakula/wadb/AdbDiscovery;", "Landroid/net/nsd/NsdManager$DiscoveryListener;", "Ljava/io/Closeable;", "context", "Landroid/content/Context;", "serviceType", "", "onPortChanged", "Lkotlin/Function1;", "", "", "onError", "Ljava/io/IOException;", "onUnresolved", "Lcom/trinadhthatakula/wadb/WadbDiscoveryException;", "resolve", "Lkotlin/Function2;", "Landroid/net/nsd/NsdServiceInfo;", "Landroid/net/nsd/NsdManager$ResolveListener;", "<init>", "(Landroid/content/Context;Ljava/lang/String;Lkotlin/jvm/functions/Function1;Lkotlin/jvm/functions/Function1;Lkotlin/jvm/functions/Function1;Lkotlin/jvm/functions/Function2;)V", "nsd", "Landroid/net/nsd/NsdManager;", "kotlin.jvm.PlatformType", "main", "Landroid/os/Handler;", "found", "", "Lcom/trinadhthatakula/wadb/AdbDiscovery$Candidate;", "pending", "Lkotlin/collections/ArrayDeque;", "resolving", "", "active", "registered", "closed", "start", "onServiceFound", "info", "onServiceLost", "resolveNext", "resolveFailed", "entry", "errorCode", "resolved", "onDiscoveryStarted", "onDiscoveryStopped", "onStopDiscoveryFailed", "onStartDiscoveryFailed", "fail", "error", "close", "Candidate", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
/* loaded from: classes.dex */
public final class AdbDiscovery implements NsdManager.DiscoveryListener, Closeable {
    private Candidate active;
    private boolean closed;
    private final Map<String, Candidate> found;
    final Handler main;
    private final NsdManager nsd;
    private final Function1<? super IOException, Unit> onError;
    private final Function1<? super Integer, Unit> onPortChanged;
    private final Function1<? super WadbDiscoveryException, Unit> onUnresolved;
    private final ArrayDeque<Candidate> pending;
    private boolean registered;
    private final Function2<? super NsdServiceInfo, ? super NsdManager.ResolveListener, Unit> resolve;
    private boolean resolving;
    private final String serviceType;

    @Override // android.net.nsd.NsdManager.DiscoveryListener
    public void onDiscoveryStarted(String serviceType) {
        Intrinsics.checkNotNullParameter(serviceType, "serviceType");
    }

    @Override // android.net.nsd.NsdManager.DiscoveryListener
    public void onDiscoveryStopped(String serviceType) {
        Intrinsics.checkNotNullParameter(serviceType, "serviceType");
    }

    @Override // android.net.nsd.NsdManager.DiscoveryListener
    public void onStopDiscoveryFailed(String serviceType, int errorCode) {
        Intrinsics.checkNotNullParameter(serviceType, "serviceType");
    }

    /* JADX WARN: Multi-variable type inference failed */
    static final class AnonymousClass1 implements Function2<NsdServiceInfo, NsdManager.ResolveListener, Unit> {
        private final NsdManager receiver;

        AnonymousClass1(Object obj) {
            this.receiver = (NsdManager) obj;
        }

        @Override // kotlin.jvm.functions.Function2
        public /* bridge */ Unit invoke(NsdServiceInfo info, NsdManager.ResolveListener listener) {
            invoke2(info, listener);
            return Unit.INSTANCE;
        }

        public final void invoke2(NsdServiceInfo info, NsdManager.ResolveListener listener) {
            this.receiver.resolveService(info, listener);
        }
    }

    public AdbDiscovery(Context context, String serviceType, Function1<? super Integer, Unit> onPortChanged, Function1<? super IOException, Unit> onError, Function1<? super WadbDiscoveryException, Unit> onUnresolved, Function2<? super NsdServiceInfo, ? super NsdManager.ResolveListener, Unit> resolve) {
        Intrinsics.checkNotNullParameter(context, "context");
        Intrinsics.checkNotNullParameter(serviceType, "serviceType");
        Intrinsics.checkNotNullParameter(onPortChanged, "onPortChanged");
        Intrinsics.checkNotNullParameter(onError, "onError");
        Intrinsics.checkNotNullParameter(onUnresolved, "onUnresolved");
        Intrinsics.checkNotNullParameter(resolve, "resolve");
        this.serviceType = serviceType;
        this.onPortChanged = onPortChanged;
        this.onError = onError;
        this.onUnresolved = onUnresolved;
        this.resolve = resolve;
        this.nsd = (NsdManager) context.getSystemService(NsdManager.class);
        this.main = new Handler(Looper.getMainLooper());
        this.found = new LinkedHashMap();
        this.pending = new ArrayDeque<>();
    }


    public /* synthetic */ AdbDiscovery(Context context, String serviceType, Function1 onPortChanged, Function1 onError, Function1 onUnresolved, Function2 resolve, int mask, DefaultConstructorMarker marker) {
        this(context, serviceType, onPortChanged, onError, onUnresolved, ((mask & 32) != 0 || resolve == null) ? (Function2) new AnonymousClass1(context.getSystemService(NsdManager.class)) : resolve);
    }

    /* JADX INFO: Access modifiers changed from: private */
    /* compiled from: AdbDiscovery.kt */
    @Metadata(d1 = {"\u0000\u0018\n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0010\b\n\u0002\b\t\b\u0002\u0018\u00002\u00020\u0001B\u0019\u0012\u0006\u0010\u0002\u001a\u00020\u0003\u0012\b\b\u0002\u0010\u0004\u001a\u00020\u0005¢\u0006\u0004\b\u0006\u0010\u0007R\u0011\u0010\u0002\u001a\u00020\u0003¢\u0006\b\n\u0000\u001a\u0004\b\b\u0010\tR\u001a\u0010\u0004\u001a\u00020\u0005X\u0086\u000e¢\u0006\u000e\n\u0000\u001a\u0004\b\n\u0010\u000b\"\u0004\b\f\u0010\r¨\u0006\u000e"}, d2 = {"Lcom/trinadhthatakula/wadb/AdbDiscovery$Candidate;", "", "info", "Landroid/net/nsd/NsdServiceInfo;", "retries", "", "<init>", "(Landroid/net/nsd/NsdServiceInfo;I)V", "getInfo", "()Landroid/net/nsd/NsdServiceInfo;", "getRetries", "()I", "setRetries", "(I)V", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
    static final class Candidate {
        private final NsdServiceInfo info;
        private int retries;

        public Candidate(NsdServiceInfo info, int i) {
            Intrinsics.checkNotNullParameter(info, "info");
            this.info = info;
            this.retries = i;
        }

        public /* synthetic */ Candidate(NsdServiceInfo nsdServiceInfo, int i, int i2, DefaultConstructorMarker defaultConstructorMarker) {
            this(nsdServiceInfo, (i2 & 2) != 0 ? 0 : i);
        }

        public final NsdServiceInfo getInfo() {
            return this.info;
        }

        public final int getRetries() {
            return this.retries;
        }

        public final void setRetries(int i) {
            this.retries = i;
        }
    }

    public final void start() {
        if (!Intrinsics.areEqual(Looper.myLooper(), Looper.getMainLooper())) {
            throw new IllegalStateException("Check failed.");
        }
        this.nsd.discoverServices(this.serviceType, 1, this);
        this.registered = true;
    }

    @Override // android.net.nsd.NsdManager.DiscoveryListener
    public void onServiceFound(final NsdServiceInfo info) {
        Intrinsics.checkNotNullParameter(info, "info");
        final AdbDiscovery self = this;
        this.main.post(new Runnable() {
            @Override // java.lang.Runnable
            public final void run() {
                AdbDiscovery.onServiceFound$lambda$0(info, self);
            }
        });
    }

    /* JADX INFO: Access modifiers changed from: private */
    public static final void onServiceFound$lambda$0(NsdServiceInfo nsdServiceInfo, AdbDiscovery adbDiscovery) {
        Candidate candidate = new Candidate(nsdServiceInfo, 0, 2, null);
        if (adbDiscovery.closed || adbDiscovery.found.putIfAbsent(nsdServiceInfo.getServiceName(), candidate) != null) {
            return;
        }
        adbDiscovery.pending.addLast(candidate);
        adbDiscovery.resolveNext();
    }

    @Override // android.net.nsd.NsdManager.DiscoveryListener
    public void onServiceLost(final NsdServiceInfo info) {
        Intrinsics.checkNotNullParameter(info, "info");
        this.main.post(new Runnable() { // from class: com.trinadhthatakula.wadb.AdbDiscovery$$ExternalSyntheticLambda0
            @Override // java.lang.Runnable
            public final void run() {
                AdbDiscovery.onServiceLost$lambda$0(AdbDiscovery.this, info);
            }
        });
    }

    /* JADX INFO: Access modifiers changed from: private */
    public static final void onServiceLost$lambda$0(AdbDiscovery adbDiscovery, NsdServiceInfo nsdServiceInfo) {
        Candidate remove;
        if (adbDiscovery.closed || (remove = adbDiscovery.found.remove(nsdServiceInfo.getServiceName())) == null) {
            return;
        }
        adbDiscovery.main.removeCallbacksAndMessages(remove);
        if (adbDiscovery.active == remove) {
            adbDiscovery.active = null;
            adbDiscovery.onPortChanged.invoke(null);
        }
    }

    private final void resolveNext() {
        if (this.resolving || this.closed) {
            return;
        }
        while (!this.pending.isEmpty()) {
            Candidate removeFirst = this.pending.removeFirst();
            if (this.found.get(removeFirst.getInfo().getServiceName()) == removeFirst) {
                this.resolving = true;
                try {
                    this.resolve.invoke(removeFirst.getInfo(), new AdbDiscovery$resolveNext$1(this, removeFirst));
                    return;
                } catch (SecurityException e) {
                    fail(new IOException("Local network discovery permission is required.", e));
                    return;
                }
            }
        }
    }

    /* JADX INFO: Access modifiers changed from: private */
    public final void resolveFailed(final Candidate entry, int errorCode) {
        long[] jArr;
        this.resolving = false;
        if (this.closed) {
            return;
        }
        if (this.found.get(entry.getInfo().getServiceName()) == entry) {
            WadbDiscoveryException wadbDiscoveryException = new WadbDiscoveryException(errorCode);
            if (errorCode != 7) {
                jArr = AdbDiscoveryKt.resolveRetryDelaysMs;
                Long orNull = ArraysKt.getOrNull(jArr, entry.getRetries());
                if (wadbDiscoveryException.isTransient() && orNull != null) {
                    entry.setRetries(entry.getRetries() + 1);
                    this.main.postDelayed(new Runnable() { // from class: com.trinadhthatakula.wadb.AdbDiscovery$$ExternalSyntheticLambda2
                        @Override // java.lang.Runnable
                        public final void run() {
                            AdbDiscovery.resolveFailed$lambda$0(AdbDiscovery.this, entry);
                        }
                    }, entry, orNull.longValue());
                } else {
                    this.onUnresolved.invoke(wadbDiscoveryException);
                }
            } else {
                fail(wadbDiscoveryException);
                return;
            }
        }
        resolveNext();
    }

    /* JADX INFO: Access modifiers changed from: private */
    public static final void resolveFailed$lambda$0(AdbDiscovery adbDiscovery, Candidate candidate) {
        if (adbDiscovery.closed || adbDiscovery.found.get(candidate.getInfo().getServiceName()) != candidate) {
            return;
        }
        adbDiscovery.pending.addLast(candidate);
        adbDiscovery.resolveNext();
    }

    /* JADX INFO: Access modifiers changed from: private */
    public final void resolved(Candidate entry, NsdServiceInfo info) {
        int port;
        List<InetAddress> listOfNotNull;
        this.resolving = false;
        if (this.closed) {
            return;
        }
        if (this.found.get(entry.getInfo().getServiceName()) == entry && 1 <= (port = info.getPort()) && port < 65536) {
            if (Build.VERSION.SDK_INT >= 34) {
                listOfNotNull = info.getHostAddresses();
                Intrinsics.checkNotNullExpressionValue(listOfNotNull, "getHostAddresses(...)");
            } else {
                listOfNotNull = CollectionsKt.listOfNotNull(info.getHost());
            }
            List<InetAddress> list = listOfNotNull;
            if (list != null) {
                for (InetAddress inetAddress : list) {
                    if (!inetAddress.isLoopbackAddress()) {
                        boolean local = false;
                        try {
                            local = NetworkInterface.getByInetAddress(inetAddress) != null;
                        } catch (java.net.SocketException ignored) {
                        }
                        if (local) {
                            this.active = entry;
                            this.onPortChanged.invoke(Integer.valueOf(info.getPort()));
                            break;
                        }
                    }
                }
            }
        }
        resolveNext();
    }

    /* JADX INFO: Access modifiers changed from: private */
    public static final void onStartDiscoveryFailed$lambda$0(AdbDiscovery adbDiscovery, int i) {
        adbDiscovery.fail(new WadbDiscoveryException(i));
    }

    @Override // android.net.nsd.NsdManager.DiscoveryListener
    public void onStartDiscoveryFailed(String serviceType, final int errorCode) {
        Intrinsics.checkNotNullParameter(serviceType, "serviceType");
        this.main.post(new Runnable() { // from class: com.trinadhthatakula.wadb.AdbDiscovery$$ExternalSyntheticLambda3
            @Override // java.lang.Runnable
            public final void run() {
                AdbDiscovery.onStartDiscoveryFailed$lambda$0(AdbDiscovery.this, errorCode);
            }
        });
    }

    private final void fail(IOException error) {
        if (this.closed) {
            return;
        }
        close();
        this.onError.invoke(error);
    }

    @Override // java.io.Closeable, java.lang.AutoCloseable
    public void close() {
        if (!Intrinsics.areEqual(Looper.myLooper(), Looper.getMainLooper())) {
            throw new IllegalStateException("Check failed.");
        }
        if (this.closed) {
            return;
        }
        this.closed = true;
        this.main.removeCallbacksAndMessages(null);
        if (this.registered) {
            try {
                this.nsd.stopServiceDiscovery(this);
            } catch (IllegalArgumentException unused) {
            }
        }
        this.pending.clear();
        this.found.clear();
    }
}
