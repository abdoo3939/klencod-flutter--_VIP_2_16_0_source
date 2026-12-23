package com.abdinet.app.zatca

import java.io.ByteArrayOutputStream
import java.math.BigInteger

/**
 * Tiny ASN.1 DER encoder/decoder — just enough for a ZATCA CSR
 * (PKCS#10) and for reading back the X.509 certificate ZATCA returns
 * (issuer, serial, public key, certificate signature for QR tags 8/9).
 * Pure Kotlin, API 25 safe.
 */
object Der {
    fun length(len: Int): ByteArray = when {
        len < 0x80 -> byteArrayOf(len.toByte())
        len <= 0xFF -> byteArrayOf(0x81.toByte(), len.toByte())
        len <= 0xFFFF -> byteArrayOf(0x82.toByte(), (len shr 8).toByte(), len.toByte())
        else -> byteArrayOf(
            0x83.toByte(), (len shr 16).toByte(), (len shr 8).toByte(), len.toByte()
        )
    }

    fun tlv(tag: Int, content: ByteArray): ByteArray =
        byteArrayOf(tag.toByte()) + length(content.size) + content

    fun sequence(vararg parts: ByteArray): ByteArray =
        tlv(0x30, parts.fold(ByteArray(0)) { acc, p -> acc + p })

    fun set(vararg parts: ByteArray): ByteArray =
        tlv(0x31, parts.fold(ByteArray(0)) { acc, p -> acc + p })

    fun integer(value: BigInteger): ByteArray = tlv(0x02, value.toByteArray())
    fun integer(value: Long): ByteArray = integer(BigInteger.valueOf(value))

    fun oid(dotted: String): ByteArray {
        val parts = dotted.split(".").map { it.toLong() }
        val out = ByteArrayOutputStream()
        out.write((parts[0] * 40 + parts[1]).toInt())
        for (part in parts.drop(2)) {
            if (part == 0L) {
                out.write(0)
                continue
            }
            val stack = mutableListOf<Int>()
            var v = part
            while (v > 0) {
                stack.add((v and 0x7F).toInt())
                v = v shr 7
            }
            for (i in stack.indices.reversed()) {
                out.write(if (i == 0) stack[i] else stack[i] or 0x80)
            }
        }
        return tlv(0x06, out.toByteArray())
    }

    fun utf8(value: String): ByteArray = tlv(0x0C, value.toByteArray(Charsets.UTF_8))
    fun printable(value: String): ByteArray = tlv(0x13, value.toByteArray(Charsets.US_ASCII))
    fun octetString(content: ByteArray): ByteArray = tlv(0x04, content)
    fun bitString(content: ByteArray): ByteArray = tlv(0x03, byteArrayOf(0) + content)
    fun explicit(tagNo: Int, content: ByteArray): ByteArray = tlv(0xA0 + tagNo, content)
    fun implicitConstructed(tagNo: Int, content: ByteArray): ByteArray = tlv(0xA0 + tagNo, content)

    /** One RDN: SET { SEQUENCE { OID, value } } */
    fun rdn(oidDotted: String, valueDer: ByteArray): ByteArray =
        set(sequence(oid(oidDotted), valueDer))

    fun name(rdns: List<ByteArray>): ByteArray =
        sequence(*rdns.toTypedArray())

    // ---------------- Decoding ----------------

    class Node(val tag: Int, val content: ByteArray, val full: ByteArray) {
        fun children(): List<Node> = parseAll(content)
        fun asBigInteger(): BigInteger = BigInteger(content)
        fun asString(): String = when (tag) {
            0x1E -> String(content, Charsets.UTF_16BE) // BMPString
            0x14, 0x13, 0x16, 0x1A -> String(content, Charsets.US_ASCII)
            else -> String(content, Charsets.UTF_8)
        }
    }

    fun parseAll(bytes: ByteArray): List<Node> {
        val out = mutableListOf<Node>()
        var i = 0
        while (i < bytes.size) {
            val (node, next) = parseOne(bytes, i)
            out.add(node)
            i = next
        }
        return out
    }

    fun parseOne(bytes: ByteArray, offset: Int = 0): Pair<Node, Int> {
        var i = offset
        require(i < bytes.size) { "DER: unexpected end" }
        var tag = bytes[i++].toInt() and 0xFF
        if (tag and 0x1F == 0x1F) { // multi-byte tag (not expected here)
            while (bytes[i - 1].toInt() and 0x80 != 0) {
                tag = (tag shl 8) or (bytes[i++].toInt() and 0xFF)
            }
        }
        require(i < bytes.size) { "DER: missing length" }
        val firstLen = bytes[i++].toInt() and 0xFF
        val len: Int = if (firstLen < 0x80) {
            firstLen
        } else {
            val count = firstLen and 0x7F
            require(count in 1..4 && i + count <= bytes.size) { "DER: bad length" }
            var v = 0
            repeat(count) { v = (v shl 8) or (bytes[i++].toInt() and 0xFF) }
            v
        }
        require(i + len <= bytes.size) { "DER: content overruns buffer" }
        val content = bytes.copyOfRange(i, i + len)
        val full = bytes.copyOfRange(offset, i + len)
        return Node(tag, content, full) to (i + len)
    }

    fun oidToString(content: ByteArray): String {
        if (content.isEmpty()) return ""
        val first = content[0].toInt() and 0xFF
        val sb = StringBuilder("${first / 40}.${first % 40}")
        var value = 0L
        for (idx in 1 until content.size) {
            val b = content[idx].toInt() and 0xFF
            value = (value shl 7) or (b and 0x7F).toLong()
            if (b and 0x80 == 0) {
                sb.append('.').append(value)
                value = 0
            }
        }
        return sb.toString()
    }
}

/** SubjectPublicKeyInfo for a secp256k1 key. */
fun secp256k1Spki(publicKeyPointBytes: ByteArray): ByteArray = Der.sequence(
    Der.sequence(
        Der.oid("1.2.840.10045.2.1"), // ecPublicKey
        Der.oid("1.3.132.0.10")       // secp256k1
    ),
    Der.bitString(publicKeyPointBytes)
)

data class ZatcaCsrData(
    val commonName: String,        // EGS unit name (CN)
    val organizationName: String,  // O — legal name
    val organizationUnit: String,  // OU — branch / unit
    val serialNumber: String,      // 1-<solution>|2-<model>|3-<uuid>
    val vatNumber: String,         // UID
    val invoiceType: String,       // title: 1100 / 1000 / 0100
    val registeredAddress: String,
    val businessCategory: String,
    val certificateTemplate: String // TSTZATCA-Code-Signing / PRE... / ZATCA-...
)

/**
 * Build a PKCS#10 CSR exactly in the shape ZATCA's published OpenSSL config
 * produces: subject C/O/OU/CN, extension 1.3.6.1.4.1.311.20.2 with the
 * certificate template name as PrintableString, and subjectAltName as a
 * directoryName carrying SN (surname OID 2.5.4.4, as OpenSSL writes it),
 * UID, title, registeredAddress (2.5.4.26), businessCategory (2.5.4.15).
 * Signed ecdsa-with-SHA256. Returns PEM text.
 */
fun buildZatcaCsrPem(privateKey: BigInteger, data: ZatcaCsrData): String {
    val subject = Der.name(
        listOf(
            Der.rdn("2.5.4.6", Der.printable("SA")),                 // C
            Der.rdn("2.5.4.10", Der.utf8(data.organizationName)),    // O
            Der.rdn("2.5.4.11", Der.utf8(data.organizationUnit)),    // OU
            Der.rdn("2.5.4.3", Der.utf8(data.commonName))            // CN
        )
    )
    val altName = Der.name(
        listOf(
            Der.rdn("2.5.4.4", Der.utf8(data.serialNumber)),                    // SN
            Der.rdn("0.9.2342.19200300.100.1.1", Der.utf8(data.vatNumber)),     // UID
            Der.rdn("2.5.4.12", Der.utf8(data.invoiceType)),                    // title
            Der.rdn("2.5.4.26", Der.utf8(data.registeredAddress)),              // registeredAddress
            Der.rdn("2.5.4.15", Der.utf8(data.businessCategory))                // businessCategory
        )
    )
    val extensions = Der.sequence(
        // certificate template name
        Der.sequence(
            Der.oid("1.3.6.1.4.1.311.20.2"),
            Der.octetString(Der.printable(data.certificateTemplate))
        ),
        // subjectAltName = directoryName [4]
        Der.sequence(
            Der.oid("2.5.29.17"),
            Der.octetString(
                Der.sequence(Der.implicitConstructed(4, altName))
            )
        )
    )
    val attributes = Der.implicitConstructed(
        0,
        Der.sequence(
            Der.oid("1.2.840.113549.1.9.14"), // extensionRequest
            Der.set(extensions)
        )
    )
    val tbs = Der.sequence(
        Der.integer(0), // version v1
        subject,
        secp256k1Spki(Secp256k1.publicKeyBytes(privateKey)),
        attributes
    )
    val signature = Secp256k1.signDataDer(privateKey, tbs)
    val csr = Der.sequence(
        tbs,
        Der.sequence(Der.oid("1.2.840.10045.4.3.2")), // ecdsa-with-SHA256
        Der.bitString(signature)
    )
    return pemEncode("CERTIFICATE REQUEST", csr)
}

fun pemEncode(label: String, der: ByteArray): String {
    val b64 = encodeBase64(der)
    val sb = StringBuilder()
    sb.append("-----BEGIN ").append(label).append("-----\n")
    var i = 0
    while (i < b64.length) {
        sb.append(b64.substring(i, minOf(i + 64, b64.length))).append('\n')
        i += 64
    }
    sb.append("-----END ").append(label).append("-----\n")
    return sb.toString()
}

// ---------------- X.509 certificate reading ----------------

data class ZatcaCertificate(
    /** Base64 body of the certificate (what goes in ds:X509Certificate). */
    val base64Body: String,
    val issuerName: String,
    val serialNumber: String,
    /** SubjectPublicKeyInfo DER — QR tag 8. */
    val publicKeySpki: ByteArray,
    /** ZATCA's signature over the certificate — QR tag 9 (simplified only). */
    val certificateSignature: ByteArray
)

private val OID_SHORT_NAMES = mapOf(
    "2.5.4.3" to "CN", "2.5.4.4" to "SN", "2.5.4.5" to "SERIALNUMBER",
    "2.5.4.6" to "C", "2.5.4.7" to "L", "2.5.4.8" to "ST",
    "2.5.4.9" to "STREET", "2.5.4.10" to "O", "2.5.4.11" to "OU",
    "2.5.4.12" to "title", "2.5.4.15" to "businessCategory",
    "2.5.4.26" to "registeredAddress",
    "0.9.2342.19200300.100.1.25" to "DC",
    "0.9.2342.19200300.100.1.1" to "UID",
    "1.2.840.113549.1.9.1" to "emailAddress"
)

/** Format an X.501 Name the way ZATCA expects in X509IssuerName (reversed RDN order). */
fun formatX501Name(nameNode: Der.Node): String {
    val rdns = nameNode.children().map { rdn ->
        rdn.children().joinToString("+") { atv ->
            val parts = atv.children()
            val oid = Der.oidToString(parts[0].content)
            val label = OID_SHORT_NAMES[oid] ?: oid
            "$label=${parts[1].asString()}"
        }
    }
    return rdns.reversed().joinToString(", ")
}

/**
 * Parse the certificate ZATCA returns. [binarySecurityToken] is Base64 of
 * the certificate's Base64 body; decode once for the body text, again for DER.
 */
fun parseZatcaCertificate(binarySecurityToken: String): ZatcaCertificate {
    val body = String(
        decodeBase64(binarySecurityToken), Charsets.UTF_8
    ).filter { !it.isWhitespace() }
    return parseZatcaCertificateBody(body)
}

fun parseZatcaCertificateBody(base64Body: String): ZatcaCertificate {
    val der = decodeBase64(base64Body)
    val cert = Der.parseOne(der).first
    val parts = cert.children()
    require(parts.size == 3) { "شهادة غير صالحة" }
    val tbs = parts[0].children()
    var idx = 0
    if (tbs[0].tag == 0xA0) idx = 1 // [0] version
    val serial = tbs[idx].asBigInteger().toString()
    val issuer = tbs[idx + 2]
    val spki = tbs[idx + 5]
    val signatureBits = parts[2].content
    require(signatureBits.isNotEmpty()) { "شهادة بلا توقيع" }
    val certSignature = signatureBits.copyOfRange(1, signatureBits.size) // drop unused-bits byte
    return ZatcaCertificate(
        base64Body = base64Body,
        issuerName = formatX501Name(issuer),
        serialNumber = serial,
        publicKeySpki = spki.full,
        certificateSignature = certSignature
    )
}
