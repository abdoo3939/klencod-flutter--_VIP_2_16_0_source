package com.abdinet.app.zatca

import java.math.BigInteger
import java.security.MessageDigest
import java.security.SecureRandom
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec

/**
 * Minimal secp256k1 ECDSA in pure Kotlin (BigInteger only).
 *
 * Why hand-written: Android's bundled BouncyCastle is stripped and does not
 * expose secp256k1 signing reliably on API 25 (SUNMI V2, Android 7.1.1), and
 * shipping bcprov in the APK risks provider/class conflicts with the
 * platform copy. ZATCA requires exactly this curve, so we implement the
 * small, well-specified subset we need: key generation, public key,
 * RFC 6979 deterministic ECDSA signing over a SHA-256 digest, verification,
 * and DER signature encoding. Verified against BouncyCastle/openssl in tests.
 */
object Secp256k1 {
    // Curve: y^2 = x^3 + 7 (mod p)
    val P = BigInteger("FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEFFFFFC2F", 16)
    val N = BigInteger("FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141", 16)
    private val Gx = BigInteger("79BE667EF9DCBBAC55A06295CE870B07029BFCDB2DCE28D959F2815B16F81798", 16)
    private val Gy = BigInteger("483ADA7726A3C4655DA4FBFC0E1108A8FD17B448A68554199C47D08FFB10D4B8", 16)
    private val G = EcPoint(Gx, Gy)

    data class EcPoint(val x: BigInteger, val y: BigInteger)

    fun generatePrivateKey(random: SecureRandom = SecureRandom()): BigInteger {
        while (true) {
            val bytes = ByteArray(32).also { random.nextBytes(it) }
            val d = BigInteger(1, bytes)
            if (d.signum() > 0 && d < N) return d
        }
    }

    fun publicKey(privateKey: BigInteger): EcPoint = multiply(G, privateKey)

    /** Uncompressed point encoding 0x04 || X(32) || Y(32). */
    fun publicKeyBytes(privateKey: BigInteger): ByteArray {
        val q = publicKey(privateKey)
        return byteArrayOf(0x04) + toBytes32(q.x) + toBytes32(q.y)
    }

    fun toBytes32(v: BigInteger): ByteArray {
        val raw = v.toByteArray()
        val out = ByteArray(32)
        val srcPos = maxOf(0, raw.size - 32)
        val len = minOf(raw.size, 32)
        System.arraycopy(raw, srcPos, out, 32 - len, len)
        return out
    }

    fun privateKeyToBytes(d: BigInteger): ByteArray = toBytes32(d)
    fun privateKeyFromBytes(bytes: ByteArray): BigInteger {
        val d = BigInteger(1, bytes)
        require(d.signum() > 0 && d < N) { "مفتاح خاص غير صالح" }
        return d
    }

    /**
     * ECDSA sign a SHA-256 digest (32 bytes). Deterministic k via RFC 6979
     * (HMAC-SHA256), low-S normalized. Returns DER SEQUENCE of (r, s) —
     * the format ZATCA expects in SignatureValue and QR tag 7.
     */
    fun signDigestDer(privateKey: BigInteger, digest: ByteArray): ByteArray {
        require(digest.size == 32) { "digest must be 32 bytes" }
        val z = BigInteger(1, digest)
        var k = rfc6979K(privateKey, digest)
        while (true) {
            val point = multiply(G, k)
            val r = point.x.mod(N)
            if (r.signum() != 0) {
                var s = k.modInverse(N).multiply(z.add(r.multiply(privateKey))).mod(N)
                if (s.signum() != 0) {
                    if (s > N.shiftRight(1)) s = N.subtract(s) // low-S
                    return derSignature(r, s)
                }
            }
            // Astronomically unlikely: derive next k and retry.
            k = rfc6979K(privateKey, sha256(digest + toBytes32(k)))
        }
    }

    /** Sign data the way ZATCA does: SHA256withECDSA over [data]. */
    fun signDataDer(privateKey: BigInteger, data: ByteArray): ByteArray =
        signDigestDer(privateKey, sha256(data))

    fun verifyDigestDer(publicKey: EcPoint, digest: ByteArray, derSignature: ByteArray): Boolean {
        val (r, s) = try {
            parseDerSignature(derSignature)
        } catch (e: Exception) {
            return false
        }
        if (r.signum() <= 0 || r >= N || s.signum() <= 0 || s >= N) return false
        val z = BigInteger(1, digest)
        val w = s.modInverse(N)
        val u1 = z.multiply(w).mod(N)
        val u2 = r.multiply(w).mod(N)
        val point = add(multiply(G, u1), multiply(publicKey, u2)) ?: return false
        return point.x.mod(N) == r
    }

    fun derSignature(r: BigInteger, s: BigInteger): ByteArray {
        fun intDer(v: BigInteger): ByteArray {
            var raw = v.toByteArray() // two's complement, already 0x00-prefixed if needed
            if (raw.size > 1 && raw[0].toInt() == 0 && (raw[1].toInt() and 0x80) == 0) {
                raw = raw.copyOfRange(1, raw.size)
            }
            return byteArrayOf(0x02, raw.size.toByte()) + raw
        }
        val body = intDer(r) + intDer(s)
        return byteArrayOf(0x30, body.size.toByte()) + body
    }

    fun parseDerSignature(der: ByteArray): Pair<BigInteger, BigInteger> {
        var i = 0
        require(der[i++].toInt() == 0x30) { "not a SEQUENCE" }
        i++ // total length (short form for ECDSA sigs)
        fun readInt(): BigInteger {
            require(der[i++].toInt() == 0x02) { "not an INTEGER" }
            val len = der[i++].toInt() and 0xFF
            val v = BigInteger(1, der.copyOfRange(i, i + len))
            i += len
            return v
        }
        return readInt() to readInt()
    }

    // ---- Point arithmetic (affine; signing is rare, speed is fine) ----

    private fun add(p: EcPoint?, q: EcPoint?): EcPoint? {
        if (p == null) return q
        if (q == null) return p
        if (p.x == q.x) {
            if (p.y.add(q.y).mod(P).signum() == 0) return null // P + (-P) = infinity
            return double(p)
        }
        val lambda = q.y.subtract(p.y).multiply(q.x.subtract(p.x).mod(P).modInverse(P)).mod(P)
        val x = lambda.multiply(lambda).subtract(p.x).subtract(q.x).mod(P)
        val y = lambda.multiply(p.x.subtract(x)).subtract(p.y).mod(P)
        return EcPoint(x, y)
    }

    private fun double(p: EcPoint): EcPoint? {
        if (p.y.signum() == 0) return null
        // lambda = 3x^2 / 2y  (a = 0 for secp256k1)
        val lambda = BigInteger.valueOf(3).multiply(p.x).multiply(p.x)
            .multiply(BigInteger.valueOf(2).multiply(p.y).mod(P).modInverse(P)).mod(P)
        val x = lambda.multiply(lambda).subtract(BigInteger.valueOf(2).multiply(p.x)).mod(P)
        val y = lambda.multiply(p.x.subtract(x)).subtract(p.y).mod(P)
        return EcPoint(x, y)
    }

    private fun multiply(point: EcPoint, scalar: BigInteger): EcPoint {
        var result: EcPoint? = null
        var addend: EcPoint? = point
        var k = scalar
        while (k.signum() > 0) {
            if (k.testBit(0)) result = add(result, addend)
            addend = addend?.let { double(it) }
            k = k.shiftRight(1)
        }
        return result ?: error("point at infinity")
    }

    // ---- RFC 6979 deterministic k (HMAC-SHA256) ----

    private fun rfc6979K(privateKey: BigInteger, digest: ByteArray): BigInteger {
        val bx = toBytes32(privateKey) + bitsToOctets(digest)
        var v = ByteArray(32) { 0x01 }
        var k = ByteArray(32) { 0x00 }
        k = hmacSha256(k, v + byteArrayOf(0x00) + bx)
        v = hmacSha256(k, v)
        k = hmacSha256(k, v + byteArrayOf(0x01) + bx)
        v = hmacSha256(k, v)
        while (true) {
            v = hmacSha256(k, v)
            val candidate = BigInteger(1, v)
            if (candidate.signum() > 0 && candidate < N) return candidate
            k = hmacSha256(k, v + byteArrayOf(0x00))
            v = hmacSha256(k, v)
        }
    }

    private fun bitsToOctets(digest: ByteArray): ByteArray {
        var z = BigInteger(1, digest)
        if (z >= N) z = z.subtract(N)
        return toBytes32(z)
    }

    private fun hmacSha256(key: ByteArray, data: ByteArray): ByteArray {
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(key, "HmacSHA256"))
        return mac.doFinal(data)
    }

    fun sha256(data: ByteArray): ByteArray =
        MessageDigest.getInstance("SHA-256").digest(data)
}
