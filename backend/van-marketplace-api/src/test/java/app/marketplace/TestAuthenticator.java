package app.marketplace;

import java.math.BigInteger;
import java.nio.ByteBuffer;
import java.time.Instant;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

/** Works like the app on a phone. Written apart from the server code, so that both check each other. */
final class TestAuthenticator {

    private TestAuthenticator() {}

    static String code(String base32) throws Exception {
        var number = BigInteger.ZERO;
        for (var c : base32.toCharArray()) {
            number = number.shiftLeft(5).or(BigInteger.valueOf("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".indexOf(c)));
        }
        var key = new byte[base32.length() * 5 / 8];
        var bytes = number.toByteArray();
        System.arraycopy(bytes, Math.max(0, bytes.length - key.length), key, Math.max(0, key.length - bytes.length), Math.min(bytes.length, key.length));
        return code(key, Instant.now().getEpochSecond() / 30);
    }

    static String code(byte[] key, long step) throws Exception {
        var mac = Mac.getInstance("HmacSHA1");
        mac.init(new SecretKeySpec(key, "HmacSHA1"));
        var hash = mac.doFinal(ByteBuffer.allocate(8).putLong(step).array());
        var at = hash[19] & 15;
        return "%06d".formatted((ByteBuffer.wrap(hash).getInt(at) & Integer.MAX_VALUE) % 1_000_000);
    }
}
