package com.abdinet.app.zatca

import java.io.ByteArrayOutputStream
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.roundToLong

// Pure-Kotlin Base64 (java.util.Base64 needs API 26+; copied from ramz-pos).
private const val B64_ALPHABET =
    "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

fun encodeBase64(bytes: ByteArray): String {
    val sb = StringBuilder((bytes.size + 2) / 3 * 4)
    var i = 0
    while (i < bytes.size) {
        val b0 = bytes[i].toInt() and 0xFF
        val b1 = if (i + 1 < bytes.size) bytes[i + 1].toInt() and 0xFF else 0
        val b2 = if (i + 2 < bytes.size) bytes[i + 2].toInt() and 0xFF else 0
        sb.append(B64_ALPHABET[b0 shr 2])
        sb.append(B64_ALPHABET[((b0 and 3) shl 4) or (b1 shr 4)])
        sb.append(if (i + 1 < bytes.size) B64_ALPHABET[((b1 and 15) shl 2) or (b2 shr 6)] else '=')
        sb.append(if (i + 2 < bytes.size) B64_ALPHABET[b2 and 63] else '=')
        i += 3
    }
    return sb.toString()
}

fun decodeBase64(text: String): ByteArray {
    val clean = text.filter { !it.isWhitespace() }
    val out = ByteArrayOutputStream(clean.length * 3 / 4)
    var i = 0
    while (i + 4 <= clean.length) {
        val v = IntArray(4) { j ->
            val c = clean[i + j]
            if (c == '=') 0 else B64_ALPHABET.indexOf(c).also { require(it >= 0) { "base64 غير صالح" } }
        }
        out.write((v[0] shl 2) or (v[1] shr 4))
        if (clean[i + 2] != '=') out.write(((v[1] and 15) shl 4) or (v[2] shr 2))
        if (clean[i + 3] != '=') out.write(((v[2] and 3) shl 6) or v[3])
        i += 4
    }
    return out.toByteArray()
}

data class VatSplit(val exVatMinor: Long, val vatMinor: Long)

/** Extract VAT from a VAT-inclusive total. vatBasisPoints: 1500 = 15%. */
fun splitVatInclusive(grandTotalMinor: Long, vatBasisPoints: Int): VatSplit {
    if (vatBasisPoints <= 0) return VatSplit(grandTotalMinor, 0)
    val exVat = (grandTotalMinor * 10000.0 / (10000 + vatBasisPoints)).roundToLong()
    return VatSplit(exVat, grandTotalMinor - exVat)
}

fun formatQty(milli: Long): String {
    val sign = if (milli < 0) "-" else ""
    val a = kotlin.math.abs(milli)
    val whole = a / 1000
    val frac = (a % 1000).toInt()
    if (frac == 0) return sign + whole
    val f = "%03d".format(frac).trimEnd('0')
    return "$sign$whole.$f"
}

private fun tlv(tag: Int, value: String): ByteArray {
    var v = value.toByteArray(Charsets.UTF_8)
    if (v.size > 255) v = v.copyOf(255)
    return byteArrayOf(tag.toByte(), v.size.toByte()) + v
}

/** ZATCA Phase-1 simplified invoice QR (TLV tags 1-5 → Base64). */
fun zatcaQrPayloadPhase1(
    sellerName: String,
    vatNumber: String,
    timestampIso: String,
    totalWithVatMinor: Long,
    vatMinor: Long
): String {
    fun amount(m: Long) = "%.2f".format(Locale.US, m / 100.0)
    val bytes = tlv(1, sellerName) + tlv(2, vatNumber) + tlv(3, timestampIso) +
        tlv(4, amount(totalWithVatMinor)) + tlv(5, amount(vatMinor))
    return encodeBase64(bytes)
}

fun isoTimestamp(millis: Long): String {
    val f = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US)
    f.timeZone = java.util.TimeZone.getTimeZone("UTC")
    return f.format(Date(millis))
}
