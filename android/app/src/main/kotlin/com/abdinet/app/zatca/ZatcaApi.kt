package com.abdinet.app.zatca

import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/**
 * ZATCA Fatoora API client (Phase 2). Plain HttpURLConnection — no extra
 * dependency, works on API 25. All calls are blocking; run on IO dispatcher.
 *
 * Environments (official gateway gw-fatoora.zatca.gov.sa):
 * - SANDBOX:    /e-invoicing/developer-portal, fixed OTP, test VAT only
 * - SIMULATION: /e-invoicing/simulation, OTP from Fatoora simulation portal
 * - PRODUCTION: /e-invoicing/core, OTP from Fatoora portal (single-use, 1h)
 */
enum class ZatcaEnv(
    val baseUrl: String,
    val certificateTemplate: String,
    val arabicLabel: String
) {
    SANDBOX(
        "https://gw-fatoora.zatca.gov.sa/e-invoicing/developer-portal",
        "TSTZATCA-Code-Signing", "تجريبية (Sandbox)"
    ),
    SIMULATION(
        "https://gw-fatoora.zatca.gov.sa/e-invoicing/simulation",
        "PREZATCA-Code-Signing", "محاكاة (Simulation)"
    ),
    PRODUCTION(
        "https://gw-fatoora.zatca.gov.sa/e-invoicing/core",
        "ZATCA-Code-Signing", "إنتاج (Production)"
    );

    companion object {
        fun of(name: String): ZatcaEnv =
            values().firstOrNull { it.name == name } ?: PRODUCTION
    }
}

data class ZatcaCsidResponse(
    val requestId: String,
    val binarySecurityToken: String,
    val secret: String,
    val dispositionMessage: String,
    val errors: List<String>
)

data class ZatcaValidationMessage(val code: String, val category: String, val message: String)

data class ZatcaSubmitResponse(
    val httpCode: Int,
    // REPORTED / CLEARED (reporting & clearance) or PASS / WARNING / ERROR
    // (compliance checks, from validationResults.status) / NOT_* / ""
    val status: String,
    val errors: List<ZatcaValidationMessage>,
    val warnings: List<ZatcaValidationMessage>,
    val clearedInvoiceXml: String = "",
    val infos: List<ZatcaValidationMessage> = emptyList()
) {
    /**
     * HTTP 200 = clean pass, HTTP 202 = accepted WITH warnings (compliance
     * WARNING, reporting/clearance with warningMessages). Both are success;
     * warnings are kept for display, never treated as failure.
     */
    val accepted: Boolean
        get() = (httpCode == 200 || httpCode == 202) && errors.isEmpty() &&
            status in setOf("REPORTED", "CLEARED", "PASS", "WARNING")
}

class ZatcaApiException(message: String, val httpCode: Int = -1) : Exception(message)

class ZatcaApi(val env: ZatcaEnv) {

    /** Step 1: compliance CSID. No auth; OTP header + CSR (Base64 of PEM). */
    fun requestComplianceCsid(csrPem: String, otp: String): ZatcaCsidResponse {
        val body = JSONObject().put("csr", encodeBase64(csrPem.toByteArray(Charsets.UTF_8)))
        val (code, text) = post(
            "/compliance", body.toString(),
            headers = mapOf("OTP" to otp)
        )
        return parseCsid(code, text, "طلب شهادة الامتثال")
    }

    /** Step 2: compliance check document, Basic auth with compliance CSID. */
    fun submitComplianceInvoice(
        complianceToken: String, complianceSecret: String,
        invoiceHash: String, uuid: String, signedXml: String
    ): ZatcaSubmitResponse {
        val (code, text) = post(
            "/compliance/invoices", invoiceBody(invoiceHash, uuid, signedXml),
            headers = basicAuth(complianceToken, complianceSecret)
        )
        return parseSubmit(code, text)
    }

    /** Step 3: production CSID, Basic auth with compliance CSID. */
    fun requestProductionCsid(
        complianceToken: String, complianceSecret: String, complianceRequestId: String
    ): ZatcaCsidResponse {
        val body = JSONObject().put("compliance_request_id", complianceRequestId)
        val (code, text) = post(
            "/production/csids", body.toString(),
            headers = basicAuth(complianceToken, complianceSecret)
        )
        return parseCsid(code, text, "طلب شهادة الإنتاج")
    }

    /** Renewal: PATCH with fresh CSR + OTP, Basic auth with current production CSID. */
    fun renewProductionCsid(
        productionToken: String, productionSecret: String, csrPem: String, otp: String
    ): ZatcaCsidResponse {
        val body = JSONObject().put("csr", encodeBase64(csrPem.toByteArray(Charsets.UTF_8)))
        val (code, text) = request(
            "PATCH", "/production/csids", body.toString(),
            headers = basicAuth(productionToken, productionSecret) + ("OTP" to otp)
        )
        return parseCsid(code, text, "تجديد الشهادة")
    }

    /** Simplified (B2C) reporting — within 24 hours of issuing. */
    fun reportInvoice(
        productionToken: String, productionSecret: String,
        invoiceHash: String, uuid: String, signedXml: String
    ): ZatcaSubmitResponse {
        val (code, text) = post(
            "/invoices/reporting/single", invoiceBody(invoiceHash, uuid, signedXml),
            headers = basicAuth(productionToken, productionSecret) +
                ("Clearance-Status" to "0")
        )
        return parseSubmit(code, text)
    }

    /**
     * Standard (B2B) clearance — structure ready; the POS currently issues
     * simplified invoices only, so this is used by compliance checks' kin
     * and future B2B support.
     */
    fun clearInvoice(
        productionToken: String, productionSecret: String,
        invoiceHash: String, uuid: String, signedXml: String
    ): ZatcaSubmitResponse {
        val (code, text) = post(
            "/invoices/clearance/single", invoiceBody(invoiceHash, uuid, signedXml),
            headers = basicAuth(productionToken, productionSecret) +
                ("Clearance-Status" to "1")
        )
        return parseSubmit(code, text)
    }

    // ---------------- plumbing ----------------

    private fun invoiceBody(invoiceHash: String, uuid: String, signedXml: String): String =
        JSONObject()
            .put("invoiceHash", invoiceHash)
            .put("uuid", uuid)
            .put("invoice", encodeBase64(signedXml.toByteArray(Charsets.UTF_8)))
            .toString()

    private fun basicAuth(token: String, secret: String): Map<String, String> =
        mapOf(
            "Authorization" to "Basic " +
                encodeBase64("$token:$secret".toByteArray(Charsets.UTF_8))
        )

    private fun post(path: String, body: String, headers: Map<String, String>) =
        request("POST", path, body, headers)

    private fun request(
        method: String, path: String, body: String, headers: Map<String, String>
    ): Pair<Int, String> {
        val connection = (URL(env.baseUrl + path).openConnection() as HttpURLConnection).apply {
            requestMethod = method
            connectTimeout = 20_000
            readTimeout = 30_000
            doOutput = true
            setRequestProperty("Content-Type", "application/json")
            setRequestProperty("Accept", "application/json")
            setRequestProperty("Accept-Version", "V2")
            setRequestProperty("Accept-Language", "ar")
            headers.forEach { (k, v) -> setRequestProperty(k, v) }
        }
        try {
            connection.outputStream.use { it.write(body.toByteArray(Charsets.UTF_8)) }
            val code = connection.responseCode
            val stream = if (code in 200..299) connection.inputStream else connection.errorStream
            val text = stream?.bufferedReader(Charsets.UTF_8)?.use { it.readText() } ?: ""
            return code to text
        } catch (e: IOException) {
            throw ZatcaApiException(
                "تعذر الاتصال بهيئة الزكاة والضريبة — تأكد من الإنترنت وحاول مرة ثانية (${e.message ?: "خطأ شبكة"})"
            )
        } finally {
            connection.disconnect()
        }
    }

    private fun parseCsid(code: Int, text: String, what: String): ZatcaCsidResponse {
        val json = try {
            JSONObject(text)
        } catch (e: Exception) {
            throw ZatcaApiException("$what: رد غير مفهوم من الهيئة (HTTP $code)", code)
        }
        val errors = mutableListOf<String>()
        json.optJSONArray("errors")?.let { arr ->
            for (i in 0 until arr.length()) {
                val item = arr.opt(i)
                errors.add(
                    if (item is JSONObject) {
                        item.optString("message").ifBlank { item.toString() }
                    } else item.toString()
                )
            }
        }
        val token = json.optString("binarySecurityToken")
        val secret = json.optString("secret")
        if (code !in 200..299 || token.isBlank() || secret.isBlank()) {
            val detail = errors.joinToString("؛ ").ifBlank {
                json.optString("message").ifBlank { "HTTP $code" }
            }
            throw ZatcaApiException("$what فشل: $detail", code)
        }
        return ZatcaCsidResponse(
            requestId = json.optString("requestID").ifBlank { json.optString("requestId") },
            binarySecurityToken = token,
            secret = secret,
            dispositionMessage = json.optString("dispositionMessage"),
            errors = errors
        )
    }

    /** Visible for unit tests reproducing real ZATCA response shapes. */
    fun parseSubmit(code: Int, text: String): ZatcaSubmitResponse {
        val json = try {
            JSONObject(text)
        } catch (e: Exception) {
            // Non-JSON (gateway error page etc.) — treat as retryable server error.
            return ZatcaSubmitResponse(
                httpCode = code, status = "",
                errors = listOf(
                    ZatcaValidationMessage("HTTP-$code", "server", "رد غير مفهوم من الهيئة (HTTP $code)")
                ),
                warnings = emptyList()
            )
        }
        // org.json optString returns the literal "null" for JSON null —
        // ZATCA sends reportingStatus/clearanceStatus as null on compliance
        // responses, which used to surface as "HTTP 202 null".
        fun JSONObject.str(key: String): String =
            if (isNull(key)) "" else optString(key).takeUnless { it == "null" } ?: ""
        val validation = json.optJSONObject("validationResults")
        fun messages(key: String): List<ZatcaValidationMessage> {
            val arr: JSONArray = validation?.optJSONArray(key)
                ?: json.optJSONArray(key) ?: return emptyList()
            return (0 until arr.length()).map { i ->
                val o = arr.optJSONObject(i)
                if (o == null) ZatcaValidationMessage("", "", arr.optString(i))
                else ZatcaValidationMessage(
                    code = o.str("code"),
                    category = o.str("category"),
                    message = o.str("message")
                )
            }
        }
        // Live API spells it errorMessages; some specs wrote erroMessages.
        val errors = messages("errorMessages") + messages("erroMessages")
        // Reporting/clearance carry reportingStatus/clearanceStatus;
        // compliance checks carry only validationResults.status
        // (PASS on HTTP 200, WARNING on HTTP 202, ERROR on HTTP 400).
        val status = json.str("reportingStatus")
            .ifBlank { json.str("clearanceStatus") }
            .ifBlank { validation?.str("status") ?: "" }
        val cleared = json.str("clearedInvoice").let { b64 ->
            if (b64.isBlank()) "" else try {
                String(decodeBase64(b64), Charsets.UTF_8)
            } catch (e: Exception) {
                ""
            }
        }
        return ZatcaSubmitResponse(
            httpCode = code,
            status = status,
            errors = errors,
            warnings = messages("warningMessages"),
            clearedInvoiceXml = cleared,
            infos = messages("infoMessages")
        )
    }
}
