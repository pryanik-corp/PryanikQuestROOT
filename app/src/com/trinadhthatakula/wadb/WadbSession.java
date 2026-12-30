package com.trinadhthatakula.wadb;

import android.net.LocalServerSocket;
import android.net.LocalSocket;
import android.system.ErrnoException;
import android.system.Os;
import android.system.OsConstants;
import android.system.StructPollfd;
import com.trinadhthatakula.wadb.AdbWire;
import com.trinadhthatakula.wadb.WadbSession;
import java.io.Closeable;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.net.SocketTimeoutException;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.security.cert.CertificateException;
import java.security.cert.X509Certificate;
import java.util.UUID;
import java.util.concurrent.ScheduledFuture;
import java.util.concurrent.ScheduledThreadPoolExecutor;
import java.util.concurrent.ThreadFactory;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import javax.net.ssl.SSLSocket;
import javax.net.ssl.X509TrustManager;
import kotlin.Metadata;
import kotlin.Result;
import kotlin.ResultKt;
import kotlin.Unit;
import kotlin.collections.ArraysKt;
import kotlin.io.CloseableKt;
import kotlin.jvm.functions.Function0;
import kotlin.jvm.functions.Function1;
import kotlin.jvm.internal.ByteCompanionObject;
import kotlin.jvm.internal.DefaultConstructorMarker;
import kotlin.jvm.internal.Intrinsics;
import kotlin.jvm.internal.Ref;
import kotlin.text.Charsets;
import kotlin.text.StringsKt;

/* compiled from: WadbSession.kt */
@Metadata(d1 = {"\u0000D\n\u0002\u0018\u0002\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0002\b\u0003\n\u0002\u0010\u000b\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0010\b\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0010\u000e\n\u0000\n\u0002\u0010\u0002\n\u0002\b\u0003\b\u0007\u0018\u0000 \u00162\u00020\u0001:\u0002\u0016\u0017B!\b\u0002\u0012\u0006\u0010\u0002\u001a\u00020\u0003\u0012\u0006\u0010\u0004\u001a\u00020\u0005\u0012\u0006\u0010\u0006\u001a\u00020\u0007¢\u0006\u0004\b\b\u0010\tJ\u0012\u0010\f\u001a\u00020\r2\b\b\u0002\u0010\u000e\u001a\u00020\u000fH\u0007J\u001a\u0010\u0010\u001a\u00020\u00112\u0006\u0010\u0012\u001a\u00020\u00132\b\b\u0002\u0010\u000e\u001a\u00020\u000fH\u0007J\b\u0010\u0014\u001a\u00020\u0015H\u0016R\u000e\u0010\u0002\u001a\u00020\u0003X\u0082\u0004¢\u0006\u0002\n\u0000R\u000e\u0010\u0004\u001a\u00020\u0005X\u0082\u0004¢\u0006\u0002\n\u0000R\u000e\u0010\u0006\u001a\u00020\u0007X\u0082\u0004¢\u0006\u0002\n\u0000R\u000e\u0010\n\u001a\u00020\u000bX\u0082\u000e¢\u0006\u0002\n\u0000¨\u0006\u0018"}, d2 = {"Lcom/trinadhthatakula/wadb/WadbSession;", "Ljava/io/Closeable;", "transport", "Ljava/net/Socket;", "tls", "Ljavax/net/ssl/SSLSocket;", "wire", "Lcom/trinadhthatakula/wadb/AdbWire;", "<init>", "(Ljava/net/Socket;Ljavax/net/ssl/SSLSocket;Lcom/trinadhthatakula/wadb/AdbWire;)V", "terminalOpened", "", "openTerminal", "Lcom/trinadhthatakula/wadb/WadbTerminal;", "timeoutMillis", "", "shell", "Lcom/trinadhthatakula/wadb/WadbShellResult;", "command", "", "close", "", "Companion", "LocalAdbCertificate", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
/* loaded from: classes.dex */
public final class WadbSession implements Closeable {

    /* renamed from: Companion, reason: from kotlin metadata */
    public static final Companion INSTANCE = new Companion(null);
    private static final ScheduledThreadPoolExecutor timer;
    private boolean terminalOpened;
    private final SSLSocket tls;
    private final Socket transport;
    private final AdbWire wire;

    public /* synthetic */ WadbSession(Socket socket, SSLSocket sSLSocket, AdbWire adbWire, DefaultConstructorMarker defaultConstructorMarker) {
        this(socket, sSLSocket, adbWire);
    }

    public final WadbTerminal openTerminal() throws IOException {
        return openTerminal$default(this, 0, 1, null);
    }

    public final WadbShellResult shell(String command) throws IOException {
        Intrinsics.checkNotNullParameter(command, "command");
        return shell$default(this, command, 0, 2, null);
    }

    private WadbSession(Socket socket, SSLSocket sSLSocket, AdbWire adbWire) {
        this.transport = socket;
        this.tls = sSLSocket;
        this.wire = adbWire;
    }

    public static /* synthetic */ WadbTerminal openTerminal$default(WadbSession wadbSession, int i, int i2, Object obj) throws IOException {
        if ((i2 & 1) != 0) {
            i = 10000;
        }
        return wadbSession.openTerminal(i);
    }

    public final synchronized WadbTerminal openTerminal(int timeoutMillis) throws IOException {
        if (timeoutMillis <= 0) {
            throw new IllegalArgumentException("Failed requirement.".toString());
        }
        if (this.terminalOpened) {
            throw new IllegalStateException("The session already has an interactive terminal.".toString());
        }
        if (this.transport.isClosed()) {
            throw new IOException("Shell connection is closed.");
        }
        return (WadbTerminal) INSTANCE.withDeadline(this.transport, timeoutMillis, new Function0() {
            @Override
            public final Object invoke() {
                try {
                    return WadbSession.openTerminal$lambda$1(WadbSession.this);
                } catch (IOException e) {
                    throw SneakyThrow.rethrow(e);
                }
            }
        });
    }

    /* JADX INFO: Access modifiers changed from: private */
    public static final WadbTerminal openTerminal$lambda$1(WadbSession wadbSession) throws IOException {
        AdbWire.Stream openStream = wadbSession.wire.openStream("shell,pty,TERM=dumb:");
        wadbSession.terminalOpened = true;
        return new WadbTerminal(wadbSession, wadbSession.wire, openStream);
    }

    public static /* synthetic */ WadbShellResult shell$default(WadbSession wadbSession, String str, int i, int i2, Object obj) throws IOException {
        if ((i2 & 2) != 0) {
            i = 15000;
        }
        return wadbSession.shell(str, i);
    }

    public final synchronized WadbShellResult shell(final String command, int timeoutMillis) throws IOException {
        Intrinsics.checkNotNullParameter(command, "command");
        if (StringsKt.isBlank(command) || command.indexOf('\0') >= 0) {
            throw new IllegalArgumentException("Enter a command of at most 4000 UTF-8 bytes without NUL characters.".toString());
        }
        byte[] bytes = command.getBytes(Charsets.UTF_8);
        Intrinsics.checkNotNullExpressionValue(bytes, "getBytes(...)");
        if (bytes.length > 4000) {
            throw new IllegalArgumentException("Enter a command of at most 4000 UTF-8 bytes without NUL characters.".toString());
        }
        if (timeoutMillis <= 0) {
            throw new IllegalArgumentException("Failed requirement.".toString());
        }
        if (this.terminalOpened) {
            throw new IllegalStateException("Use the open terminal to send commands.".toString());
        }
        if (this.transport.isClosed()) {
            throw new IOException("Shell connection is closed.");
        }
        return (WadbShellResult) INSTANCE.withDeadline(this.transport, timeoutMillis, new Function0() {
            @Override
            public final Object invoke() {
                try {
                    return WadbSession.shell$lambda$2(WadbSession.this, command);
                } catch (IOException e) {
                    throw SneakyThrow.rethrow(e);
                }
            }
        });
    }

    /* JADX INFO: Access modifiers changed from: private */
    public static final WadbShellResult shell$lambda$2(WadbSession wadbSession, String str) throws IOException {
        ShellOutput shellOutput = new ShellOutput(1048576);
        AdbWire.readService$default(wadbSession.wire, "shell,v2,raw:" + str, true, null, new WadbSession$shell$3$1(shellOutput), 4, null);
        return shellOutput.result();
    }

    @Override // java.io.Closeable, java.lang.AutoCloseable
    public void close() {
        try {
            this.transport.close();
        } catch (IOException ignored) {
        } finally {
            try {
                this.tls.close();
            } catch (IOException ignored) {
            }
        }
    }

    /* compiled from: WadbSession.kt */
    @Metadata(d1 = {"\u0000R\n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0002\b\u0003\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0010\b\n\u0000\n\u0002\u0010\u000e\n\u0002\b\u0002\n\u0002\u0010\u0002\n\u0000\n\u0002\u0018\u0002\n\u0002\b\u0002\n\u0002\u0018\u0002\n\u0000\n\u0002\u0010\u0012\n\u0002\b\u0004\n\u0002\u0018\u0002\n\u0002\b\u0002\n\u0002\u0018\u0002\n\u0002\b\u0002\b\u0080\u0003\u0018\u00002\u00020\u0001B\t\b\u0002¢\u0006\u0004\b\u0002\u0010\u0003J\u001e\u0010\u0006\u001a\u00020\u00072\u0006\u0010\b\u001a\u00020\t2\u0006\u0010\n\u001a\u00020\u000b2\u0006\u0010\f\u001a\u00020\tJ\u0018\u0010\r\u001a\u00020\u000e2\u0006\u0010\u000f\u001a\u00020\u00102\u0006\u0010\f\u001a\u00020\tH\u0002J\u001d\u0010\u0011\u001a\u00020\u000e2\u0006\u0010\u0012\u001a\u00020\u00132\u0006\u0010\u0014\u001a\u00020\u0015H\u0000¢\u0006\u0002\b\u0016J1\u0010\u0017\u001a\u0002H\u0018\"\u0004\b\u0000\u0010\u00182\u0006\u0010\u0019\u001a\u00020\u001a2\u0006\u0010\u001b\u001a\u00020\t2\f\u0010\u001c\u001a\b\u0012\u0004\u0012\u0002H\u00180\u001dH\u0002¢\u0006\u0002\u0010\u001eR\u000e\u0010\u0004\u001a\u00020\u0005X\u0082\u0004¢\u0006\u0002\n\u0000¨\u0006\u001f"}, d2 = {"Lcom/trinadhthatakula/wadb/WadbSession$Companion;", "", "<init>", "()V", "timer", "Ljava/util/concurrent/ScheduledThreadPoolExecutor;", "connect", "Lcom/trinadhthatakula/wadb/WadbSession;", "port", "", "identityName", "", "timeoutMillis", "verifyLocalDaemon", "", "wire", "Lcom/trinadhthatakula/wadb/AdbWire;", "writeDaemonChallenge", "peer", "Landroid/net/LocalSocket;", "challenge", "", "writeDaemonChallenge$wadb", "withDeadline", "T", "socket", "Ljava/net/Socket;", "millis", "operation", "Lkotlin/Function0;", "(Ljava/net/Socket;ILkotlin/jvm/functions/Function0;)Ljava/lang/Object;", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
    public static final class Companion {
        public /* synthetic */ Companion(DefaultConstructorMarker defaultConstructorMarker) {
            this();
        }

        private Companion() {
        }

        /* JADX WARN: Multi-variable type inference failed */
        public final WadbSession connect(final int port, String identityName, final int timeoutMillis) throws IOException {
            Intrinsics.checkNotNullParameter(identityName, "identityName");
            final Socket socket = new Socket();
            final Ref.ObjectRef objectRef = new Ref.ObjectRef();
            try {
                final AdbIdentity load = AdbIdentity.INSTANCE.load(identityName, false);
                return (WadbSession) withDeadline(socket, timeoutMillis, new Function0() { // from class: com.trinadhthatakula.wadb.WadbSession$Companion$$ExternalSyntheticLambda3
                    @Override // kotlin.jvm.functions.Function0
                    public final Object invoke() {
                        try {
                            return WadbSession.Companion.connect$lambda$0(socket, port, timeoutMillis, load, objectRef);
                        } catch (IOException e) {
                            throw SneakyThrow.rethrow(e);
                        }
                    }
                });
            } catch (Exception e) {
                socket.close();
                SSLSocket sSLSocket = (SSLSocket) objectRef.element;
                if (sSLSocket != null) {
                    sSLSocket.close();
                }
                if (e instanceof GeneralSecurityException) {
                    throw new IOException("Could not use the paired identity.", e);
                }
                throw e;
            }
        }

        /* JADX INFO: Access modifiers changed from: private */
        /* JADX WARN: Type inference failed for: r8v2, types: [T, javax.net.ssl.SSLSocket] */
        public static final WadbSession connect$lambda$0(Socket socket, int i, int i2, AdbIdentity adbIdentity, Ref.ObjectRef objectRef) throws IOException {
            InetAddress byAddress = InetAddress.getByAddress(new byte[]{ByteCompanionObject.MAX_VALUE, 0, 0, 1});
            socket.connect(new InetSocketAddress(byAddress, i), i2);
            socket.setTcpNoDelay(true);
            InputStream inputStream = socket.getInputStream();
            Intrinsics.checkNotNullExpressionValue(inputStream, "getInputStream(...)");
            OutputStream outputStream = socket.getOutputStream();
            Intrinsics.checkNotNullExpressionValue(outputStream, "getOutputStream(...)");
            new AdbWire(inputStream, outputStream).requestTls();
            javax.net.ssl.SSLContext tlsContext;
            try {
                tlsContext = adbIdentity.tls(LocalAdbCertificate.INSTANCE);
            } catch (GeneralSecurityException e) {
                throw new RuntimeException("Could not use the paired identity.", e);
            }
            Socket createSocket = tlsContext.getSocketFactory().createSocket(socket, byAddress.getHostAddress(), i, true);
            Intrinsics.checkNotNull(createSocket, "null cannot be cast to non-null type javax.net.ssl.SSLSocket");
            SSLSocket sSLSocket = (SSLSocket) createSocket;
            objectRef.element = sSLSocket;
            sSLSocket.setEnabledProtocols(new String[]{"TLSv1.3"});
            sSLSocket.startHandshake();
            InputStream inputStream2 = sSLSocket.getInputStream();
            Intrinsics.checkNotNullExpressionValue(inputStream2, "getInputStream(...)");
            OutputStream outputStream2 = sSLSocket.getOutputStream();
            Intrinsics.checkNotNullExpressionValue(outputStream2, "getOutputStream(...)");
            AdbWire adbWire = new AdbWire(inputStream2, outputStream2);
            adbWire.acceptConnection();
            WadbSession.INSTANCE.verifyLocalDaemon(adbWire, i2);
            return new WadbSession(socket, sSLSocket, adbWire, null);
        }

        private final void verifyLocalDaemon(AdbWire wire, final int timeoutMillis) throws IOException {
            String str = "wadb-" + UUID.randomUUID();
            final byte[] bArr = new byte[32];
            new SecureRandom().nextBytes(bArr);
            final byte[] bArr2 = new byte[32];
            final Ref.IntRef intRef = new Ref.IntRef();
            LocalServerSocket localServerSocket = new LocalServerSocket(str);
            try {
                final LocalServerSocket localServerSocket2 = localServerSocket;
                AdbWire.readService$default(wire, "localabstract:" + str, false, new Function0() { // from class: com.trinadhthatakula.wadb.WadbSession$Companion$$ExternalSyntheticLambda0
                    @Override // kotlin.jvm.functions.Function0
                    public final Object invoke() {
                        try {
                            return WadbSession.Companion.verifyLocalDaemon$lambda$0$0(timeoutMillis, localServerSocket2, bArr);
                        } catch (IOException e) {
                            throw SneakyThrow.rethrow(e);
                        }
                    }
                }, new Function1() { // from class: com.trinadhthatakula.wadb.WadbSession$Companion$$ExternalSyntheticLambda1
                    @Override // kotlin.jvm.functions.Function1
                    public final Object invoke(Object obj) {
                        try {
                            return WadbSession.Companion.verifyLocalDaemon$lambda$0$1(bArr, intRef, bArr2, (byte[]) obj);
                        } catch (IOException e) {
                            throw SneakyThrow.rethrow(e);
                        }
                    }
                }, 2, null);
                Unit unit = Unit.INSTANCE;
                CloseableKt.closeFinally(localServerSocket, null);
                if (intRef.element != 32) {
                    throw new IOException("Incomplete local daemon response.");
                }
                if (!MessageDigest.isEqual(bArr, bArr2)) {
                    throw new IOException("Invalid local daemon response.");
                }
            } finally {
            }
        }

        /* JADX INFO: Access modifiers changed from: private */
        public static final Unit verifyLocalDaemon$lambda$0$0(int i, LocalServerSocket localServerSocket, byte[] bArr) throws IOException {
            StructPollfd structPollfd = new StructPollfd();
            structPollfd.fd = localServerSocket.getFileDescriptor();
            structPollfd.events = (short) OsConstants.POLLIN;
            try {
                if (Os.poll(new StructPollfd[]{structPollfd}, Math.min(2000, i)) <= 0) {
                    throw new IOException("Could not verify the local debugging service.");
                }
                LocalSocket accept = localServerSocket.accept();
                try {
                    LocalSocket localSocket = accept;
                    Companion companion = WadbSession.INSTANCE;
                    Intrinsics.checkNotNull(localSocket);
                    companion.writeDaemonChallenge$wadb(localSocket, bArr);
                    Unit unit = Unit.INSTANCE;
                    CloseableKt.closeFinally(accept, null);
                    return Unit.INSTANCE;
                } finally {
                }
            } catch (ErrnoException e) {
                throw new IOException("Could not verify the local debugging service.", e);
            }
        }

        /* JADX INFO: Access modifiers changed from: private */
        public static final Unit verifyLocalDaemon$lambda$0$1(byte[] bArr, Ref.IntRef intRef, byte[] bArr2, byte[] bytes) throws IOException {
            Intrinsics.checkNotNullParameter(bytes, "bytes");
            if (bytes.length > bArr.length - intRef.element) {
                throw new IOException("Invalid local daemon response.");
            }
            System.arraycopy(bytes, 0, bArr2, intRef.element, bytes.length);
            intRef.element += bytes.length;
            return Unit.INSTANCE;
        }

        public final void writeDaemonChallenge$wadb(LocalSocket peer, byte[] challenge) throws IOException {
            Intrinsics.checkNotNullParameter(peer, "peer");
            Intrinsics.checkNotNullParameter(challenge, "challenge");
            int uid = peer.getPeerCredentials().getUid();
            if (uid != 2000 && uid != 0) {
                throw new IOException("The local endpoint is not the Android debugging daemon.");
            }
            peer.getOutputStream().write(challenge);
        }

        /* JADX INFO: Access modifiers changed from: private */
        public final <T> T withDeadline(final Socket socket, int millis, Function0<? extends T> operation) throws IOException {
            final AtomicBoolean atomicBoolean = new AtomicBoolean();
            ScheduledFuture<?> schedule = WadbSession.timer.schedule(new Runnable() {
                @Override // java.lang.Runnable
                public final void run() {
                    WadbSession.Companion.withDeadline$lambda$0(atomicBoolean, socket);
                }
            }, millis, TimeUnit.MILLISECONDS);
            try {
                try {
                    return operation.invoke();
                } catch (Throwable e) {
                    if (!(e instanceof IOException)) {
                        throw SneakyThrow.rethrow(e);
                    }
                    if (!atomicBoolean.get()) {
                        throw (IOException) e;
                    }
                    SocketTimeoutException socketTimeoutException = new SocketTimeoutException("ADB operation timed out.");
                    socketTimeoutException.initCause(e);
                    throw socketTimeoutException;
                }
            } finally {
                schedule.cancel(false);
            }
        }

        /* JADX INFO: Access modifiers changed from: private */
        public static final void withDeadline$lambda$0(AtomicBoolean atomicBoolean, Socket socket) {
            atomicBoolean.set(true);
            Companion companion = WadbSession.INSTANCE;
            try {
                socket.close();
            } catch (Throwable ignored) {
            }
        }
    }

    static {
        ScheduledThreadPoolExecutor scheduledThreadPoolExecutor = new ScheduledThreadPoolExecutor(1, new ThreadFactory() { // from class: com.trinadhthatakula.wadb.WadbSession$$ExternalSyntheticLambda2
            @Override // java.util.concurrent.ThreadFactory
            public final Thread newThread(Runnable runnable) {
                Thread timer$lambda$0;
                timer$lambda$0 = WadbSession.timer$lambda$0(runnable);
                return timer$lambda$0;
            }
        });
        scheduledThreadPoolExecutor.setRemoveOnCancelPolicy(true);
        timer = scheduledThreadPoolExecutor;
    }

    /* JADX INFO: Access modifiers changed from: private */
    public static final Thread timer$lambda$0(Runnable runnable) {
        Thread thread = new Thread(runnable, "WADB I/O deadline");
        thread.setDaemon(true);
        return thread;
    }

    /* compiled from: WadbSession.kt */
    @Metadata(d1 = {"\u0000(\n\u0002\u0018\u0002\n\u0002\u0018\u0002\n\u0002\b\u0003\n\u0002\u0010\u0011\n\u0002\u0018\u0002\n\u0002\b\u0002\n\u0002\u0010\u0002\n\u0002\b\u0002\n\u0002\u0010\u000e\n\u0002\b\u0003\bÃ\u0002\u0018\u00002\u00020\u0001B\t\b\u0002¢\u0006\u0004\b\u0002\u0010\u0003J\u0013\u0010\u0004\u001a\b\u0012\u0004\u0012\u00020\u00060\u0005H\u0016¢\u0006\u0002\u0010\u0007J)\u0010\b\u001a\u00020\t2\u0010\u0010\n\u001a\f\u0012\u0006\b\u0001\u0012\u00020\u0006\u0018\u00010\u00052\b\u0010\u000b\u001a\u0004\u0018\u00010\fH\u0016¢\u0006\u0002\u0010\rJ)\u0010\u000e\u001a\u00020\t2\u0010\u0010\n\u001a\f\u0012\u0006\b\u0001\u0012\u00020\u0006\u0018\u00010\u00052\b\u0010\u000b\u001a\u0004\u0018\u00010\fH\u0016¢\u0006\u0002\u0010\r¨\u0006\u000f"}, d2 = {"Lcom/trinadhthatakula/wadb/WadbSession$LocalAdbCertificate;", "Ljavax/net/ssl/X509TrustManager;", "<init>", "()V", "getAcceptedIssuers", "", "Ljava/security/cert/X509Certificate;", "()[Ljava/security/cert/X509Certificate;", "checkClientTrusted", "", "chain", "authType", "", "([Ljava/security/cert/X509Certificate;Ljava/lang/String;)V", "checkServerTrusted", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
    private static final class LocalAdbCertificate implements X509TrustManager {
        public static final LocalAdbCertificate INSTANCE = new LocalAdbCertificate();

        private LocalAdbCertificate() {
        }

        @Override // javax.net.ssl.X509TrustManager
        public X509Certificate[] getAcceptedIssuers() {
            return new X509Certificate[0];
        }

        @Override // javax.net.ssl.X509TrustManager
        public void checkClientTrusted(X509Certificate[] chain, String authType) throws CertificateException {
            throw new CertificateException("WADB is a client.");
        }

        @Override // javax.net.ssl.X509TrustManager
        public void checkServerTrusted(X509Certificate[] chain, String authType) throws CertificateException {
            X509Certificate x509Certificate;
            if (chain == null || (x509Certificate = (X509Certificate) ArraysKt.firstOrNull(chain)) == null) {
                throw new CertificateException("No adbd certificate.");
            }
            try {
                x509Certificate.verify(x509Certificate.getPublicKey());
            } catch (GeneralSecurityException e) {
                throw new CertificateException(e);
            }
        }
    }
}
