package com.trinadhthatakula.wadb;

import com.trinadhthatakula.wadb.internal.spake2.Spake2Context;
import com.trinadhthatakula.wadb.internal.spake2.Spake2Role;
import java.io.DataInputStream;
import java.io.DataOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.Arrays;
import java.util.Collection;
import java.util.Iterator;
import javax.crypto.AEADBadTagException;
import javax.crypto.Cipher;
import javax.crypto.Mac;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import kotlin.Metadata;
import kotlin.collections.ArraysKt;
import kotlin.collections.IntIterator;
import kotlin.jvm.internal.Intrinsics;
import kotlin.ranges.RangesKt;
import kotlin.text.Charsets;
import kotlin.uuid.Uuid;

/* compiled from: PairingProtocol.kt */
@Metadata(d1 = {"\u0000T\n\u0002\u0018\u0002\n\u0002\u0010\u0000\n\u0002\b\u0003\n\u0002\u0010\b\n\u0002\b\u0006\n\u0002\u0010\u0005\n\u0002\b\u0002\n\u0002\u0010\u0012\n\u0002\b\t\n\u0002\u0010\u000e\n\u0000\n\u0002\u0018\u0002\n\u0000\n\u0002\u0018\u0002\n\u0002\b\u0002\n\u0002\u0010\u0002\n\u0002\u0018\u0002\n\u0002\b\u0003\n\u0002\u0018\u0002\n\u0002\b\t\n\u0002\u0018\u0002\n\u0002\b\u0003\bÀ\u0002\u0018\u00002\u00020\u0001B\t\b\u0002¢\u0006\u0004\b\u0002\u0010\u0003J\u000e\u0010\u0016\u001a\u00020\u000f2\u0006\u0010\u0017\u001a\u00020\u000fJ&\u0010\u0018\u001a\u00020\u00192\u0006\u0010\u001a\u001a\u00020\u001b2\u0006\u0010\u001c\u001a\u00020\u001d2\u0006\u0010\u001e\u001a\u00020\u000f2\u0006\u0010\u0016\u001a\u00020\u000fJ \u0010\u001f\u001a\u00020 2\u0006\u0010\u001c\u001a\u00020!2\u0006\u0010\"\u001a\u00020\u00052\u0006\u0010#\u001a\u00020\u000fH\u0002J \u0010$\u001a\u00020\u000f2\u0006\u0010\u001a\u001a\u00020%2\u0006\u0010\"\u001a\u00020\u00052\u0006\u0010&\u001a\u00020\u0005H\u0002J\u0010\u0010'\u001a\u00020\u00192\u0006\u0010(\u001a\u00020\u000fH\u0002J\u001c\u0010)\u001a\u00020\u0005*\u00020\u000f2\u0006\u0010*\u001a\u00020\f2\u0006\u0010+\u001a\u00020\u0005H\u0002J\u0010\u0010,\u001a\u00020\u000f2\u0006\u0010-\u001a\u00020\u000fH\u0002J\u0018\u0010.\u001a\u00020/2\u0006\u00100\u001a\u00020\u00052\u0006\u00101\u001a\u00020\u000fH\u0002R\u000e\u0010\u0004\u001a\u00020\u0005X\u0082T¢\u0006\u0002\n\u0000R\u000e\u0010\u0006\u001a\u00020\u0005X\u0082T¢\u0006\u0002\n\u0000R\u000e\u0010\u0007\u001a\u00020\u0005X\u0082T¢\u0006\u0002\n\u0000R\u000e\u0010\b\u001a\u00020\u0005X\u0082T¢\u0006\u0002\n\u0000R\u000e\u0010\t\u001a\u00020\u0005X\u0082T¢\u0006\u0002\n\u0000R\u000e\u0010\n\u001a\u00020\u0005X\u0082T¢\u0006\u0002\n\u0000R\u000e\u0010\u000b\u001a\u00020\fX\u0082T¢\u0006\u0002\n\u0000R\u000e\u0010\r\u001a\u00020\fX\u0082T¢\u0006\u0002\n\u0000R\u0014\u0010\u000e\u001a\u00020\u000f8BX\u0082\u0004¢\u0006\u0006\u001a\u0004\b\u0010\u0010\u0011R\u0014\u0010\u0012\u001a\u00020\u000f8BX\u0082\u0004¢\u0006\u0006\u001a\u0004\b\u0013\u0010\u0011R\u0014\u0010\u0014\u001a\u00020\u000f8BX\u0082\u0004¢\u0006\u0006\u001a\u0004\b\u0015\u0010\u0011¨\u00062"}, d2 = {"Lcom/trinadhthatakula/wadb/PairingProtocol;", "", "<init>", "()V", "VERSION", "", "SPAKE_MESSAGE", "PEER_INFO_MESSAGE", "SPAKE_MESSAGE_BYTES", "PEER_INFO_BYTES", "GCM_TAG_BYTES", "HOST_KEY_TYPE", "", "DEVICE_GUID_TYPE", "clientName", "", "getClientName", "()[B", "serverName", "getServerName", "keyInfo", "getKeyInfo", "clientInfo", "publicKey", "exchange", "", "input", "Ljava/io/InputStream;", "output", "Ljava/io/OutputStream;", "secret", "writePacket", "", "Ljava/io/DataOutputStream;", "type", "payload", "readPacket", "Ljava/io/DataInputStream;", "size", "readDeviceGuid", "peerInfo", "indexOf", "byte", "startIndex", "deriveKey", "sharedSecret", "peerInfoCipher", "Ljavax/crypto/Cipher;", "mode", "key", "wadb"}, k = 1, mv = {2, 2, 0}, xi = 48)
/* loaded from: classes.dex */
public final class PairingProtocol {
    private static final byte DEVICE_GUID_TYPE = 1;
    private static final int GCM_TAG_BYTES = 16;
    private static final byte HOST_KEY_TYPE = 0;
    public static final PairingProtocol INSTANCE = new PairingProtocol();
    private static final int PEER_INFO_BYTES = 8192;
    private static final int PEER_INFO_MESSAGE = 1;
    private static final int SPAKE_MESSAGE = 0;
    private static final int SPAKE_MESSAGE_BYTES = 32;
    private static final int VERSION = 1;

    private PairingProtocol() {
    }

    private final byte[] getClientName() {
        byte[] bytes = "adb pair client\u0000".getBytes(Charsets.UTF_8);
        Intrinsics.checkNotNullExpressionValue(bytes, "getBytes(...)");
        return bytes;
    }

    private final byte[] getServerName() {
        byte[] bytes = "adb pair server\u0000".getBytes(Charsets.UTF_8);
        Intrinsics.checkNotNullExpressionValue(bytes, "getBytes(...)");
        return bytes;
    }

    private final byte[] getKeyInfo() {
        byte[] bytes = "adb pairing_auth aes-128-gcm key".getBytes(Charsets.UTF_8);
        Intrinsics.checkNotNullExpressionValue(bytes, "getBytes(...)");
        return bytes;
    }

    public final byte[] clientInfo(byte[] publicKey) {
        Intrinsics.checkNotNullParameter(publicKey, "publicKey");
        if (publicKey.length >= 8192) {
            throw new IllegalArgumentException("Failed requirement.".toString());
        }
        byte[] bArr = new byte[8192];
        bArr[0] = 0;
        System.arraycopy(publicKey, 0, bArr, 1, publicKey.length);
        return bArr;
    }

    public final String exchange(InputStream input, OutputStream output, byte[] secret, byte[] clientInfo) throws IOException {
        Intrinsics.checkNotNullParameter(input, "input");
        Intrinsics.checkNotNullParameter(output, "output");
        Intrinsics.checkNotNullParameter(secret, "secret");
        Intrinsics.checkNotNullParameter(clientInfo, "clientInfo");
        if (clientInfo.length != 8192) {
            throw new IllegalArgumentException("Failed requirement.".toString());
        }
        DataInputStream dataInputStream = new DataInputStream(input);
        DataOutputStream dataOutputStream = new DataOutputStream(output);
        Spake2Context spake2Context = new Spake2Context(Spake2Role.ALICE, getClientName(), getServerName(), null, 8, null);
        try {
            writePacket(dataOutputStream, 0, spake2Context.generateMessage(secret));
            try {
                byte[] processMessage = spake2Context.processMessage(readPacket(dataInputStream, 0, 32));
                byte[] deriveKey = deriveKey(processMessage);
                java.util.Arrays.fill(processMessage, (byte) 0);
                try {
                    byte[] doFinal;
                    try {
                        doFinal = peerInfoCipher(1, deriveKey).doFinal(clientInfo);
                    } catch (javax.crypto.BadPaddingException e) {
                        throw new IOException("Wireless debugging pairing failed.", e);
                    } catch (javax.crypto.IllegalBlockSizeException e) {
                        throw new IOException("Wireless debugging pairing failed.", e);
                    }
                    Intrinsics.checkNotNullExpressionValue(doFinal, "doFinal(...)");
                    writePacket(dataOutputStream, 1, doFinal);
                    byte[] doFinal2;
                    try {
                        doFinal2 = peerInfoCipher(2, deriveKey).doFinal(readPacket(dataInputStream, 1, 8208));
                    } catch (AEADBadTagException e) {
                        throw new IOException("Wireless debugging pairing authentication failed.", e);
                    } catch (javax.crypto.BadPaddingException e) {
                        throw new IOException("Wireless debugging pairing failed.", e);
                    } catch (javax.crypto.IllegalBlockSizeException e) {
                        throw new IOException("Wireless debugging pairing failed.", e);
                    }
                    Intrinsics.checkNotNull(doFinal2);
                    String readDeviceGuid = readDeviceGuid(doFinal2);
                    java.util.Arrays.fill(doFinal2, (byte) 0);
                    return readDeviceGuid;
                } finally {
                    java.util.Arrays.fill(deriveKey, (byte) 0);
                }
            } catch (IllegalArgumentException e2) {
                throw new IOException("Invalid wireless debugging pairing message.", e2);
            }
        } finally {
            spake2Context.destroy();
        }
    }

    private final void writePacket(DataOutputStream output, int type, byte[] payload) throws IOException {
        output.writeByte(1);
        output.writeByte(type);
        output.writeInt(payload.length);
        output.write(payload);
        output.flush();
    }

    private final byte[] readPacket(DataInputStream input, int type, int size) throws IOException {
        int readUnsignedByte = input.readUnsignedByte();
        int readUnsignedByte2 = input.readUnsignedByte();
        int readInt = input.readInt();
        if (readUnsignedByte != 1 || readUnsignedByte2 != type || readInt != size) {
            throw new IOException("Unexpected wireless debugging pairing packet.");
        }
        byte[] bArr = new byte[size];
        input.readFully(bArr);
        return bArr;
    }

    private final String readDeviceGuid(byte[] peerInfo) throws IOException {
        int indexOf = indexOf(peerInfo, (byte) 0, 1);
        if (peerInfo[0] == 1 && indexOf > 1) {
            Iterable until = RangesKt.until(1, indexOf);
            if (!(until instanceof Collection) || !((Collection) until).isEmpty()) {
                Iterator it = until.iterator();
                while (it.hasNext()) {
                    byte b = peerInfo[((IntIterator) it).nextInt()];
                    if (33 <= b && b < Byte.MAX_VALUE) {
                    }
                }
            }
            return new String(peerInfo, 1, indexOf - 1, Charsets.US_ASCII);
        }
        throw new IOException("The pairing peer did not return a valid device identity.");
    }

    private final int indexOf(byte[] bArr, byte b, int i) {
        int length = bArr.length;
        while (i < length) {
            if (bArr[i] == b) {
                return i;
            }
            i++;
        }
        return -1;
    }

    private final byte[] deriveKey(byte[] sharedSecret) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(new byte[mac.getMacLength()], mac.getAlgorithm()));
            byte[] doFinal = mac.doFinal(sharedSecret);
            try {
                mac.init(new SecretKeySpec(doFinal, mac.getAlgorithm()));
                mac.update(getKeyInfo());
                mac.update(DEVICE_GUID_TYPE);
                byte[] doFinal2 = mac.doFinal();
                Intrinsics.checkNotNull(doFinal2);
                byte[] copyOf = Arrays.copyOf(doFinal2, 16);
                Intrinsics.checkNotNullExpressionValue(copyOf, "copyOf(...)");
                java.util.Arrays.fill(doFinal2, (byte) 0);
                return copyOf;
            } finally {
                Intrinsics.checkNotNull(doFinal);
                java.util.Arrays.fill(doFinal, (byte) 0);
            }
        } catch (java.security.GeneralSecurityException e) {
            throw new IllegalStateException("Could not derive the pairing key.", e);
        }
    }

    private final Cipher peerInfoCipher(int mode, byte[] key) {
        try {
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(mode, new SecretKeySpec(key, "AES"), new GCMParameterSpec(128, new byte[12]));
            Intrinsics.checkNotNullExpressionValue(cipher, "apply(...)");
            return cipher;
        } catch (java.security.GeneralSecurityException e) {
            throw new IllegalStateException("Could not initialize the pairing cipher.", e);
        }
    }
}
