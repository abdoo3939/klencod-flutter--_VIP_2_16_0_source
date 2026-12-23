package com.abdinet.app.print

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import com.abdinet.app.zatca.formatQty
import com.abdinet.app.zatca.isoTimestamp
import com.abdinet.app.zatca.zatcaQrPayloadPhase1
import com.google.zxing.BarcodeFormat
import com.google.zxing.EncodeHintType
import com.google.zxing.qrcode.QRCodeWriter
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import kotlin.math.abs

/** Shop header data for the receipt (from the new shop settings in Dart). */
data class ReceiptShop(
    val name: String, val nameEn: String, val address: String,
    val phone: String, val vatNumber: String
)

data class ReceiptItem(
    val name: String, val qtyMilli: Long,
    val priceMinor: Long, val lineTotalMinor: Long
)

data class ReceiptInvoice(
    val number: Long, val createdAt: Long, val customerName: String,
    val itemsTotalMinor: Long, val discountMinor: Long,
    val grandTotalMinor: Long, val exVatMinor: Long, val vatMinor: Long,
    val cashMinor: Long, val cardMinor: Long, val debtMinor: Long,
    val qrPayload: String, val cancelled: Boolean = false,
    val prepaidMinor: Long = 0
)

fun receiptMoney(minor: Long): String {
    val sign = if (minor < 0) "-" else ""
    val a = abs(minor)
    return sign + String.format(Locale.US, "%,d.%02d", a / 100, a % 100)
}

fun receiptPaidMinor(invoice: ReceiptInvoice): Long =
    invoice.cashMinor + invoice.cardMinor + invoice.prepaidMinor

fun receiptPaymentLabel(invoice: ReceiptInvoice): String {
    val parts = mutableListOf<String>()
    if (invoice.cashMinor > 0) parts.add("نقدي")
    if (invoice.cardMinor > 0) parts.add("شبكة")
    if (invoice.debtMinor > 0) parts.add("آجل")
    return when {
        parts.isEmpty() -> "—"
        parts.size == 1 -> parts[0]
        else -> "مختلط (${parts.joinToString(" + ")})"
    }
}

fun lineVatMinor(lineTotalMinor: Long, vatBasisPoints: Int): Long {
    if (vatBasisPoints <= 0) return 0
    val exVat = Math.round(lineTotalMinor * 10000.0 / (10000 + vatBasisPoints))
    return lineTotalMinor - exVat
}

fun qrBitmap(content: String, sizePx: Int): Bitmap? {
    // Never silently skip the Saudi barcode: retry at lower error
    // correction and smaller sizes before giving up.
    val levels = listOf(
        com.google.zxing.qrcode.decoder.ErrorCorrectionLevel.M,
        com.google.zxing.qrcode.decoder.ErrorCorrectionLevel.L
    )
    for (level in levels) {
        for (size in listOf(sizePx, 512, 384)) {
            try {
                val hints = mapOf(
                    EncodeHintType.CHARACTER_SET to "UTF-8",
                    EncodeHintType.MARGIN to 1,
                    EncodeHintType.ERROR_CORRECTION to level
                )
                val matrix = QRCodeWriter().encode(
                    content, BarcodeFormat.QR_CODE, size, size, hints
                )
                val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.RGB_565)
                for (x in 0 until size) for (y in 0 until size) {
                    bmp.setPixel(x, y, if (matrix[x, y]) Color.BLACK else Color.WHITE)
                }
                return bmp
            } catch (e: Throwable) {
                // try next level/size
            }
        }
    }
    return null
}

/**
 * Renders the invoice exactly like his current printed receipt (photo):
 * shop header, boxed VAT number, invoice meta, items table with
 * «شامل ض.ق.م» sub-lines, totals, payment, big ZATCA QR, thanks footer.
 * Drawn as a bitmap so Arabic shaping/RTL is correct on any thermal printer.
 */
fun renderReceiptBitmap(
    settings: ReceiptShop,
    invoice: ReceiptInvoice,
    items: List<ReceiptItem>,
    widthPx: Int = 1152
): Bitmap {
    val width = widthPx
    val s = width / 576f // scale factor (design width = 80mm head)
    val margin = 26f * s
    val contentW = width - margin * 2

    val estHeight = ((2320 + items.size * 150) * s).toInt() + 240
    val bmp = Bitmap.createBitmap(width, estHeight, Bitmap.Config.ARGB_8888)
    val c = Canvas(bmp)
    c.drawColor(Color.WHITE)

    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.BLACK }
    fun font(size: Float, bold: Boolean = false) {
        paint.textSize = size * s
        paint.typeface = if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
        paint.style = Paint.Style.FILL
    }
    fun center(text: String, y: Float, size: Float, bold: Boolean = false) {
        font(size, bold); paint.textAlign = Paint.Align.CENTER
        c.drawText(text, width / 2f, y, paint)
    }
    fun right(text: String, y: Float, size: Float, bold: Boolean = false) {
        font(size, bold); paint.textAlign = Paint.Align.RIGHT
        c.drawText(text, width - margin, y, paint)
    }
    fun left(text: String, y: Float, size: Float, bold: Boolean = false) {
        font(size, bold); paint.textAlign = Paint.Align.LEFT
        c.drawText(text, margin, y, paint)
    }
    /** Label on the right, value on the left — like his invoice. */
    fun row(label: String, value: String, y: Float, size: Float = 29f, bold: Boolean = true, inset: Float = 0f) {
        font(size, bold); paint.textAlign = Paint.Align.RIGHT
        c.drawText(label, width - margin - inset, y, paint)
        font(size, true); paint.textAlign = Paint.Align.LEFT
        c.drawText(value, margin + inset, y, paint)
    }
    fun dashed(y: Float) {
        paint.style = Paint.Style.STROKE; paint.strokeWidth = 2.8f * s
        paint.pathEffect = android.graphics.DashPathEffect(floatArrayOf(9f * s, 6f * s), 0f)
        c.drawLine(margin, y, width - margin, y, paint)
        paint.pathEffect = null; paint.style = Paint.Style.FILL
    }
    fun money(minor: Long) = receiptMoney(minor) + " ر.س"

    var y = 34f * s

    // ---- Shop icon (simple storefront) ----
    val iconSize = 92f * s
    val iconLeft = (width - iconSize) / 2f
    paint.style = Paint.Style.STROKE; paint.strokeWidth = 3f * s
    c.drawRoundRect(RectF(iconLeft, y, iconLeft + iconSize, y + iconSize), 18f * s, 18f * s, paint)
    paint.style = Paint.Style.FILL
    // awning
    val awnTop = y + 22f * s; val awnBot = y + 42f * s
    val awnL = iconLeft + 16f * s; val awnR = iconLeft + iconSize - 16f * s
    val seg = (awnR - awnL) / 4f
    for (i in 0 until 4) {
        c.drawArc(
            RectF(awnL + seg * i, awnTop, awnL + seg * (i + 1), awnBot + 10f * s),
            0f, 180f, true, paint
        )
    }
    c.drawRect(awnL, awnTop, awnR, awnTop + 6f * s, paint)
    // shop body + door
    paint.style = Paint.Style.STROKE; paint.strokeWidth = 4f * s
    c.drawRect(awnL + 4f * s, awnBot + 4f * s, awnR - 4f * s, y + iconSize - 14f * s, paint)
    paint.style = Paint.Style.FILL
    c.drawRect(
        width / 2f - 9f * s, awnBot + 16f * s,
        width / 2f + 9f * s, y + iconSize - 14f * s, paint
    )
    y += iconSize + 52f * s

    // ---- Header ----
    center(settings.name, y, 47f, bold = true); y += 46f * s
    if (settings.nameEn.isNotBlank()) {
        center(settings.nameEn, y, 29f, bold = true); y += 42f * s
    }
    if (settings.address.isNotBlank()) {
        center(settings.address, y, 27f, bold = true); y += 40f * s
    }
    if (settings.phone.isNotBlank()) {
        center(settings.phone, y, 28f, bold = true); y += 44f * s
    }
    y += 8f * s

    // ---- Boxed VAT number ----
    if (settings.vatNumber.isNotBlank()) {
        val boxH = 104f * s
        paint.style = Paint.Style.STROKE; paint.strokeWidth = 3.6f * s
        c.drawRoundRect(RectF(margin, y, width - margin, y + boxH), 16f * s, 16f * s, paint)
        paint.style = Paint.Style.FILL
        center("الرقم الضريبي: ${settings.vatNumber}", y + 47f * s, 33f, bold = true)
        center("VAT Registration Number", y + 87f * s, 24f, bold = true)
        y += boxH + 40f * s
    }

    if (invoice.cancelled) {
        center("⚠️ فاتورة ملغاة ⚠️", y, 34f, bold = true); y += 50f * s
    }

    // ---- Meta ----
    val date = SimpleDateFormat("yyyy/MM/dd", Locale.US).format(Date(invoice.createdAt))
    val time = SimpleDateFormat("hh:mm a", Locale.US).format(Date(invoice.createdAt))
    val customer = if (invoice.customerName.isBlank()) "نقدي" else invoice.customerName
    row("رقم الفاتورة:", "INV-${invoice.number}", y, 29f); y += 46f * s
    row("التاريخ:", date, y, 29f); y += 46f * s
    row("الوقت:", time, y, 29f); y += 46f * s
    row("العميل:", customer, y, 29f); y += 50f * s

    // ---- Items table ----
    right("تفاصيل الأصناف", y, 30f, bold = true); y += 20f * s
    // columns (RTL): item | qty | price | total
    val colItemR = width - margin
    val colItemL = margin + contentW * 0.50f
    val colQtyL = margin + contentW * 0.34f
    val colPriceL = margin + contentW * 0.17f
    val headerH = 52f * s
    paint.style = Paint.Style.STROKE; paint.strokeWidth = 3.2f * s
    c.drawLine(margin, y, width - margin, y, paint)
    c.drawLine(margin, y + headerH, width - margin, y + headerH, paint)
    paint.style = Paint.Style.FILL
    val hy = y + 38f * s
    font(27f, bold = true); paint.textAlign = Paint.Align.CENTER
    c.drawText("الصنف", (colItemL + colItemR) / 2f, hy, paint)
    c.drawText("الكمية", (colQtyL + colItemL) / 2f, hy, paint)
    c.drawText("السعر", (colPriceL + colQtyL) / 2f, hy, paint)
    c.drawText("الإجمالي", (margin + colPriceL) / 2f, hy, paint)
    y += headerH + 44f * s

    items.forEachIndexed { idx, item ->
        font(30f, bold = true); paint.textAlign = Paint.Align.RIGHT
        val name = ellipsize(item.name, paint, colItemR - colItemL - 34f * s)
        c.drawText(name, colItemR - 30f * s, y, paint)
        font(26f, bold = true); paint.textAlign = Paint.Align.LEFT
        c.drawText("${idx + 1}", colItemR - 22f * s, y, paint)
        font(27f, bold = true); paint.textAlign = Paint.Align.CENTER
        c.drawText(formatQty(item.qtyMilli), (colQtyL + colItemL) / 2f, y, paint)
        c.drawText(receiptMoney(item.priceMinor), (colPriceL + colQtyL) / 2f, y, paint)
        c.drawText(receiptMoney(item.lineTotalMinor), (margin + colPriceL) / 2f, y, paint)
        y += 40f * s
        // sub-line: VAT included in this line
        val vat = lineVatMinor(item.lineTotalMinor, 1500)
        if (vat > 0) {
            font(24f, bold = true); paint.textAlign = Paint.Align.RIGHT
            c.drawText("شامل ض.ق.م: ${money(vat)}", colItemR - 30f * s, y, paint)
        }
        y += 26f * s
        dashed(y); y += 46f * s
    }

    // ---- Totals ----
    if (invoice.discountMinor > 0) {
        row("مجموع الأصناف:", money(invoice.itemsTotalMinor), y, 29f); y += 46f * s
        row("الخصم:", "- " + money(invoice.discountMinor), y, 29f); y += 46f * s
    }
    row("المجموع (غير شامل الضريبة):", money(invoice.exVatMinor), y, 27f); y += 48f * s
    val vatPct = 1500 / 100.0
    val vatPctText = if (vatPct % 1.0 == 0.0) vatPct.toInt().toString() else vatPct.toString()
    row("ضريبة ($vatPctText%):", money(invoice.vatMinor), y, 29f); y += 34f * s

    // Grand total boxed
    val totalBoxH = 78f * s
    paint.style = Paint.Style.STROKE; paint.strokeWidth = 4.4f * s
    c.drawRoundRect(RectF(margin, y, width - margin, y + totalBoxH), 14f * s, 14f * s, paint)
    paint.style = Paint.Style.FILL
    row("الإجمالي:", money(invoice.grandTotalMinor), y + 55f * s, 37f, bold = true, inset = 16f * s)
    y += totalBoxH + 50f * s

    row("طريقة الدفع:", receiptPaymentLabel(invoice), y, 29f); y += 46f * s
    if (invoice.cashMinor > 0 && invoice.cardMinor > 0) {
        row("نقدي:", money(invoice.cashMinor), y, 27f); y += 42f * s
        row("شبكة:", money(invoice.cardMinor), y, 27f); y += 42f * s
    }
    if (invoice.prepaidMinor > 0) {
        row("عربون مدفوع مسبقًا:", money(invoice.prepaidMinor), y, 27f); y += 42f * s
    }
    row("المدفوع:", money(receiptPaidMinor(invoice)), y, 30f, bold = true); y += 46f * s
    if (invoice.debtMinor > 0) {
        row("المتبقي (آجل):", money(invoice.debtMinor), y, 30f, bold = true); y += 46f * s
    }
    y += 6f * s
    dashed(y); y += 36f * s

    // ---- ZATCA QR ----
    // v1.6: signed invoices print their stored Phase-2 QR (tags 1-9);
    // unsigned invoices keep the Phase-1 QR. Phase-2 payloads are dense,
    // so they print larger to stay scannable on 58mm paper.
    val payload = try {
        invoice.qrPayload.ifBlank {
            zatcaQrPayloadPhase1(
                settings.name, settings.vatNumber, isoTimestamp(invoice.createdAt),
                invoice.grandTotalMinor, invoice.vatMinor
            )
        }
    } catch (e: Throwable) {
        null // print without QR rather than crash
    }
    val qrSize = if ((payload?.length ?: 0) > 200) {
        (contentW - 24f * s).toInt()
    } else {
        (300f * s).toInt()
    }
    payload?.let { qrBitmap(it, qrSize) }?.let { qr ->
        val left = (width - qrSize) / 2f
        paint.style = Paint.Style.STROKE; paint.strokeWidth = 3f * s
        c.drawRoundRect(
            RectF(left - 12f * s, y, left + qrSize + 12f * s, y + qrSize + 24f * s),
            14f * s, 14f * s, paint
        )
        paint.style = Paint.Style.FILL
        c.drawBitmap(qr, left, y + 12f * s, paint)
        y += qrSize + 24f * s + 40f * s
    }

    // ---- Footer ----
    val footH = 68f * s
    paint.style = Paint.Style.STROKE; paint.strokeWidth = 3.4f * s
    c.drawRoundRect(RectF(margin, y, width - margin, y + footH), 14f * s, 14f * s, paint)
    paint.style = Paint.Style.FILL
    center("شكراً لزيارتكم - نتمنى لكم تجربة ممتعة", y + 47f * s, 27f, bold = true)
    y += footH + 46f * s
    val year = Calendar.getInstance().apply { timeInMillis = invoice.createdAt }.get(Calendar.YEAR)
    center("© $year ${settings.name}", y, 24f, bold = true)
    y += 30f * s

    val finalH = y.toInt().coerceAtMost(estHeight)
    return Bitmap.createBitmap(bmp, 0, 0, width, finalH)
}

private fun ellipsize(text: String, paint: Paint, maxWidth: Float): String {
    if (paint.measureText(text) <= maxWidth) return text
    var t = text
    while (t.isNotEmpty() && paint.measureText("$t…") > maxWidth) t = t.dropLast(1)
    return "$t…"
}

