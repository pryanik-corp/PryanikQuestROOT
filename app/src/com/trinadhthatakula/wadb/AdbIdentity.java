package com.trinadhthatakula.wadb;

import android.security.keystore.KeyGenParameterSpec;
import java.io.IOException;
import java.net.Socket;
import java.security.GeneralSecurityException;
import java.security.KeyPairGenerator;
import java.security.KeyStore;
import java.security.Principal;
import java.security.PrivateKey;
import java.security.cert.Certificate;
import java.security.cert.X509Certificate;
import java.util.ArrayList;
import javax.net.ssl.SSLContext;
import javax.net.ssl.X509KeyManager;
import javax.net.ssl.X509TrustManager;
import kotlin.Metadata;
import kotlin.Unit;
import kotlin.collections.ArraysKt;
import kotlin.jvm.internal.DefaultConstructorMarker;
import kotlin.jvm.internal.Intrinsics;
import kotlin.text.Regex;

/* compiled from: AdbIdentity.kt */
@Metadata(d1 = {"\u0000&\n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0000\n\u0002\u0010\u000e\n\u0000\n\u0002\u0018\u0002\n\u0002\b\u0005\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0002\b\u0003\b\u0000\u0018\u0000 \u000f2\u00020\u0001:\u0002\u000e\u000fB\u0017\u0012\u0006\u0010\u0002\u001a\u00020\u0003\u0012\u0006\u0010\u0004\u001a\u00020\u0005¢\u0006\u0004\b\u0006\u0010\u0007J\u000e\u0010\n\u001a\u00020\u000b2\u0006\u0010\f\u001a\u00020\rR\u000e\u0010\u0002\u001a\u00020\u0003X\u0082\u0004¢\u0006\u0002\n\u0000R\u0011\u0010\u0004\u001a\u00020\u0005¢\u0006\b\n\u0000\u001a\u0004\b\b\u0010\t¨\u0006\u0010"}, d2 = {"Lcom/trinadhthatakula/wadb/AdbIdentity;", "", "alias", "", "entry", "Ljava/security/KeyStore$PrivateKeyEntry;", "<init>", "(Ljava/lang/String;Ljava/security/KeyStore$PrivateKeyEntry;)V", "getEntry", "()Ljava/security/KeyStore$PrivateKeyEntry;", "tls", "Ljavax/net/ssl/SSLContext;", "trust", "Ljavax/net/ssl/X509TrustManager;", "IdentityKeyManager", "Companion", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
/* loaded from: classes.dex */
public final class AdbIdentity {
    private static final String KEYSTORE = "AndroidKeyStore";
    private final String alias;
    private final KeyStore.PrivateKeyEntry entry;

    /* renamed from: Companion, reason: from kotlin metadata */
    public static final Companion INSTANCE = new Companion(null);
    private static final Regex allowedIdentityName = new Regex("[A-Za-z0-9_.-]{1,64}");

    public AdbIdentity(String alias, KeyStore.PrivateKeyEntry entry) {
        Intrinsics.checkNotNullParameter(alias, "alias");
        Intrinsics.checkNotNullParameter(entry, "entry");
        this.alias = alias;
        this.entry = entry;
    }

    public final KeyStore.PrivateKeyEntry getEntry() {
        return this.entry;
    }

    public final SSLContext tls(X509TrustManager trust) throws GeneralSecurityException {
        Intrinsics.checkNotNullParameter(trust, "trust");
        SSLContext sSLContext = SSLContext.getInstance("TLSv1.3");
        sSLContext.init(new IdentityKeyManager[]{new IdentityKeyManager(this.alias, this.entry)}, new X509TrustManager[]{trust}, null);
        Intrinsics.checkNotNullExpressionValue(sSLContext, "apply(...)");
        return sSLContext;
    }

    /* compiled from: AdbIdentity.kt */
    @Metadata(d1 = {"\u0000>\n\u0002\u0018\u0002\n\u0002\u0018\u0002\n\u0000\n\u0002\u0010\u000e\n\u0000\n\u0002\u0018\u0002\n\u0002\b\u0003\n\u0002\u0010\u0011\n\u0002\b\u0002\n\u0002\u0018\u0002\n\u0002\b\u0004\n\u0002\u0018\u0002\n\u0002\b\u0005\n\u0002\u0018\u0002\n\u0002\b\u0003\n\u0002\u0018\u0002\n\u0000\b\u0002\u0018\u00002\u00020\u0001B\u0017\u0012\u0006\u0010\u0002\u001a\u00020\u0003\u0012\u0006\u0010\u0004\u001a\u00020\u0005¢\u0006\u0004\b\u0006\u0010\u0007J1\u0010\b\u001a\n\u0012\u0004\u0012\u00020\u0003\u0018\u00010\t2\b\u0010\n\u001a\u0004\u0018\u00010\u00032\u0010\u0010\u000b\u001a\f\u0012\u0006\b\u0001\u0012\u00020\f\u0018\u00010\tH\u0016¢\u0006\u0002\u0010\rJ=\u0010\u000e\u001a\u0004\u0018\u00010\u00032\u0010\u0010\u000f\u001a\f\u0012\u0006\b\u0001\u0012\u00020\u0003\u0018\u00010\t2\u0010\u0010\u000b\u001a\f\u0012\u0006\b\u0001\u0012\u00020\f\u0018\u00010\t2\b\u0010\u0010\u001a\u0004\u0018\u00010\u0011H\u0016¢\u0006\u0002\u0010\u0012J1\u0010\u0013\u001a\n\u0012\u0004\u0012\u00020\u0003\u0018\u00010\t2\b\u0010\n\u001a\u0004\u0018\u00010\u00032\u0010\u0010\u000b\u001a\f\u0012\u0006\b\u0001\u0012\u00020\f\u0018\u00010\tH\u0016¢\u0006\u0002\u0010\rJ5\u0010\u0014\u001a\u0004\u0018\u00010\u00032\b\u0010\n\u001a\u0004\u0018\u00010\u00032\u0010\u0010\u000b\u001a\f\u0012\u0006\b\u0001\u0012\u00020\f\u0018\u00010\t2\b\u0010\u0010\u001a\u0004\u0018\u00010\u0011H\u0016¢\u0006\u0002\u0010\u0015J\u001f\u0010\u0016\u001a\n\u0012\u0004\u0012\u00020\u0017\u0018\u00010\t2\b\u0010\u0018\u001a\u0004\u0018\u00010\u0003H\u0016¢\u0006\u0002\u0010\u0019J\u0014\u0010\u001a\u001a\u0004\u0018\u00010\u001b2\b\u0010\u0018\u001a\u0004\u0018\u00010\u0003H\u0016R\u000e\u0010\u0002\u001a\u00020\u0003X\u0082\u0004¢\u0006\u0002\n\u0000R\u000e\u0010\u0004\u001a\u00020\u0005X\u0082\u0004¢\u0006\u0002\n\u0000¨\u0006\u001c"}, d2 = {"Lcom/trinadhthatakula/wadb/AdbIdentity$IdentityKeyManager;", "Ljavax/net/ssl/X509KeyManager;", "identityAlias", "", "entry", "Ljava/security/KeyStore$PrivateKeyEntry;", "<init>", "(Ljava/lang/String;Ljava/security/KeyStore$PrivateKeyEntry;)V", "getClientAliases", "", "keyType", "issuers", "Ljava/security/Principal;", "(Ljava/lang/String;[Ljava/security/Principal;)[Ljava/lang/String;", "chooseClientAlias", "keyTypes", "socket", "Ljava/net/Socket;", "([Ljava/lang/String;[Ljava/security/Principal;Ljava/net/Socket;)Ljava/lang/String;", "getServerAliases", "chooseServerAlias", "(Ljava/lang/String;[Ljava/security/Principal;Ljava/net/Socket;)Ljava/lang/String;", "getCertificateChain", "Ljava/security/cert/X509Certificate;", "alias", "(Ljava/lang/String;)[Ljava/security/cert/X509Certificate;", "getPrivateKey", "Ljava/security/PrivateKey;", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
    private static final class IdentityKeyManager implements X509KeyManager {
        private final KeyStore.PrivateKeyEntry entry;
        private final String identityAlias;

        @Override // javax.net.ssl.X509KeyManager
        public String chooseServerAlias(String keyType, Principal[] issuers, Socket socket) {
            return null;
        }

        @Override // javax.net.ssl.X509KeyManager
        public String[] getServerAliases(String keyType, Principal[] issuers) {
            return null;
        }

        public IdentityKeyManager(String identityAlias, KeyStore.PrivateKeyEntry entry) {
            Intrinsics.checkNotNullParameter(identityAlias, "identityAlias");
            Intrinsics.checkNotNullParameter(entry, "entry");
            this.identityAlias = identityAlias;
            this.entry = entry;
        }

        @Override // javax.net.ssl.X509KeyManager
        public String[] getClientAliases(String keyType, Principal[] issuers) {
            if (Intrinsics.areEqual(keyType, "RSA")) {
                return new String[]{this.identityAlias};
            }
            return null;
        }

        @Override // javax.net.ssl.X509KeyManager
        public String chooseClientAlias(String[] keyTypes, Principal[] issuers, Socket socket) {
            if (keyTypes == null || !ArraysKt.contains(keyTypes, "RSA")) {
                return null;
            }
            return this.identityAlias;
        }

        @Override // javax.net.ssl.X509KeyManager
        public X509Certificate[] getCertificateChain(String alias) {
            if (!Intrinsics.areEqual(alias, this.identityAlias)) {
                return null;
            }
            Certificate[] certificateChain = this.entry.getCertificateChain();
            Intrinsics.checkNotNullExpressionValue(certificateChain, "getCertificateChain(...)");
            Certificate[] certificateArr = certificateChain;
            ArrayList arrayList = new ArrayList(certificateArr.length);
            for (Certificate certificate : certificateArr) {
                Intrinsics.checkNotNull(certificate, "null cannot be cast to non-null type java.security.cert.X509Certificate");
                arrayList.add((X509Certificate) certificate);
            }
            return (X509Certificate[]) arrayList.toArray(new X509Certificate[0]);
        }

        @Override // javax.net.ssl.X509KeyManager
        public PrivateKey getPrivateKey(String alias) {
            if (Intrinsics.areEqual(alias, this.identityAlias)) {
                return this.entry.getPrivateKey();
            }
            return null;
        }
    }

    /* compiled from: AdbIdentity.kt */
    @Metadata(d1 = {"\u0000.\n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0002\b\u0003\n\u0002\u0010\u000e\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0002\b\u0002\n\u0002\u0010\u000b\n\u0002\b\u0003\n\u0002\u0010\u0002\n\u0000\b\u0086\u0003\u0018\u00002\u00020\u0001B\t\b\u0002¢\u0006\u0004\b\u0002\u0010\u0003J\u0016\u0010\b\u001a\u00020\t2\u0006\u0010\n\u001a\u00020\u00052\u0006\u0010\u000b\u001a\u00020\fJ\u0010\u0010\r\u001a\u00020\u00052\u0006\u0010\n\u001a\u00020\u0005H\u0002J\u000e\u0010\u000e\u001a\u00020\f2\u0006\u0010\n\u001a\u00020\u0005J\u000e\u0010\u000f\u001a\u00020\u00102\u0006\u0010\n\u001a\u00020\u0005R\u000e\u0010\u0004\u001a\u00020\u0005X\u0082T¢\u0006\u0002\n\u0000R\u000e\u0010\u0006\u001a\u00020\u0007X\u0082\u0004¢\u0006\u0002\n\u0000¨\u0006\u0011"}, d2 = {"Lcom/trinadhthatakula/wadb/AdbIdentity$Companion;", "", "<init>", "()V", "KEYSTORE", "", "allowedIdentityName", "Lkotlin/text/Regex;", "load", "Lcom/trinadhthatakula/wadb/AdbIdentity;", "identityName", "create", "", "keyAlias", "exists", "forgetIdentity", "", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
    public static final class Companion {
        public /* synthetic */ Companion(DefaultConstructorMarker defaultConstructorMarker) {
            this();
        }

        private Companion() {
        }

        public final synchronized AdbIdentity load(String identityName, boolean create) throws IOException {
            Intrinsics.checkNotNullParameter(identityName, "identityName");
            String keyAlias = keyAlias(identityName);
            try {
                KeyStore keyStore = KeyStore.getInstance(AdbIdentity.KEYSTORE);
                keyStore.load(null);
                if (create && !keyStore.containsAlias(keyAlias)) {
                    KeyGenParameterSpec build = new KeyGenParameterSpec.Builder(keyAlias, 4).setKeySize(2048).setEncryptionPaddings("NoPadding").setDigests("NONE", "SHA-256", "SHA-384", "SHA-512").setSignaturePaddings("PKCS1", "PSS").build();
                    Intrinsics.checkNotNullExpressionValue(build, "build(...)");
                    KeyPairGenerator keyPairGenerator = KeyPairGenerator.getInstance("RSA", AdbIdentity.KEYSTORE);
                    keyPairGenerator.initialize(build);
                    keyPairGenerator.generateKeyPair();
                }
                KeyStore.Entry entry = keyStore.getEntry(keyAlias, null);
                KeyStore.PrivateKeyEntry privateKeyEntry = entry instanceof KeyStore.PrivateKeyEntry ? (KeyStore.PrivateKeyEntry) entry : null;
                if (privateKeyEntry == null) {
                    throw new IOException("Pair this installation in Wireless debugging first.");
                }
                return new AdbIdentity(keyAlias, privateKeyEntry);
            } catch (GeneralSecurityException e) {
                throw new IOException("Could not initialize the WADB identity.", e);
            }
        }

        private final String keyAlias(String identityName) {
            if (!AdbIdentity.allowedIdentityName.matches(identityName)) {
                throw new IllegalArgumentException("Choose a valid WADB identity name.".toString());
            }
            return "wadb." + identityName;
        }

        public final boolean exists(String identityName) throws IOException {
            Intrinsics.checkNotNullParameter(identityName, "identityName");
            try {
                KeyStore keyStore = KeyStore.getInstance(AdbIdentity.KEYSTORE);
                keyStore.load(null);
                return keyStore.containsAlias(keyAlias(identityName));
            } catch (GeneralSecurityException e) {
                throw new IOException("Could not read WADB identities.", e);
            }
        }

        public final void forgetIdentity(String identityName) throws IOException {
            Intrinsics.checkNotNullParameter(identityName, "identityName");
            String keyAlias = keyAlias(identityName);
            try {
                synchronized (this) {
                    KeyStore keyStore = KeyStore.getInstance(AdbIdentity.KEYSTORE);
                    keyStore.load(null);
                    keyStore.deleteEntry(keyAlias);
                    Unit unit = Unit.INSTANCE;
                }
            } catch (GeneralSecurityException e) {
                throw new IOException("Could not remove the WADB identity.", e);
            }
        }
    }
}
