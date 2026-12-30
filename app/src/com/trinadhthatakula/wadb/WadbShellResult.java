package com.trinadhthatakula.wadb;

import kotlin.Metadata;
import kotlin.jvm.internal.Intrinsics;

/* compiled from: ShellOutput.kt */
@Metadata(d1 = {"\u0000 \n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0000\n\u0002\u0010\u000e\n\u0002\b\u0002\n\u0002\u0010\b\n\u0000\n\u0002\u0010\u000b\n\u0002\b\u0013\b\u0086\b\u0018\u00002\u00020\u0001B'\u0012\u0006\u0010\u0002\u001a\u00020\u0003\u0012\u0006\u0010\u0004\u001a\u00020\u0003\u0012\u0006\u0010\u0005\u001a\u00020\u0006\u0012\u0006\u0010\u0007\u001a\u00020\b¢\u0006\u0004\b\t\u0010\nJ\t\u0010\u0012\u001a\u00020\u0003HÆ\u0003J\t\u0010\u0013\u001a\u00020\u0003HÆ\u0003J\t\u0010\u0014\u001a\u00020\u0006HÆ\u0003J\t\u0010\u0015\u001a\u00020\bHÆ\u0003J1\u0010\u0016\u001a\u00020\u00002\b\b\u0002\u0010\u0002\u001a\u00020\u00032\b\b\u0002\u0010\u0004\u001a\u00020\u00032\b\b\u0002\u0010\u0005\u001a\u00020\u00062\b\b\u0002\u0010\u0007\u001a\u00020\bHÆ\u0001J\u0014\u0010\u0017\u001a\u00020\b2\b\u0010\u0018\u001a\u0004\u0018\u00010\u0001HÖ\u0083\u0004J\n\u0010\u0019\u001a\u00020\u0006HÖ\u0081\u0004J\n\u0010\u001a\u001a\u00020\u0003HÖ\u0081\u0004R\u0011\u0010\u0002\u001a\u00020\u0003¢\u0006\b\n\u0000\u001a\u0004\b\u000b\u0010\fR\u0011\u0010\u0004\u001a\u00020\u0003¢\u0006\b\n\u0000\u001a\u0004\b\r\u0010\fR\u0011\u0010\u0005\u001a\u00020\u0006¢\u0006\b\n\u0000\u001a\u0004\b\u000e\u0010\u000fR\u0011\u0010\u0007\u001a\u00020\b¢\u0006\b\n\u0000\u001a\u0004\b\u0010\u0010\u0011¨\u0006\u001b"}, d2 = {"Lcom/trinadhthatakula/wadb/WadbShellResult;", "", "stdout", "", "stderr", "exitCode", "", "truncated", "", "<init>", "(Ljava/lang/String;Ljava/lang/String;IZ)V", "getStdout", "()Ljava/lang/String;", "getStderr", "getExitCode", "()I", "getTruncated", "()Z", "component1", "component2", "component3", "component4", "copy", "equals", "other", "hashCode", "toString", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
/* loaded from: classes.dex */
public final /* data */ class WadbShellResult {
    private final int exitCode;
    private final String stderr;
    private final String stdout;
    private final boolean truncated;

    public static /* synthetic */ WadbShellResult copy$default(WadbShellResult wadbShellResult, String str, String str2, int i, boolean z, int i2, Object obj) {
        if ((i2 & 1) != 0) {
            str = wadbShellResult.stdout;
        }
        if ((i2 & 2) != 0) {
            str2 = wadbShellResult.stderr;
        }
        if ((i2 & 4) != 0) {
            i = wadbShellResult.exitCode;
        }
        if ((i2 & 8) != 0) {
            z = wadbShellResult.truncated;
        }
        return wadbShellResult.copy(str, str2, i, z);
    }

    public final WadbShellResult copy(String stdout, String stderr, int exitCode, boolean truncated) {
        Intrinsics.checkNotNullParameter(stdout, "stdout");
        Intrinsics.checkNotNullParameter(stderr, "stderr");
        return new WadbShellResult(stdout, stderr, exitCode, truncated);
    }

    public boolean equals(Object other) {
        if (this == other) {
            return true;
        }
        if (!(other instanceof WadbShellResult)) {
            return false;
        }
        WadbShellResult wadbShellResult = (WadbShellResult) other;
        return Intrinsics.areEqual(this.stdout, wadbShellResult.stdout) && Intrinsics.areEqual(this.stderr, wadbShellResult.stderr) && this.exitCode == wadbShellResult.exitCode && this.truncated == wadbShellResult.truncated;
    }

    public int hashCode() {
        return (((((this.stdout.hashCode() * 31) + this.stderr.hashCode()) * 31) + Integer.hashCode(this.exitCode)) * 31) + Boolean.hashCode(this.truncated);
    }

    public String toString() {
        return "WadbShellResult(stdout=" + this.stdout + ", stderr=" + this.stderr + ", exitCode=" + this.exitCode + ", truncated=" + this.truncated + ")";
    }

    public WadbShellResult(String stdout, String stderr, int i, boolean z) {
        Intrinsics.checkNotNullParameter(stdout, "stdout");
        Intrinsics.checkNotNullParameter(stderr, "stderr");
        this.stdout = stdout;
        this.stderr = stderr;
        this.exitCode = i;
        this.truncated = z;
    }

    public final int getExitCode() {
        return this.exitCode;
    }

    public final String getStderr() {
        return this.stderr;
    }

    public final String getStdout() {
        return this.stdout;
    }

    public final boolean getTruncated() {
        return this.truncated;
    }
}
