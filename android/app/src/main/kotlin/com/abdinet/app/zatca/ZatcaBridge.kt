package com.abdinet.app.zatca

import android.content.Context
import org.json.JSONObject
import java.math.BigInteger
import java.util.UUID

/**
 * ZATCA Phase-2 bridge for the Flutter «ديون» app, adapted from the proven
 * ramz-pos ZatcaService. The full link state (including Keystore-encrypted
 * secrets) lives ONLY in the private "zatca_secure" SharedPreferences file,
 * which is excluded from Android backup (see res/xml backup rules) and is
 * never returned to Dart / never enters the JSON backup. Dart receives only
 * non-secret status fields plus signed invoice data (uuid/icv/hash/qr/xml).
 */
data class ZatcaConfig(
    val env: String = "PRODUCTION", // SANDBOX | SIMULATION | PRODUCTION
    val enabled: Boolean = false,
    val status: String = "NOT_LINKED", // NOT_LINKED | COMPLIANCE | PRODUCTION | NEEDS_RELINK
    val orgName: String = "",
    val vatNumber: String = "",
    val crNumber: String = "",
    val street: String = "",
    val additionalStreet: String = "",
    val buildingNumber: String = "",
    val district: String = "",
    val city: String = "",
    val postalZone: String = "",
    val businessCategory: String = "",
    val deviceName: String = "",
    val branchName: String = "",
    val deviceSerial: String = "",
    val invoiceType: String = "1100",
    val privateKeyProtected: String = "",
    val complianceToken: String = "",
    val complianceSecretProtected: String = "",
    val complianceRequestId: String = "",
    val productionToken: String = "",
    val productionSecretProtected: String = "",
    val lastIcv: Long = 0,
    val lastHash: String = "",
    val chainEnv: String = "",
    val chainVatNumber: String = "",
    val lastError: String = "",
    val linkedAt: Long = 0
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("env", env); put("enabled", enabled); put("status", status)
        put("orgName", orgName); put("vatNumber", vatNumber); put("crNumber", crNumber)
        put("street", street); put("additionalStreet", additionalStreet)
        put("buildingNumber", buildingNumber); put("district", district)
        put("city", city); put("postalZone", postalZone)
        put("businessCategory", businessCategory); put("deviceName", deviceName)
        put("branchName", branchName); put("deviceSerial", deviceSerial)
        put("invoiceType", invoiceType)
        put("privateKeyProtected", privateKeyProtected)
        put("complianceToken", complianceToken)
        put("complianceSecretProtected", complianceSecretProtected)
        put("complianceRequestId", complianceRequestId)
        put("productionToken", productionToken)
        put("productionSecretProtected", productionSecretProtected)
        put("lastIcv", lastIcv); put("lastHash", lastHash)
        put("chainEnv", chainEnv); put("chainVatNumber", chainVatNumber)
        put("lastError", lastError); put("linkedAt", linkedAt)
    }

    /** Non-secret view safe for Dart UI and for the JSON backup. */
    fun publicMap(): Map<String, Any?> = mapOf(
        "env" to env, "enabled" to enabled, "status" to status,
        "orgName" to orgName, "vatNumber" to vatNumber, "crNumber" to crNumber,
        "street" to street, "additionalStreet" to additionalStreet,
        "buildingNumber" to buildingNumber, "district" to district,
        "city" to city, "postalZone" to postalZone,
        "businessCategory" to businessCategory, "deviceName" to deviceName,
        "branchName" to branchName, "deviceSerial" to deviceSerial,
        "invoiceType" to invoiceType,
        "lastIcv" to lastIcv, "lastHash" to lastHash,
        "chainEnv" to chainEnv, "chainVatNumber" to chainVatNumber,
        "lastError" to lastError, "linkedAt" to linkedAt,
        "hasSecrets" to (privateKeyProtected.isNotBlank() &&
            productionSecretProtected.isNotBlank())
    )

    companion object {
        fun fromJson(o: JSONObject): ZatcaConfig = ZatcaConfig(
            env = o.optString("env", "PRODUCTION"),
            enabled = o.optBoolean("enabled", false),
            status = o.optString("status", "NOT_LINKED"),
            orgName = o.optString("orgName"), vatNumber = o.optString("vatNumber"),
            crNumber = o.optString("crNumber"), street = o.optString("street"),
            additionalStreet = o.optString("additionalStreet"),
            buildingNumber = o.optString("buildingNumber"),
            district = o.optString("district"), city = o.optString("city"),
            postalZone = o.optString("postalZone"),
            businessCategory = o.optString("businessCategory"),
            deviceName = o.optString("deviceName"),
            branchName = o.optString("branchName"),
            deviceSerial = o.optString("deviceSerial"),
            invoiceType = o.optString("invoiceType", "1100"),
            privateKeyProtected = o.optString("privateKeyProtected"),
            complianceToken = o.optString("complianceToken"),
            complianceSecretProtected = o.optString("complianceSecretProtected"),
            complianceRequestId = o.optString("complianceRequestId"),
            productionToken = o.optString("productionToken"),
            productionSecretProtected = o.optString("productionSecretProtected"),
            lastIcv = o.optLong("lastIcv", 0), lastHash = o.optString("lastHash"),
            chainEnv = o.optString("chainEnv"),
            chainVatNumber = o.optString("chainVatNumber"),
            lastError = o.optString("lastError"), linkedAt = o.optLong("linkedAt", 0)
        )

        /** Build from a Dart form map (non-secret fields only). */
        fun fromForm(m: Map<*, *>, base: ZatcaConfig?): ZatcaConfig {
            fun s(k: String, d: String = ""): String =
                (m[k] as? String)?.trim() ?: d
            val b = base ?: ZatcaConfig()
            return b.copy(
                env = s("env", b.env).ifBlank { "PRODUCTION" },
                orgName = s("orgName"), vatNumber = s("vatNumber"),
                crNumber = s("crNumber"), street = s("street"),
                additionalStreet = s("additionalStreet"),
                buildingNumber = s("buildingNumber"), district = s("district"),
                city = s("city"), postalZone = s("postalZone"),
                businessCategory = s("businessCategory"),
                deviceName = s("deviceName"),
                branchName = s("branchName").ifBlank { s("city") }
            )
        }
    }
}

object ZatcaBridge {
    private const val FILE_NAME = "zatca_secure.json"
    private val lock = Any()

    private fun configFile(context: Context) =
        java.io.File(context.noBackupFilesDir, FILE_NAME)

    fun load(context: Context): ZatcaConfig? {
        val file = configFile(context)
        if (!file.exists()) return null
        return try {
            ZatcaConfig.fromJson(JSONObject(file.readText(Charsets.UTF_8)))
        } catch (e: Exception) {
            null
        }
    }

    private fun save(context: Context, config: ZatcaConfig) {
        val file = configFile(context)
        val tmp = java.io.File(context.noBackupFilesDir, "$FILE_NAME.tmp")
        tmp.writeText(config.toJson().toString(), Charsets.UTF_8)
        if (!tmp.renameTo(file)) {
            file.writeText(config.toJson().toString(), Charsets.UTF_8)
            tmp.delete()
        }
    }

    fun isActive(config: ZatcaConfig?): Boolean =
        config != null && config.enabled && config.status == "PRODUCTION" &&
            config.productionToken.isNotBlank() && config.privateKeyProtected.isNotBlank()

    // ---------- validation / parties (from ramz ZatcaService) ----------

    fun validateConfig(config: ZatcaConfig): List<String> {
        val errors = mutableListOf<String>()
        if (config.orgName.isBlank()) errors.add("اسم المنشأة الرسمي مطلوب")
        if (!Regex("^3[0-9]{13}3$").matches(config.vatNumber.trim())) {
            errors.add("الرقم الضريبي لازم 15 رقمًا يبدأ وينتهي بـ 3")
        }
        if (config.crNumber.isBlank()) errors.add("رقم السجل التجاري مطلوب")
        if (config.street.isBlank()) errors.add("اسم الشارع مطلوب")
        if (!Regex("^[0-9]{4}$").matches(config.buildingNumber.trim())) {
            errors.add("رقم المبنى لازم 4 أرقام (من العنوان الوطني)")
        }
        if (config.district.isBlank()) errors.add("الحي مطلوب")
        if (config.city.isBlank()) errors.add("المدينة مطلوبة")
        if (!Regex("^[0-9]{5}$").matches(config.postalZone.trim())) {
            errors.add("الرمز البريدي لازم 5 أرقام")
        }
        if (config.businessCategory.isBlank()) errors.add("نوع النشاط مطلوب (مثل: تجارة اللحوم)")
        if (config.deviceName.isBlank()) errors.add("اسم الجهاز/الوحدة مطلوب")
        if (config.orgName.toByteArray(Charsets.UTF_8).size > 255) {
            errors.add("اسم المنشأة طويل جدًا لرمز QR")
        }
        return errors
    }

    private fun sellerParty(config: ZatcaConfig): ZatcaParty = ZatcaParty(
        name = config.orgName.trim(),
        vatNumber = config.vatNumber.trim(),
        registrationId = config.crNumber.trim(),
        registrationScheme = "CRN",
        street = config.street.trim(),
        additionalStreet = config.additionalStreet.trim(),
        buildingNumber = config.buildingNumber.trim(),
        district = config.district.trim(),
        city = config.city.trim(),
        postalZone = config.postalZone.trim()
    )

    fun unitCode(unit: String): String = when (unit.trim()) {
        "كجم", "كيلو", "كيلوجرام" -> "KGM"
        "غرام", "جرام" -> "GRM"
        "لتر" -> "LTR"
        "متر" -> "MTR"
        else -> "PCE"
    }

    // ---------- ICV/PIH chain identity ----------

    data class ChainIdentity(val env: String, val vatNumber: String)

    fun hasChain(config: ZatcaConfig): Boolean =
        config.lastIcv > 0 || config.lastHash.isNotBlank()

    fun chainIdentity(config: ZatcaConfig): ChainIdentity? {
        if (!hasChain(config)) return null
        val env = config.chainEnv.ifBlank { config.env }.trim()
        val vat = config.chainVatNumber.ifBlank { config.vatNumber }.trim()
        return if (env.isBlank() || vat.isBlank()) null else ChainIdentity(env, vat)
    }

    fun shouldResetChain(config: ZatcaConfig, newEnv: String, newVatNumber: String): Boolean {
        val owner = chainIdentity(config) ?: return false
        return owner.env != newEnv.trim() || owner.vatNumber != newVatNumber.trim()
    }

    private fun loadPrivateKey(config: ZatcaConfig): BigInteger? {
        val bytes = ZatcaSecrets.unprotect(config.privateKeyProtected) ?: return null
        return try { Secp256k1.privateKeyFromBytes(bytes) } catch (e: Exception) { null }
    }

    // ---------- onboarding ----------

    /**
     * Full onboarding, resumable from a stored compliance CSID for the same
     * env+VAT. The persisted chain is only reset after the new production
     * CSID exists and the env/VAT actually changed (ramz rules).
     * Returns public config map + "warnings".
     */
    fun onboard(
        context: Context,
        form: Map<*, *>,
        otp: String,
        onStep: (String) -> Unit = {}
    ): Map<String, Any?> = synchronized(lock) {
        val persisted = load(context)
        var config = ZatcaConfig.fromForm(form, persisted).copy(
            deviceSerial = (persisted?.deviceSerial ?: "").ifBlank { newDeviceSerial() },
            lastError = ""
        )
        val errors = validateConfig(config)
        require(errors.isEmpty()) { errors.joinToString("؛ ") }
        val env = ZatcaEnv.of(config.env)
        val api = ZatcaApi(env)

        if (persisted != null) {
            config = config.copy(
                lastIcv = persisted.lastIcv, lastHash = persisted.lastHash,
                chainEnv = persisted.chainEnv, chainVatNumber = persisted.chainVatNumber
            )
        }
        val resumeCompliance = persisted != null &&
            persisted.status == "COMPLIANCE" &&
            persisted.env.trim() == config.env.trim() &&
            persisted.vatNumber.trim() == config.vatNumber.trim() &&
            persisted.complianceToken.isNotBlank() &&
            persisted.complianceSecretProtected.isNotBlank() &&
            loadPrivateKey(persisted) != null
        if (resumeCompliance && persisted != null) {
            config = config.copy(
                status = persisted.status, enabled = false,
                privateKeyProtected = persisted.privateKeyProtected,
                complianceToken = persisted.complianceToken,
                complianceSecretProtected = persisted.complianceSecretProtected,
                complianceRequestId = persisted.complianceRequestId,
                productionToken = "", productionSecretProtected = ""
            )
        }

        if (!resumeCompliance) {
            onStep("توليد مفتاح التوقيع وطلب الشهادة (CSR)…")
            require(otp.isNotBlank()) { "أدخل رمز OTP من بوابة فاتورة" }
            val privateKey = Secp256k1.generatePrivateKey()
            val csrPem = buildZatcaCsrPem(
                privateKey,
                ZatcaCsrData(
                    commonName = config.deviceName.trim(),
                    organizationName = config.orgName.trim(),
                    organizationUnit = config.branchName.trim(),
                    serialNumber = config.deviceSerial,
                    vatNumber = config.vatNumber.trim(),
                    invoiceType = config.invoiceType,
                    registeredAddress = listOf(
                        config.buildingNumber, config.street, config.district,
                        config.city, config.postalZone
                    ).filter { it.isNotBlank() }.joinToString("، "),
                    businessCategory = config.businessCategory.trim(),
                    certificateTemplate = env.certificateTemplate
                )
            )
            onStep("طلب شهادة الامتثال من الهيئة…")
            val compliance = api.requestComplianceCsid(csrPem, otp.trim())
            config = config.copy(
                status = "COMPLIANCE", enabled = false,
                privateKeyProtected = ZatcaSecrets.protect(
                    Secp256k1.privateKeyToBytes(privateKey)
                ),
                complianceToken = compliance.binarySecurityToken,
                complianceSecretProtected = ZatcaSecrets.protectText(compliance.secret),
                complianceRequestId = compliance.requestId,
                productionToken = "", productionSecretProtected = ""
            )
            save(context, config)
        }

        onStep("فحوصات الامتثال: إرسال فواتير تجريبية للهيئة…")
        val warnings = runComplianceChecks(api, config)
        if (warnings.isNotEmpty()) {
            onStep("نجحت فحوصات الامتثال مع تنبيهات: " + warnings.joinToString("؛ "))
        }

        onStep("طلب شهادة الإنتاج…")
        val complianceSecret = ZatcaSecrets.unprotectText(config.complianceSecretProtected)
            ?: error("سر شهادة الامتثال غير متاح — ابدأ الربط من جديد بـ OTP جديد")
        val production = api.requestProductionCsid(
            config.complianceToken, complianceSecret, config.complianceRequestId
        )
        parseZatcaCertificate(production.binarySecurityToken)
        val reset = shouldResetChain(config, config.env, config.vatNumber)
        config = config.copy(
            status = "PRODUCTION", enabled = true,
            productionToken = production.binarySecurityToken,
            productionSecretProtected = ZatcaSecrets.protectText(production.secret),
            linkedAt = System.currentTimeMillis(), lastError = "",
            lastIcv = if (reset) 0 else config.lastIcv,
            lastHash = if (reset) "" else config.lastHash,
            chainEnv = config.env.trim(), chainVatNumber = config.vatNumber.trim()
        )
        save(context, config)
        config.publicMap() + mapOf("warnings" to warnings)
    }

    private fun newDeviceSerial(): String = "1-Duyun|2-Android|3-${UUID.randomUUID()}"

    fun complianceSampleBuyer(sellerVatNumber: String): ZatcaParty {
        val candidates = listOf("399999999900003", "310122393500003", "300000000000003")
        val buyerVat = candidates.first { it != sellerVatNumber.trim() }
        return ZatcaParty(
            name = "عميل تجريبي", vatNumber = buyerVat,
            registrationId = "1010101010", registrationScheme = "CRN",
            street = "شارع الملك فهد", buildingNumber = "1234",
            district = "العليا", city = "الرياض", postalZone = "12345"
        )
    }

    /** Six compliance checks for invoiceType 1100; returns warning texts. */
    private fun runComplianceChecks(api: ZatcaApi, config: ZatcaConfig): List<String> {
        val warnings = mutableListOf<String>()
        val privateKey = loadPrivateKey(config)
            ?: error("مفتاح التوقيع غير متاح — ابدأ الربط من جديد بـ OTP جديد")
        val complianceSecret = ZatcaSecrets.unprotectText(config.complianceSecretProtected)
            ?: error("سر شهادة الامتثال غير متاح — ابدأ الربط من جديد بـ OTP جديد")
        val certificate = parseZatcaCertificate(config.complianceToken)
        val seller = sellerParty(config)
        val sampleBuyer = complianceSampleBuyer(seller.vatNumber)
        val kinds = mutableListOf<Pair<Boolean, Int>>()
        if (config.invoiceType.startsWith("1")) {
            kinds.addAll(listOf(false to 388, false to 381, false to 383))
        }
        if (config.invoiceType.length > 1 && config.invoiceType[1] == '1') {
            kinds.addAll(listOf(true to 388, true to 381, true to 383))
        }
        var icv = 0L
        var pih = ZatcaXml.FIRST_PREVIOUS_HASH
        val now = System.currentTimeMillis()
        for ((simplified, typeCode) in kinds) {
            icv++
            val doc = ZatcaDocument(
                simplified = simplified, typeCode = typeCode,
                id = "SAMPLE-$icv", uuid = UUID.randomUUID().toString(),
                issueMillis = now, icv = icv, previousHash = pih,
                seller = seller,
                buyer = if (simplified) null else sampleBuyer,
                lines = listOf(ZatcaLine("صنف تجريبي", 1000, "PCE", 11500)),
                discountInclusiveMinor = 0, grandTotalMinor = 11500,
                exVatMinor = 10000, vatMinor = 1500, vatBasisPoints = 1500,
                paymentMeansCode = "10",
                billingReferenceId = if (typeCode == 388) "" else "SAMPLE-1",
                instructionNote = if (typeCode == 388) "" else "تصحيح فاتورة تجريبية"
            )
            val signed = ZatcaXml.sign(doc, privateKey, certificate, signingMillis = now)
            val response = api.submitComplianceInvoice(
                config.complianceToken, complianceSecret,
                signed.invoiceHash, doc.uuid, signed.xml
            )
            if (!response.accepted) {
                val label = (if (simplified) "مبسطة" else "قياسية") + " " + when (typeCode) {
                    381 -> "إشعار دائن"; 383 -> "إشعار مدين"; else -> "فاتورة"
                }
                val detail = (response.errors + response.warnings).joinToString("؛ ") {
                    listOf(it.code, it.message).filter { s -> s.isNotBlank() }.joinToString(": ")
                }.ifBlank { "HTTP ${response.httpCode} ${response.status}" }
                error("فشل فحص الامتثال ($label): $detail")
            }
            warnings += response.warnings.map {
                listOf(it.code, it.message).filter { s -> s.isNotBlank() }.joinToString(": ")
            }
            pih = signed.invoiceHash
        }
        return warnings
    }

    // ---------- signing ----------

    /**
     * Sign a simplified invoice. Without uuid/icv/pih in [invoice] this is a
     * checkout signing at the next chain position; with them it re-signs an
     * edited last-PENDING invoice in its original slot (caller/Dart proves
     * editability; here we re-check chain identity + counter).
     */
    fun sign(context: Context, invoice: Map<*, *>): Map<String, Any?> =
        synchronized(lock) {
            val config = load(context)
            check(isActive(config)) { "الربط مع الهيئة غير مفعّل" }
            val cfg = config!!
            fun lng(k: String): Long = (invoice[k] as? Number)?.toLong() ?: 0L
            fun str(k: String): String = (invoice[k] as? String) ?: ""
            val resignUuid = str("uuid")
            val resignIcv = lng("icv")
            val resignPih = str("pih")
            val isResign = resignUuid.isNotBlank() && resignIcv > 0
            if (isResign) {
                val identity = chainIdentity(cfg)
                check(identity != null && identity.env == cfg.env.trim() &&
                    identity.vatNumber == cfg.vatNumber.trim()) {
                    "سلسلة الفواتير الحالية لا تطابق الربط الحالي"
                }
                check(cfg.lastIcv == resignIcv) {
                    "عداد سلسلة فواتير الهيئة لا يطابق هذه الفاتورة"
                }
            }
            val icv = if (isResign) resignIcv else cfg.lastIcv + 1
            val pih = if (isResign) resignPih
            else cfg.lastHash.ifBlank { ZatcaXml.FIRST_PREVIOUS_HASH }
            val uuid = if (isResign) resignUuid else UUID.randomUUID().toString()
            val issueMillis = lng("issueMillis").takeIf { it > 0 }
                ?: System.currentTimeMillis()
            val privateKey = loadPrivateKey(cfg)
                ?: error("مفتاح التوقيع غير متاح — أعد الربط مع الهيئة من الإعدادات")
            val certificate = parseZatcaCertificate(cfg.productionToken)
            val rawLines = (invoice["lines"] as? List<*>) ?: emptyList<Any>()
            val lines = rawLines.map { item ->
                val m = item as Map<*, *>
                ZatcaLine(
                    name = (m["name"] as? String) ?: "",
                    qtyMilli = (m["qtyMilli"] as? Number)?.toLong() ?: 0L,
                    unitCode = unitCode((m["unit"] as? String) ?: ""),
                    lineTotalInclusiveMinor =
                        (m["totalMinor"] as? Number)?.toLong() ?: 0L
                )
            }
            val cashMinor = lng("cashMinor")
            val cardMinor = lng("cardMinor")
            val doc = ZatcaDocument(
                simplified = true, typeCode = 388,
                id = "INV-${lng("number")}", uuid = uuid,
                issueMillis = issueMillis, icv = icv, previousHash = pih,
                seller = sellerParty(cfg),
                buyer = str("customerName").takeIf { it.isNotBlank() }
                    ?.let { ZatcaParty(name = it) },
                lines = lines,
                discountInclusiveMinor = lng("discountMinor"),
                grandTotalMinor = lng("grandTotalMinor"),
                exVatMinor = lng("exVatMinor"), vatMinor = lng("vatMinor"),
                vatBasisPoints = 1500,
                paymentMeansCode = if (cardMinor > 0 && cashMinor == 0L) "48" else "10",
                prepaidMinor = lng("prepaidMinor")
            )
            val signed = ZatcaXml.sign(doc, privateKey, certificate, signingMillis = issueMillis)
            save(context, cfg.copy(lastIcv = icv, lastHash = signed.invoiceHash))
            mapOf(
                "uuid" to uuid, "icv" to icv, "pih" to pih,
                "hash" to signed.invoiceHash, "qr" to signed.qrPayload,
                "xml" to signed.xml, "env" to cfg.env.trim(),
                "vatNumber" to cfg.vatNumber.trim()
            )
        }

    /** Rewind the chain after deleting/cancelling its last PENDING invoice. */
    fun rewindChain(context: Context, icv: Long, pih: String, env: String, vat: String): Boolean =
        synchronized(lock) {
            val cfg = load(context) ?: return false
            val identity = chainIdentity(cfg) ?: return false
            if (identity.env != env.trim() || identity.vatNumber != vat.trim()) return false
            if (cfg.lastIcv != icv) return false
            save(
                context, cfg.copy(
                    lastIcv = (icv - 1).coerceAtLeast(0),
                    lastHash = if (icv <= 1) "" else pih
                )
            )
            true
        }

    // ---------- reporting ----------

    /**
     * Report pending invoices oldest-first (Dart sorts). Invoices signed
     * under another env/VAT are excluded untouched. Network/auth/server
     * failure stops the run preserving order (ramz rules).
     */
    fun reportPending(context: Context, invoices: List<*>): Map<String, Any?> =
        synchronized(lock) {
            val config = load(context)
            if (!isActive(config)) {
                return mapOf(
                    "attempted" to 0, "accepted" to 0, "rejected" to 0,
                    "excluded" to 0, "results" to emptyList<Any>(),
                    "message" to "الربط مع الهيئة غير مفعّل"
                )
            }
            val cfg = config!!
            val secret = ZatcaSecrets.unprotectText(cfg.productionSecretProtected)
                ?: return mapOf(
                    "attempted" to 0, "accepted" to 0, "rejected" to 0,
                    "excluded" to 0, "results" to emptyList<Any>(),
                    "message" to "سر شهادة الإنتاج غير متاح — أعد الربط من الإعدادات"
                )
            val api = ZatcaApi(ZatcaEnv.of(cfg.env))
            val all = invoices.mapNotNull { it as? Map<*, *> }
            fun belongs(m: Map<*, *>): Boolean =
                ((m["env"] as? String) ?: "").trim() == cfg.env.trim() &&
                    ((m["vatNumber"] as? String) ?: "").trim() == cfg.vatNumber.trim()
            val pending = all.filter { belongs(it) }
            val excluded = all.size - pending.size
            val excludedNote = if (excluded > 0) {
                "؛ و$excluded فاتورة معلّقة من بيئة/رقم ضريبي مختلف لم تُرسل " +
                    "بالشهادة الحالية وبقيت بانتظار المتابعة"
            } else ""
            val results = mutableListOf<Map<String, Any?>>()
            var accepted = 0
            var rejected = 0
            var stopMessage: String? = null
            for (invoice in pending) {
                val id = (invoice["id"] as? String) ?: ""
                val now = System.currentTimeMillis()
                try {
                    val response = api.reportInvoice(
                        cfg.productionToken, secret,
                        (invoice["hash"] as? String) ?: "",
                        (invoice["uuid"] as? String) ?: "",
                        (invoice["xml"] as? String) ?: ""
                    )
                    when {
                        response.accepted -> {
                            accepted++
                            val warnings = (response.warnings + response.infos)
                                .joinToString("؛ ") {
                                    listOf(it.code, it.message)
                                        .filter { s -> s.isNotBlank() }.joinToString(": ")
                                }
                            results.add(mapOf(
                                "id" to id, "status" to "ACCEPTED",
                                "error" to if (warnings.isBlank()) ""
                                else "تنبيهات الهيئة: $warnings",
                                "attemptAt" to now, "sentAt" to now
                            ))
                        }
                        response.httpCode == 401 || response.httpCode == 403 -> {
                            results.add(mapOf(
                                "id" to id, "status" to "PENDING",
                                "error" to "رفضت الهيئة بيانات الشهادة (HTTP ${response.httpCode}) — قد تحتاج تجديد الشهادة أو إعادة الربط",
                                "attemptAt" to now, "sentAt" to 0L
                            ))
                            stopMessage = "الهيئة رفضت بيانات الشهادة — راجع إعدادات الربط"
                            break
                        }
                        response.httpCode >= 500 || response.status.isBlank() -> {
                            results.add(mapOf(
                                "id" to id, "status" to "PENDING",
                                "error" to "تعذر الإرسال مؤقتًا (HTTP ${response.httpCode}) — سيُعاد تلقائيًا",
                                "attemptAt" to now, "sentAt" to 0L
                            ))
                            stopMessage = "تعذر الاتصال بالهيئة مؤقتًا — الفواتير محفوظة وستُرسل لاحقًا"
                            break
                        }
                        else -> {
                            rejected++
                            val detail = response.errors.joinToString("؛ ") {
                                listOf(it.code, it.message)
                                    .filter { s -> s.isNotBlank() }.joinToString(": ")
                            }.ifBlank { "HTTP ${response.httpCode} ${response.status}" }
                            results.add(mapOf(
                                "id" to id, "status" to "REJECTED",
                                "error" to "رفضتها الهيئة: $detail",
                                "attemptAt" to now, "sentAt" to 0L
                            ))
                        }
                    }
                } catch (e: ZatcaApiException) {
                    results.add(mapOf(
                        "id" to id, "status" to "PENDING",
                        "error" to (e.message ?: "تعذر الاتصال بالهيئة"),
                        "attemptAt" to now, "sentAt" to 0L
                    ))
                    stopMessage = "لا اتصال بالهيئة الآن — الفواتير محفوظة وستُرسل عند عودة النت"
                    break
                }
            }
            val message = (stopMessage ?: when {
                pending.isEmpty() && excluded > 0 ->
                    "لا فواتير معلّقة للربط الحالي"
                pending.isEmpty() -> "لا فواتير بانتظار الإرسال للهيئة"
                rejected > 0 -> "أُرسلت $accepted فاتورة، ورُفضت $rejected — راجع تفاصيلها"
                else -> "أُرسلت $accepted فاتورة للهيئة بنجاح ✅"
            }) + excludedNote
            mapOf(
                "attempted" to results.size, "accepted" to accepted,
                "rejected" to rejected, "excluded" to excluded,
                "results" to results, "message" to message
            )
        }

    // ---------- misc ----------

    fun setEnabled(context: Context, enabled: Boolean): Map<String, Any?>? =
        synchronized(lock) {
            val cfg = load(context) ?: return null
            val updated = cfg.copy(enabled = enabled)
            save(context, updated)
            updated.publicMap()
        }

    /**
     * Restore non-secret config from a JSON backup: secrets are wiped and a
     * previously linked config becomes NEEDS_RELINK, while the ICV/PIH chain
     * counters survive so re-onboarding continues the same chain.
     */
    fun restoreConfig(context: Context, m: Map<*, *>): Map<String, Any?> =
        synchronized(lock) {
            fun s(k: String): String = (m[k] as? String) ?: ""
            fun l(k: String): Long = (m[k] as? Number)?.toLong() ?: 0L
            val wasLinked = s("status") == "PRODUCTION" || s("status") == "COMPLIANCE" ||
                l("lastIcv") > 0
            val cfg = ZatcaConfig(
                env = s("env").ifBlank { "PRODUCTION" },
                enabled = false,
                status = if (wasLinked) "NEEDS_RELINK" else "NOT_LINKED",
                orgName = s("orgName"), vatNumber = s("vatNumber"),
                crNumber = s("crNumber"), street = s("street"),
                additionalStreet = s("additionalStreet"),
                buildingNumber = s("buildingNumber"), district = s("district"),
                city = s("city"), postalZone = s("postalZone"),
                businessCategory = s("businessCategory"),
                deviceName = s("deviceName"), branchName = s("branchName"),
                deviceSerial = s("deviceSerial"),
                invoiceType = s("invoiceType").ifBlank { "1100" },
                lastIcv = l("lastIcv"), lastHash = s("lastHash"),
                chainEnv = s("chainEnv"), chainVatNumber = s("chainVatNumber"),
                linkedAt = l("linkedAt")
            )
            save(context, cfg)
            cfg.publicMap()
        }
}
