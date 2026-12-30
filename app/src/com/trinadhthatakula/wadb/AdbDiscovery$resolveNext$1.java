package com.trinadhthatakula.wadb;

import android.net.nsd.NsdManager;
import android.net.nsd.NsdServiceInfo;
import android.os.Handler;
import kotlin.jvm.internal.Intrinsics;

public final class AdbDiscovery$resolveNext$1 implements NsdManager.ResolveListener {
    final AdbDiscovery this$0;
    final AdbDiscovery.Candidate $entry;

    AdbDiscovery$resolveNext$1(AdbDiscovery adbDiscovery, AdbDiscovery.Candidate candidate) {
        this.this$0 = adbDiscovery;
        this.$entry = candidate;
    }

    @Override
    public void onResolveFailed(NsdServiceInfo info, final int errorCode) {
        Intrinsics.checkNotNullParameter(info, "info");
        Handler handler = this.this$0.main;
        final AdbDiscovery adbDiscovery = this.this$0;
        final AdbDiscovery.Candidate candidate = this.$entry;
        handler.post(new Runnable() {
            @Override
            public void run() {
                adbDiscovery.resolveFailed(candidate, errorCode);
            }
        });
    }

    @Override
    public void onServiceResolved(final NsdServiceInfo info) {
        Intrinsics.checkNotNullParameter(info, "info");
        Handler handler = this.this$0.main;
        final AdbDiscovery adbDiscovery = this.this$0;
        final AdbDiscovery.Candidate candidate = this.$entry;
        handler.post(new Runnable() {
            @Override
            public void run() {
                adbDiscovery.resolved(candidate, info);
            }
        });
    }
}
