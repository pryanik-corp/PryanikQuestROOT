package com.trinadhthatakula.wadb;

import android.net.ssl.SSLSockets;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.net.SocketTimeoutException;
import java.security.GeneralSecurityException;
import java.security.PublicKey;
import java.security.cert.CertificateException;
import java.security.cert.X509Certificate;
import java.security.interfaces.RSAPublicKey;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.ScheduledFuture;
import java.util.concurrent.ThreadFactory;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import javax.net.ssl.SSLContext;
import javax.net.ssl.SSLException;
import javax.net.ssl.SSLSocket;
import javax.net.ssl.X509TrustManager;
import kotlin.Metadata;
import kotlin.Result;
import kotlin.ResultKt;
import kotlin.Unit;
import kotlin.collections.ArraysKt;
import kotlin.io.CloseableKt;
import kotlin.jvm.internal.ByteCompanionObject;
import kotlin.jvm.internal.Intrinsics;

/* compiled from: AndroidPairing.kt */
@Metadata(d1 = {"\u00000\n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0002\b\u0003\n\u0002\u0010\u000e\n\u0002\b\u0003\n\u0002\u0010\b\n\u0000\n\u0002\u0018\u0002\n\u0002\b\u0007\n\u0002\u0018\u0002\n\u0000\n\u0002\u0010\u0012\n\u0002\b\u0002\bÁ\u0002\u0018\u00002\u00020\u0001:\u0001\u0016B\t\b\u0002¢\u0006\u0004\b\u0002\u0010\u0003J.\u0010\n\u001a\u00020\u000b2\u0006\u0010\f\u001a\u00020\t2\u0006\u0010\r\u001a\u00020\u00052\u0006\u0010\u000e\u001a\u00020\u00052\u0006\u0010\u000f\u001a\u00020\u00052\u0006\u0010\u0010\u001a\u00020\tJ0\u0010\u0011\u001a\u00020\u00052\u0006\u0010\u0012\u001a\u00020\u00132\u0006\u0010\f\u001a\u00020\t2\u0006\u0010\r\u001a\u00020\u00052\u0006\u0010\u0014\u001a\u00020\u00152\u0006\u0010\u0010\u001a\u00020\tH\u0002R\u000e\u0010\u0004\u001a\u00020\u0005X\u0082T¢\u0006\u0002\n\u0000R\u000e\u0010\u0006\u001a\u00020\u0005X\u0082T¢\u0006\u0002\n\u0000R\u000e\u0010\u0007\u001a\u00020\u0005X\u0082T¢\u0006\u0002\n\u0000R\u000e\u0010\b\u001a\u00020\tX\u0082T¢\u0006\u0002\n\u0000¨\u0006\u0017"}, d2 = {"Lcom/trinadhthatakula/wadb/AndroidPairing;", "", "<init>", "()V", "LOOPBACK_ADDRESS", "", "TLS_PROTOCOL", "EXPORT_LABEL", "EXPORT_LENGTH", "", "pair", "Lcom/trinadhthatakula/wadb/WadbPairingResult;", "port", "code", "identityName", "displayName", "timeoutMillis", "exchangeOverLoopback", "tls", "Ljavax/net/ssl/SSLContext;", "clientInfo", "", "PairingPeerTrust", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
/* loaded from: classes.dex */
public final class AndroidPairing {
    private static final String EXPORT_LABEL = "adb-label\u0000";
    private static final int EXPORT_LENGTH = 64;
    public static final AndroidPairing INSTANCE = new AndroidPairing();
    private static final String LOOPBACK_ADDRESS = "127.0.0.1";
    private static final String TLS_PROTOCOL = "TLSv1.3";

    private AndroidPairing() {
    }

    public final WadbPairingResult pair(int port, String code, String identityName, String displayName, int timeoutMillis) throws IOException {
        Intrinsics.checkNotNullParameter(code, "code");
        Intrinsics.checkNotNullParameter(identityName, "identityName");
        Intrinsics.checkNotNullParameter(displayName, "displayName");
        AdbPublicKey.INSTANCE.validateDisplayName(displayName);
        try {
            AdbIdentity load = AdbIdentity.INSTANCE.load(identityName, true);
            PublicKey publicKey = load.getEntry().getCertificate().getPublicKey();
            RSAPublicKey rSAPublicKey = publicKey instanceof RSAPublicKey ? (RSAPublicKey) publicKey : null;
            if (rSAPublicKey == null) {
                throw new IOException("The WADB identity is not an RSA key.");
            }
            return new WadbPairingResult(exchangeOverLoopback(load.tls(PairingPeerTrust.INSTANCE), port, code, PairingProtocol.INSTANCE.clientInfo(AdbPublicKey.INSTANCE.encode(rSAPublicKey, displayName)), timeoutMillis));
        } catch (GeneralSecurityException e) {
            throw new IOException("Could not initialize WADB pairing.", e);
        }
    }

    private final String exchangeOverLoopback(SSLContext tls, int port, String code, byte[] clientInfo, int timeoutMillis) throws IOException {
        final Socket socket = new Socket();
        final AtomicBoolean timedOut = new AtomicBoolean();
        final ScheduledExecutorService scheduler = Executors.newSingleThreadScheduledExecutor(new ThreadFactory() {
            @Override
            public final Thread newThread(Runnable runnable) {
                return AndroidPairing.exchangeOverLoopback$lambda$0$0(runnable);
            }
        });
        ScheduledFuture<?> schedule = scheduler.schedule(new Runnable() {
            @Override
            public final void run() {
                AndroidPairing.exchangeOverLoopback$lambda$0$1(timedOut, socket);
            }
        }, timeoutMillis, TimeUnit.MILLISECONDS);
        try {
            try {
                socket.connect(new InetSocketAddress(InetAddress.getByAddress(new byte[]{ByteCompanionObject.MAX_VALUE, 0, 0, 1}), port), timeoutMillis);
                socket.setSoTimeout(timeoutMillis);
                Socket createSocket = tls.getSocketFactory().createSocket(socket, LOOPBACK_ADDRESS, port, true);
                Intrinsics.checkNotNull(createSocket, "null cannot be cast to non-null type javax.net.ssl.SSLSocket");
                SSLSocket sSLSocket = (SSLSocket) createSocket;
                if (!SSLSockets.isSupportedSocket(sSLSocket)) {
                    throw new IllegalStateException("WADB requires Android's TLS provider.".toString());
                }
                sSLSocket.setEnabledProtocols(new String[]{TLS_PROTOCOL});
                sSLSocket.startHandshake();
                byte[] exportKeyingMaterial = SSLSockets.exportKeyingMaterial(sSLSocket, EXPORT_LABEL, null, 64);
                if (exportKeyingMaterial == null) {
                    throw new SSLException("The pairing TLS exporter is unavailable.");
                }
                byte[] bArr = new byte[code.length() + exportKeyingMaterial.length];
                try {
                    int length = code.length();
                    for (int i = 0; i < length; i++) {
                        bArr[i] = (byte) code.charAt(i);
                    }
                    System.arraycopy(exportKeyingMaterial, 0, bArr, code.length(), exportKeyingMaterial.length);
                    PairingProtocol pairingProtocol = PairingProtocol.INSTANCE;
                    InputStream inputStream = sSLSocket.getInputStream();
                    Intrinsics.checkNotNullExpressionValue(inputStream, "getInputStream(...)");
                    OutputStream outputStream = sSLSocket.getOutputStream();
                    Intrinsics.checkNotNullExpressionValue(outputStream, "getOutputStream(...)");
                    String exchange = pairingProtocol.exchange(inputStream, outputStream, bArr, clientInfo);
                    java.util.Arrays.fill(bArr, (byte) 0);
                    java.util.Arrays.fill(exportKeyingMaterial, (byte) 0);
                    try {
                        sSLSocket.close();
                    } catch (IOException ignored) {
                    }
                    return exchange;
                } catch (Throwable th) {
                    java.util.Arrays.fill(bArr, (byte) 0);
                    java.util.Arrays.fill(exportKeyingMaterial, (byte) 0);
                    throw th;
                }
            } catch (IOException e) {
                if (timedOut.get()) {
                    SocketTimeoutException socketTimeoutException = new SocketTimeoutException("Wireless debugging pairing timed out.");
                    socketTimeoutException.initCause(e);
                    throw socketTimeoutException;
                }
                throw e;
            }
        } finally {
            schedule.cancel(false);
            scheduler.shutdownNow();
            try {
                socket.close();
            } catch (IOException ignored) {
            }
        }
    }

    /* JADX INFO: Access modifiers changed from: private */
    public static final Thread exchangeOverLoopback$lambda$0$0(Runnable runnable) {
        Thread thread = new Thread(runnable, "WADB pairing deadline");
        thread.setDaemon(true);
        return thread;
    }

    /* JADX INFO: Access modifiers changed from: private */
    public static final void exchangeOverLoopback$lambda$0$1(AtomicBoolean atomicBoolean, Socket socket) {
        atomicBoolean.set(true);
        try {
            socket.close();
        } catch (Throwable ignored) {
        }
    }

    /* compiled from: AndroidPairing.kt */
    @Metadata(d1 = {"\u0000(\n\u0002\u0018\u0002\n\u0002\u0018\u0002\n\u0002\b\u0003\n\u0002\u0010\u0011\n\u0002\u0018\u0002\n\u0002\b\u0002\n\u0002\u0010\u0002\n\u0002\b\u0002\n\u0002\u0010\u000e\n\u0002\b\u0003\bÃ\u0002\u0018\u00002\u00020\u0001B\t\b\u0002¢\u0006\u0004\b\u0002\u0010\u0003J\u0013\u0010\u0004\u001a\b\u0012\u0004\u0012\u00020\u00060\u0005H\u0016¢\u0006\u0002\u0010\u0007J)\u0010\b\u001a\u00020\t2\u0010\u0010\n\u001a\f\u0012\u0006\b\u0001\u0012\u00020\u0006\u0018\u00010\u00052\b\u0010\u000b\u001a\u0004\u0018\u00010\fH\u0016¢\u0006\u0002\u0010\rJ)\u0010\u000e\u001a\u00020\t2\u0010\u0010\n\u001a\f\u0012\u0006\b\u0001\u0012\u00020\u0006\u0018\u00010\u00052\b\u0010\u000b\u001a\u0004\u0018\u00010\fH\u0016¢\u0006\u0002\u0010\r¨\u0006\u000f"}, d2 = {"Lcom/trinadhthatakula/wadb/AndroidPairing$PairingPeerTrust;", "Ljavax/net/ssl/X509TrustManager;", "<init>", "()V", "getAcceptedIssuers", "", "Ljava/security/cert/X509Certificate;", "()[Ljava/security/cert/X509Certificate;", "checkClientTrusted", "", "chain", "authType", "", "([Ljava/security/cert/X509Certificate;Ljava/lang/String;)V", "checkServerTrusted", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
    private static final class PairingPeerTrust implements X509TrustManager {
        public static final PairingPeerTrust INSTANCE = new PairingPeerTrust();

        private PairingPeerTrust() {
        }

        @Override // javax.net.ssl.X509TrustManager
        public X509Certificate[] getAcceptedIssuers() {
            return new X509Certificate[0];
        }

        @Override // javax.net.ssl.X509TrustManager
        public void checkClientTrusted(X509Certificate[] chain, String authType) throws CertificateException {
            throw new CertificateException("WADB is a pairing client.");
        }

        @Override // javax.net.ssl.X509TrustManager
        public void checkServerTrusted(X509Certificate[] chain, String authType) throws CertificateException {
            if (chain == null || chain.length == 0) {
                throw new CertificateException("Missing pairing peer certificate.");
            }
        }
    }
}
