package com.abdinet.app

import android.os.Handler
import android.os.Looper
import com.abdinet.app.print.InvoiceOutput
import com.abdinet.app.zatca.ZatcaBridge
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterFragmentActivity() {
    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val zatcaChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, "com.abdinet.app/zatca"
        )
        zatcaChannel.setMethodCallHandler { call, result ->
            // All ZATCA / receipt work runs off the UI thread; results and
            // onboarding progress steps are posted back to the main thread.
            executor.execute {
                try {
                    val value: Any? = when (call.method) {
                        "getConfig" -> ZatcaBridge.load(this)?.publicMap()
                        "onboard" -> {
                            @Suppress("UNCHECKED_CAST")
                            val args = call.arguments as Map<String, Any?>
                            @Suppress("UNCHECKED_CAST")
                            val form = args["form"] as Map<String, Any?>
                            ZatcaBridge.onboard(
                                this, form, (args["otp"] as? String) ?: ""
                            ) { step ->
                                mainHandler.post {
                                    zatcaChannel.invokeMethod("onboardStep", step)
                                }
                            }
                        }
                        "setEnabled" -> ZatcaBridge.setEnabled(
                            this, (call.arguments as? Boolean) ?: false
                        )
                        "sign" -> ZatcaBridge.sign(
                            this, call.arguments as Map<*, *>
                        )
                        "rewindChain" -> {
                            val a = call.arguments as Map<*, *>
                            ZatcaBridge.rewindChain(
                                this,
                                (a["icv"] as? Number)?.toLong() ?: 0L,
                                (a["pih"] as? String) ?: "",
                                (a["env"] as? String) ?: "",
                                (a["vatNumber"] as? String) ?: ""
                            )
                        }
                        "reportPending" -> ZatcaBridge.reportPending(
                            this, (call.arguments as? List<*>) ?: emptyList<Any>()
                        )
                        "restoreConfig" -> ZatcaBridge.restoreConfig(
                            this, call.arguments as Map<*, *>
                        )
                        "receiptPng" -> InvoiceOutput.pngBytes(call.arguments as Map<*, *>)
                        "receiptPdf" -> InvoiceOutput.pdfBytes(call.arguments as Map<*, *>)
                        "printReceipt" -> {
                            val payload = call.arguments as Map<*, *>
                            mainHandler.post { InvoiceOutput.print(this, payload) }
                            true
                        }
                        "printPdf" -> {
                            val args = call.arguments as Map<*, *>
                            val pdf = args["pdfBytes"] as? ByteArray
                                ?: throw IllegalArgumentException("تعذر تجهيز الفاتورة للطباعة")
                            val jobName = (args["jobName"] as? String)
                                ?.takeIf { it.isNotBlank() } ?: "فاتورة"
                            mainHandler.post { InvoiceOutput.printPdf(this, pdf, jobName) }
                            true
                        }
                        else -> {
                            mainHandler.post { result.notImplemented() }
                            return@execute
                        }
                    }
                    mainHandler.post { result.success(value) }
                } catch (e: Throwable) {
                    mainHandler.post {
                        result.error("ZATCA_ERROR", e.message ?: "حدث خطأ غير متوقع", null)
                    }
                }
            }
        }
    }
}
