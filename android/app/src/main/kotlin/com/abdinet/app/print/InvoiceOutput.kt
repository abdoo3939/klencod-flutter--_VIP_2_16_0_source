package com.abdinet.app.print

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.pdf.PdfDocument
import android.os.Bundle
import android.os.CancellationSignal
import android.os.ParcelFileDescriptor
import android.print.PageRange
import android.print.PrintAttributes
import android.print.PrintDocumentAdapter
import android.print.PrintDocumentInfo
import android.print.PrintManager
import java.io.ByteArrayOutputStream
import java.io.FileOutputStream
import kotlin.math.min

/**
 * Invoice image / one-page PDF / Android system print — all from the single
 * [renderReceiptBitmap] source (same layout as ramz-pos), so every output
 * looks identical.
 */
object InvoiceOutput {
    private const val RENDER_W = 1152
    private const val PDF_PAGE_W = 595 // A4 points
    private const val PDF_PAGE_H = 842
    private const val PDF_MARGIN = 36
    private const val PDF_RECEIPT_W = 440

    private fun parse(payload: Map<*, *>): Triple<ReceiptShop, ReceiptInvoice, List<ReceiptItem>> {
        val shop = (payload["shop"] as? Map<*, *>) ?: emptyMap<String, Any>()
        val inv = (payload["invoice"] as? Map<*, *>) ?: emptyMap<String, Any>()
        fun Map<*, *>.s(k: String): String = (this[k] as? String) ?: ""
        fun Map<*, *>.l(k: String): Long = (this[k] as? Number)?.toLong() ?: 0L
        val items = ((inv["items"] as? List<*>) ?: emptyList<Any>()).mapNotNull {
            val m = it as? Map<*, *> ?: return@mapNotNull null
            ReceiptItem(m.s("name"), m.l("qtyMilli"), m.l("priceMinor"), m.l("lineTotalMinor"))
        }
        return Triple(
            ReceiptShop(
                shop.s("name"), shop.s("nameEn"), shop.s("address"),
                shop.s("phone"), shop.s("vatNumber")
            ),
            ReceiptInvoice(
                number = inv.l("number"), createdAt = inv.l("createdAt"),
                customerName = inv.s("customerName"),
                itemsTotalMinor = inv.l("itemsTotalMinor"),
                discountMinor = inv.l("discountMinor"),
                grandTotalMinor = inv.l("grandTotalMinor"),
                exVatMinor = inv.l("exVatMinor"), vatMinor = inv.l("vatMinor"),
                cashMinor = inv.l("cashMinor"), cardMinor = inv.l("cardMinor"),
                debtMinor = inv.l("debtMinor"), qrPayload = inv.s("qrPayload"),
                prepaidMinor = inv.l("prepaidMinor")
            ),
            items
        )
    }

    fun pngBytes(payload: Map<*, *>): ByteArray {
        val (shop, invoice, items) = parse(payload)
        val bitmap = renderReceiptBitmap(shop, invoice, items, widthPx = RENDER_W)
        try {
            val out = ByteArrayOutputStream()
            check(bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)) {
                "تعذر إنشاء صورة الفاتورة"
            }
            return out.toByteArray()
        } finally {
            bitmap.recycle()
        }
    }

    /** Exactly one A4 page; tall receipts scale down, never split (ramz v1.4.2). */
    fun pdfBytes(payload: Map<*, *>): ByteArray {
        val (shop, invoice, items) = parse(payload)
        val bitmap = renderReceiptBitmap(shop, invoice, items, widthPx = RENDER_W)
        val doc = PdfDocument()
        try {
            val contentW = (PDF_PAGE_W - PDF_MARGIN * 2).toFloat()
            val contentH = (PDF_PAGE_H - PDF_MARGIN * 2).toFloat()
            val scale = min(
                min(PDF_RECEIPT_W.toFloat(), contentW) / bitmap.width,
                contentH / bitmap.height
            )
            val widthPt = bitmap.width * scale
            val heightPt = bitmap.height * scale
            val leftPt = (PDF_PAGE_W - widthPt) / 2f
            val page = doc.startPage(
                PdfDocument.PageInfo.Builder(PDF_PAGE_W, PDF_PAGE_H, 1).create()
            )
            page.canvas.drawColor(android.graphics.Color.WHITE)
            page.canvas.drawBitmap(
                bitmap, Rect(0, 0, bitmap.width, bitmap.height),
                RectF(leftPt, PDF_MARGIN.toFloat(), leftPt + widthPt, PDF_MARGIN + heightPt),
                Paint(Paint.FILTER_BITMAP_FLAG)
            )
            doc.finishPage(page)
            val out = ByteArrayOutputStream()
            doc.writeTo(out)
            return out.toByteArray()
        } finally {
            doc.close()
            bitmap.recycle()
        }
    }

    /** Android system print (PrintManager) of the same one-page PDF layout. */
    fun print(context: Context, payload: Map<*, *>) {
        val (shop, invoice, _) = parse(payload)
        printPdf(context, pdfBytes(payload), "INV-${invoice.number} — ${shop.name}")
    }

    /** Android system print (PrintManager) of PDF bytes built in Dart. */
    fun printPdf(context: Context, pdf: ByteArray, jobName: String) {
        val manager = context.getSystemService(Context.PRINT_SERVICE) as PrintManager
        manager.print(jobName, object : PrintDocumentAdapter() {
            override fun onLayout(
                oldAttributes: PrintAttributes?, newAttributes: PrintAttributes?,
                cancellationSignal: CancellationSignal?,
                callback: LayoutResultCallback, extras: Bundle?
            ) {
                if (cancellationSignal?.isCanceled == true) {
                    callback.onLayoutCancelled(); return
                }
                callback.onLayoutFinished(
                    PrintDocumentInfo.Builder("$jobName.pdf")
                        .setContentType(PrintDocumentInfo.CONTENT_TYPE_DOCUMENT)
                        .setPageCount(1).build(),
                    true
                )
            }

            override fun onWrite(
                pages: Array<out PageRange>?, destination: ParcelFileDescriptor,
                cancellationSignal: CancellationSignal?,
                callback: WriteResultCallback
            ) {
                try {
                    FileOutputStream(destination.fileDescriptor).use { it.write(pdf) }
                    callback.onWriteFinished(arrayOf(PageRange.ALL_PAGES))
                } catch (e: Exception) {
                    callback.onWriteFailed(e.message)
                }
            }
        }, null)
    }
}
