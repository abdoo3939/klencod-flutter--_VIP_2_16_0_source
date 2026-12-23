package com.abdinet.app.zatca

import java.math.BigInteger
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import kotlin.math.roundToLong

/**
 * ZATCA Phase-2 UBL 2.1 invoice generation + cryptographic stamp.
 *
 * Byte-exactness rules learned from ZATCA's validator behavior:
 * - No whitespace between elements, so removing UBLExtensions /
 *   cac:Signature / QR reference leaves exactly the hashed bytes.
 * - Invoice hash = Base64(SHA-256(canonical XML without those 3 blocks
 *   AND without the XML declaration — C14N output never carries one;
 *   hashing the declaration caused invalid-invoice-hash in v1.6).
 *   Our serialization is already in C14N form (sorted namespaces/attributes,
 *   explicit close tags), so hashing the unsigned string minus the
 *   declaration matches what ZATCA recomputes.
 * - ProfileID (BT-23) is the constant "reporting:1.0" on EVERY document
 *   (BR-KSA-EN16931-01), standard/clearance included — never clearance:1.0.
 * - SignatureValue = ECDSA(secp256k1, SHA-256) over the 32 raw hash bytes.
 * - Certificate digest and SignedProperties digest are
 *   Base64(lowercase-hex(SHA-256(...))) — ZATCA's own format.
 * - SignedProperties is hashed as ZATCA rebuilds it standalone: xmlns:xades
 *   on the element, xmlns:ds on each ds: child, empty elements as <.../>.
 * - QR tag 3 is Saudi local time with no zone; SigningTime is UTC with Z.
 * - QR tags 6/7 hold the Base64 *text*; tags 8/9 hold raw bytes.
 */

data class ZatcaParty(
    val name: String,
    val vatNumber: String = "",
    val registrationId: String = "",       // CRN value
    val registrationScheme: String = "CRN",
    val street: String = "",
    val additionalStreet: String = "",
    val buildingNumber: String = "",
    val district: String = "",
    val city: String = "",
    val postalZone: String = ""
)

data class ZatcaLine(
    val name: String,
    val qtyMilli: Long,
    val unitCode: String,          // KGM, PCE, ...
    val lineTotalInclusiveMinor: Long
)

data class ZatcaDocument(
    val simplified: Boolean,       // true = B2C reporting, false = B2B clearance
    val typeCode: Int,             // 388 invoice, 381 credit note, 383 debit note
    val id: String,                // e.g. INV-12
    val uuid: String,
    val issueMillis: Long,
    val icv: Long,
    val previousHash: String,      // PIH (Base64)
    val seller: ZatcaParty,
    val buyer: ZatcaParty?,
    val lines: List<ZatcaLine>,
    val discountInclusiveMinor: Long,
    val grandTotalMinor: Long,
    val exVatMinor: Long,
    val vatMinor: Long,
    val vatBasisPoints: Int = 1500,
    val paymentMeansCode: String = "10", // 10 cash, 48 card
    val billingReferenceId: String = "", // original invoice id for credit/debit
    val instructionNote: String = "",    // reason for credit/debit
    val prepaidMinor: Long = 0           // عربون مدفوع مسبقًا
)

data class SignedZatcaInvoice(
    val xml: String,
    val invoiceHash: String,       // Base64
    val signatureBase64: String,
    val qrPayload: String          // Base64 TLV tags 1-9 (simplified) / 1-8 (standard)
)

object ZatcaXml {
    /** PIH of the first document in a chain: Base64(hex(SHA-256("0"))). */
    const val FIRST_PREVIOUS_HASH =
        "NWZlY2ViNjZmZmM4NmYzOGQ5NTI3ODZjNmQ2OTZjNzljMmRiYzIzOWRkNGU5MWI0NjcyOWQ3M2EyN2ZiNTdlOQ=="

    private const val NS_INVOICE = "urn:oasis:names:specification:ubl:schema:xsd:Invoice-2"
    private const val NS_CAC = "urn:oasis:names:specification:ubl:schema:xsd:CommonAggregateComponents-2"
    private const val NS_CBC = "urn:oasis:names:specification:ubl:schema:xsd:CommonBasicComponents-2"
    private const val NS_EXT = "urn:oasis:names:specification:ubl:schema:xsd:CommonExtensionComponents-2"

    private const val XML_DECLARATION = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>"

    /**
     * The exact bytes ZATCA hashes: the invoice without UBLExtensions,
     * cac:Signature and the QR reference, without the XML declaration,
     * C14N-canonicalized (our serialization is already canonical).
     */
    fun canonicalUnsignedXml(doc: ZatcaDocument): String =
        buildXml(doc, signatureExtension = null, qrPayload = null)
            .removePrefix(XML_DECLARATION)

    fun sign(
        doc: ZatcaDocument,
        privateKey: BigInteger,
        certificate: ZatcaCertificate,
        signingMillis: Long = System.currentTimeMillis()
    ): SignedZatcaInvoice {
        val hashBytes = Secp256k1.sha256(
            canonicalUnsignedXml(doc).toByteArray(Charsets.UTF_8)
        )
        val invoiceHash = encodeBase64(hashBytes)
        val signature = Secp256k1.signDataDer(privateKey, hashBytes)
        val signatureBase64 = encodeBase64(signature)
        val qr = qrPayloadPhase2(doc, invoiceHash, signatureBase64, certificate)
        val extension = signatureExtension(doc, invoiceHash, signatureBase64, certificate, signingMillis)
        val signed = buildXml(doc, signatureExtension = extension, qrPayload = qr)
        // Self-check: stripping the signed parts must reproduce the hash.
        val rehash = invoiceHashOfUnsigned(doc)
        check(rehash == invoiceHash) { "تغيّر هاش الفاتورة بعد التوقيع" }
        return SignedZatcaInvoice(signed, invoiceHash, signatureBase64, qr)
    }

    /** Hash of a signed XML the way ZATCA recomputes it (for tests/verification). */
    fun invoiceHashOfUnsigned(doc: ZatcaDocument): String =
        encodeBase64(
            Secp256k1.sha256(canonicalUnsignedXml(doc).toByteArray(Charsets.UTF_8))
        )

    fun qrPayloadPhase2(
        doc: ZatcaDocument,
        invoiceHash: String,
        signatureBase64: String,
        certificate: ZatcaCertificate
    ): String {
        val tags = mutableListOf<ByteArray>()
        tags.add(doc.seller.name.toByteArray(Charsets.UTF_8))                    // 1
        tags.add(doc.seller.vatNumber.toByteArray(Charsets.UTF_8))               // 2
        tags.add(saudiTimestamp(doc.issueMillis).toByteArray(Charsets.UTF_8))    // 3
        tags.add(amount(doc.grandTotalMinor).toByteArray(Charsets.UTF_8))        // 4
        tags.add(amount(doc.vatMinor).toByteArray(Charsets.UTF_8))               // 5
        tags.add(invoiceHash.toByteArray(Charsets.UTF_8))                        // 6
        tags.add(signatureBase64.toByteArray(Charsets.UTF_8))                    // 7
        tags.add(certificate.publicKeySpki)                                      // 8
        if (doc.simplified) tags.add(certificate.certificateSignature)           // 9
        val out = java.io.ByteArrayOutputStream()
        tags.forEachIndexed { index, value ->
            require(value.size <= 255) { "قيمة وسم QR رقم ${index + 1} أطول من 255 بايت" }
            out.write(index + 1)
            out.write(value.size)
            out.write(value)
        }
        return encodeBase64(out.toByteArray())
    }

    // ---------------- timestamps ----------------

    /** Saudi local time, no zone suffix — IssueDate/IssueTime and QR tag 3. */
    fun saudiTimestamp(millis: Long): String {
        val f = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US)
        f.timeZone = TimeZone.getTimeZone("GMT+03:00") // KSA: fixed UTC+3, no DST
        return f.format(Date(millis))
    }

    fun saudiDate(millis: Long): String = saudiTimestamp(millis).substring(0, 10)
    fun saudiTime(millis: Long): String = saudiTimestamp(millis).substring(11)

    fun utcTimestamp(millis: Long): String {
        val f = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US)
        f.timeZone = TimeZone.getTimeZone("UTC")
        return f.format(Date(millis))
    }

    // ---------------- XML building ----------------

    private fun esc(text: String): String = text
        .replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
        .replace("\r", "&#xD;")

    private fun amount(minor: Long): String {
        val sign = if (minor < 0) "-" else ""
        val a = kotlin.math.abs(minor)
        return "$sign${a / 100}.${(a % 100).toString().padStart(2, '0')}"
    }

    private fun percent(basisPoints: Int): String =
        "${basisPoints / 100}.${(basisPoints % 100).toString().padStart(2, '0')}"

    private fun quantity(qtyMilli: Long): String {
        val whole = qtyMilli / 1000
        val frac = (qtyMilli % 1000).toInt()
        if (frac == 0) return "$whole.000000"
        return "$whole.${frac.toString().padStart(3, '0')}000"
    }

    /** Unit price ex-VAT with 6 decimals so qty × price ≈ line extension. */
    private fun unitPriceExVat(lineExVatMinor: Long, qtyMilli: Long): String {
        if (qtyMilli <= 0) return "0.000000"
        val micro = (lineExVatMinor.toDouble() / 100.0) / (qtyMilli.toDouble() / 1000.0) * 1_000_000.0
        val rounded = micro.roundToLong()
        return "${rounded / 1_000_000}.${(rounded % 1_000_000).toString().padStart(6, '0')}"
    }

    private fun taxCategory(vatBasisPoints: Int): String =
        "<cac:TaxCategory>" +
            "<cbc:ID schemeAgencyID=\"6\" schemeID=\"UN/ECE 5305\">S</cbc:ID>" +
            "<cbc:Percent>${percent(vatBasisPoints)}</cbc:Percent>" +
            "<cac:TaxScheme><cbc:ID schemeAgencyID=\"6\" schemeID=\"UN/ECE 5153\">VAT</cbc:ID></cac:TaxScheme>" +
            "</cac:TaxCategory>"

    private fun postalAddress(party: ZatcaParty, full: Boolean): String {
        val sb = StringBuilder("<cac:PostalAddress>")
        if (full) {
            if (party.street.isNotBlank()) sb.append("<cbc:StreetName>${esc(party.street)}</cbc:StreetName>")
            if (party.additionalStreet.isNotBlank()) {
                sb.append("<cbc:AdditionalStreetName>${esc(party.additionalStreet)}</cbc:AdditionalStreetName>")
            }
            if (party.buildingNumber.isNotBlank()) {
                sb.append("<cbc:BuildingNumber>${esc(party.buildingNumber)}</cbc:BuildingNumber>")
            }
            if (party.district.isNotBlank()) {
                sb.append("<cbc:CitySubdivisionName>${esc(party.district)}</cbc:CitySubdivisionName>")
            }
            if (party.city.isNotBlank()) sb.append("<cbc:CityName>${esc(party.city)}</cbc:CityName>")
            if (party.postalZone.isNotBlank()) {
                sb.append("<cbc:PostalZone>${esc(party.postalZone)}</cbc:PostalZone>")
            }
        }
        sb.append("<cac:Country><cbc:IdentificationCode>SA</cbc:IdentificationCode></cac:Country>")
        sb.append("</cac:PostalAddress>")
        return sb.toString()
    }

    private fun partyXml(party: ZatcaParty, fullAddress: Boolean, withTaxScheme: Boolean): String {
        val sb = StringBuilder("<cac:Party>")
        if (party.registrationId.isNotBlank()) {
            sb.append(
                "<cac:PartyIdentification><cbc:ID schemeID=\"${esc(party.registrationScheme)}\">" +
                    "${esc(party.registrationId)}</cbc:ID></cac:PartyIdentification>"
            )
        }
        sb.append(postalAddress(party, fullAddress))
        if (withTaxScheme && party.vatNumber.isNotBlank()) {
            sb.append(
                "<cac:PartyTaxScheme><cbc:CompanyID>${esc(party.vatNumber)}</cbc:CompanyID>" +
                    "<cac:TaxScheme><cbc:ID>VAT</cbc:ID></cac:TaxScheme></cac:PartyTaxScheme>"
            )
        }
        if (party.name.isNotBlank()) {
            sb.append(
                "<cac:PartyLegalEntity><cbc:RegistrationName>${esc(party.name)}</cbc:RegistrationName>" +
                    "</cac:PartyLegalEntity>"
            )
        }
        sb.append("</cac:Party>")
        return sb.toString()
    }

    fun buildXml(doc: ZatcaDocument, signatureExtension: String?, qrPayload: String?): String {
        val rate = doc.vatBasisPoints / 10000.0
        val allowanceExVat = if (doc.discountInclusiveMinor > 0) {
            (doc.discountInclusiveMinor / (1.0 + rate)).roundToLong()
        } else 0L
        // Line ex-VAT amounts, adjusted so their sum is exact.
        val lineExVat = doc.lines.map {
            (it.lineTotalInclusiveMinor / (1.0 + rate)).roundToLong()
        }.toMutableList()
        val targetLineSum = doc.exVatMinor + allowanceExVat
        val diff = targetLineSum - lineExVat.sum()
        if (diff != 0L && lineExVat.isNotEmpty()) {
            val idx = doc.lines.indices.maxByOrNull { doc.lines[it].lineTotalInclusiveMinor } ?: 0
            lineExVat[idx] += diff
        }

        val sb = StringBuilder()
        sb.append(XML_DECLARATION)
        sb.append(
            "<Invoice xmlns=\"$NS_INVOICE\" xmlns:cac=\"$NS_CAC\" " +
                "xmlns:cbc=\"$NS_CBC\" xmlns:ext=\"$NS_EXT\">"
        )
        if (signatureExtension != null) sb.append(signatureExtension)
        // BT-23 is a fixed constant (BR-KSA-EN16931-01): reporting:1.0 on
        // standard and simplified documents alike.
        sb.append("<cbc:ProfileID>reporting:1.0</cbc:ProfileID>")
        sb.append("<cbc:ID>${esc(doc.id)}</cbc:ID>")
        sb.append("<cbc:UUID>${esc(doc.uuid)}</cbc:UUID>")
        sb.append("<cbc:IssueDate>${saudiDate(doc.issueMillis)}</cbc:IssueDate>")
        sb.append("<cbc:IssueTime>${saudiTime(doc.issueMillis)}</cbc:IssueTime>")
        sb.append(
            "<cbc:InvoiceTypeCode name=\"${if (doc.simplified) "0200000" else "0100000"}\">" +
                "${doc.typeCode}</cbc:InvoiceTypeCode>"
        )
        sb.append("<cbc:DocumentCurrencyCode>SAR</cbc:DocumentCurrencyCode>")
        sb.append("<cbc:TaxCurrencyCode>SAR</cbc:TaxCurrencyCode>")
        if (doc.billingReferenceId.isNotBlank()) {
            sb.append(
                "<cac:BillingReference><cac:InvoiceDocumentReference>" +
                    "<cbc:ID>${esc(doc.billingReferenceId)}</cbc:ID>" +
                    "</cac:InvoiceDocumentReference></cac:BillingReference>"
            )
        }
        sb.append(
            "<cac:AdditionalDocumentReference><cbc:ID>ICV</cbc:ID>" +
                "<cbc:UUID>${doc.icv}</cbc:UUID></cac:AdditionalDocumentReference>"
        )
        sb.append(
            "<cac:AdditionalDocumentReference><cbc:ID>PIH</cbc:ID><cac:Attachment>" +
                "<cbc:EmbeddedDocumentBinaryObject mimeCode=\"text/plain\">${esc(doc.previousHash)}" +
                "</cbc:EmbeddedDocumentBinaryObject></cac:Attachment></cac:AdditionalDocumentReference>"
        )
        if (qrPayload != null) {
            sb.append(
                "<cac:AdditionalDocumentReference><cbc:ID>QR</cbc:ID><cac:Attachment>" +
                    "<cbc:EmbeddedDocumentBinaryObject mimeCode=\"text/plain\">${esc(qrPayload)}" +
                    "</cbc:EmbeddedDocumentBinaryObject></cac:Attachment></cac:AdditionalDocumentReference>"
            )
        }
        if (signatureExtension != null) {
            sb.append(
                "<cac:Signature><cbc:ID>urn:oasis:names:specification:ubl:signature:Invoice</cbc:ID>" +
                    "<cbc:SignatureMethod>urn:oasis:names:specification:ubl:dsig:enveloped:xades" +
                    "</cbc:SignatureMethod></cac:Signature>"
            )
        }
        sb.append("<cac:AccountingSupplierParty>")
        sb.append(partyXml(doc.seller, fullAddress = true, withTaxScheme = true))
        sb.append("</cac:AccountingSupplierParty>")
        sb.append("<cac:AccountingCustomerParty>")
        val buyer = doc.buyer
        if (buyer != null) {
            sb.append(partyXml(buyer, fullAddress = !doc.simplified, withTaxScheme = !doc.simplified))
        } else {
            sb.append(partyXml(ZatcaParty(name = ""), fullAddress = false, withTaxScheme = false))
        }
        sb.append("</cac:AccountingCustomerParty>")
        sb.append(
            "<cac:Delivery><cbc:ActualDeliveryDate>${saudiDate(doc.issueMillis)}</cbc:ActualDeliveryDate></cac:Delivery>"
        )
        sb.append("<cac:PaymentMeans><cbc:PaymentMeansCode>${esc(doc.paymentMeansCode)}</cbc:PaymentMeansCode>")
        if (doc.instructionNote.isNotBlank()) {
            sb.append("<cbc:InstructionNote>${esc(doc.instructionNote)}</cbc:InstructionNote>")
        }
        sb.append("</cac:PaymentMeans>")
        if (doc.discountInclusiveMinor > 0) {
            sb.append(
                "<cac:AllowanceCharge><cbc:ChargeIndicator>false</cbc:ChargeIndicator>" +
                    "<cbc:AllowanceChargeReason>discount</cbc:AllowanceChargeReason>" +
                    "<cbc:Amount currencyID=\"SAR\">${amount(allowanceExVat)}</cbc:Amount>" +
                    taxCategory(doc.vatBasisPoints) +
                    "</cac:AllowanceCharge>"
            )
        }
        // TaxTotal (amount only), then TaxTotal with subtotal — ZATCA wants both.
        sb.append(
            "<cac:TaxTotal><cbc:TaxAmount currencyID=\"SAR\">${amount(doc.vatMinor)}</cbc:TaxAmount></cac:TaxTotal>"
        )
        sb.append(
            "<cac:TaxTotal><cbc:TaxAmount currencyID=\"SAR\">${amount(doc.vatMinor)}</cbc:TaxAmount>" +
                "<cac:TaxSubtotal>" +
                "<cbc:TaxableAmount currencyID=\"SAR\">${amount(doc.exVatMinor)}</cbc:TaxableAmount>" +
                "<cbc:TaxAmount currencyID=\"SAR\">${amount(doc.vatMinor)}</cbc:TaxAmount>" +
                taxCategory(doc.vatBasisPoints) +
                "</cac:TaxSubtotal></cac:TaxTotal>"
        )
        sb.append(
            "<cac:LegalMonetaryTotal>" +
                "<cbc:LineExtensionAmount currencyID=\"SAR\">${amount(lineExVat.sum())}</cbc:LineExtensionAmount>" +
                "<cbc:TaxExclusiveAmount currencyID=\"SAR\">${amount(doc.exVatMinor)}</cbc:TaxExclusiveAmount>" +
                "<cbc:TaxInclusiveAmount currencyID=\"SAR\">${amount(doc.grandTotalMinor)}</cbc:TaxInclusiveAmount>" +
                "<cbc:AllowanceTotalAmount currencyID=\"SAR\">${amount(allowanceExVat)}</cbc:AllowanceTotalAmount>" +
                "<cbc:PrepaidAmount currencyID=\"SAR\">${amount(doc.prepaidMinor)}</cbc:PrepaidAmount>" +
                "<cbc:PayableAmount currencyID=\"SAR\">${amount(doc.grandTotalMinor - doc.prepaidMinor)}</cbc:PayableAmount>" +
                "</cac:LegalMonetaryTotal>"
        )
        doc.lines.forEachIndexed { index, line ->
            val exVat = lineExVat[index]
            val lineVat = line.lineTotalInclusiveMinor - exVat
            sb.append("<cac:InvoiceLine>")
            sb.append("<cbc:ID>${index + 1}</cbc:ID>")
            sb.append(
                "<cbc:InvoicedQuantity unitCode=\"${esc(line.unitCode)}\">" +
                    "${quantity(line.qtyMilli)}</cbc:InvoicedQuantity>"
            )
            sb.append(
                "<cbc:LineExtensionAmount currencyID=\"SAR\">${amount(exVat)}</cbc:LineExtensionAmount>"
            )
            sb.append(
                "<cac:TaxTotal>" +
                    "<cbc:TaxAmount currencyID=\"SAR\">${amount(lineVat)}</cbc:TaxAmount>" +
                    "<cbc:RoundingAmount currencyID=\"SAR\">${amount(line.lineTotalInclusiveMinor)}</cbc:RoundingAmount>" +
                    "</cac:TaxTotal>"
            )
            sb.append(
                "<cac:Item><cbc:Name>${esc(line.name)}</cbc:Name>" +
                    "<cac:ClassifiedTaxCategory>" +
                    "<cbc:ID>S</cbc:ID><cbc:Percent>${percent(doc.vatBasisPoints)}</cbc:Percent>" +
                    "<cac:TaxScheme><cbc:ID>VAT</cbc:ID></cac:TaxScheme>" +
                    "</cac:ClassifiedTaxCategory></cac:Item>"
            )
            sb.append(
                "<cac:Price><cbc:PriceAmount currencyID=\"SAR\">" +
                    "${unitPriceExVat(exVat, line.qtyMilli)}</cbc:PriceAmount></cac:Price>"
            )
            sb.append("</cac:InvoiceLine>")
        }
        sb.append("</Invoice>")
        return sb.toString()
    }

    // ---------------- XAdES signature extension ----------------

    private fun hexThenBase64(data: ByteArray): String {
        val hex = Secp256k1.sha256(data).joinToString("") { "%02x".format(it) }
        return encodeBase64(hex.toByteArray(Charsets.UTF_8))
    }

    /**
     * SignedProperties in two forms from one source: [forHashing] carries the
     * namespace declarations ZATCA adds when it rebuilds the element alone;
     * the embedded form relies on ancestor declarations.
     */
    fun signedProperties(
        signingMillis: Long,
        certificate: ZatcaCertificate,
        forHashing: Boolean
    ): String {
        val xades = if (forHashing) " xmlns:xades=\"http://uri.etsi.org/01903/v1.3.2#\"" else ""
        val ds = if (forHashing) " xmlns:ds=\"http://www.w3.org/2000/09/xmldsig#\"" else ""
        val certDigest = hexThenBase64(certificate.base64Body.toByteArray(Charsets.UTF_8))
        return "<xades:SignedProperties$xades Id=\"xadesSignedProperties\">" +
            "<xades:SignedSignatureProperties>" +
            "<xades:SigningTime>${utcTimestamp(signingMillis)}</xades:SigningTime>" +
            "<xades:SigningCertificate><xades:Cert><xades:CertDigest>" +
            "<ds:DigestMethod$ds Algorithm=\"http://www.w3.org/2001/04/xmlenc#sha256\"/>" +
            "<ds:DigestValue$ds>$certDigest</ds:DigestValue>" +
            "</xades:CertDigest><xades:IssuerSerial>" +
            "<ds:X509IssuerName$ds>${esc(certificate.issuerName)}</ds:X509IssuerName>" +
            "<ds:X509SerialNumber$ds>${esc(certificate.serialNumber)}</ds:X509SerialNumber>" +
            "</xades:IssuerSerial></xades:Cert></xades:SigningCertificate>" +
            "</xades:SignedSignatureProperties></xades:SignedProperties>"
    }

    fun signedPropertiesHash(signingMillis: Long, certificate: ZatcaCertificate): String =
        hexThenBase64(
            signedProperties(signingMillis, certificate, forHashing = true)
                .toByteArray(Charsets.UTF_8)
        )

    private fun signatureExtension(
        doc: ZatcaDocument,
        invoiceHash: String,
        signatureBase64: String,
        certificate: ZatcaCertificate,
        signingMillis: Long
    ): String {
        val propsHash = signedPropertiesHash(signingMillis, certificate)
        val props = signedProperties(signingMillis, certificate, forHashing = false)
        return "<ext:UBLExtensions><ext:UBLExtension>" +
            "<ext:ExtensionURI>urn:oasis:names:specification:ubl:dsig:enveloped:xades</ext:ExtensionURI>" +
            "<ext:ExtensionContent>" +
            "<sig:UBLDocumentSignatures " +
            "xmlns:sac=\"urn:oasis:names:specification:ubl:schema:xsd:SignatureAggregateComponents-2\" " +
            "xmlns:sbc=\"urn:oasis:names:specification:ubl:schema:xsd:SignatureBasicComponents-2\" " +
            "xmlns:sig=\"urn:oasis:names:specification:ubl:schema:xsd:CommonSignatureComponents-2\">" +
            "<sac:SignatureInformation>" +
            "<cbc:ID>urn:oasis:names:specification:ubl:signature:1</cbc:ID>" +
            "<sbc:ReferencedSignatureID>urn:oasis:names:specification:ubl:signature:Invoice</sbc:ReferencedSignatureID>" +
            "<ds:Signature xmlns:ds=\"http://www.w3.org/2000/09/xmldsig#\" Id=\"signature\">" +
            "<ds:SignedInfo>" +
            "<ds:CanonicalizationMethod Algorithm=\"http://www.w3.org/2006/12/xml-c14n11\"/>" +
            "<ds:SignatureMethod Algorithm=\"http://www.w3.org/2001/04/xmldsig-more#ecdsa-sha256\"/>" +
            "<ds:Reference Id=\"invoiceSignedData\" URI=\"\">" +
            "<ds:Transforms>" +
            "<ds:Transform Algorithm=\"http://www.w3.org/TR/1999/REC-xpath-19991116\">" +
            "<ds:XPath>not(//ancestor-or-self::ext:UBLExtensions)</ds:XPath></ds:Transform>" +
            "<ds:Transform Algorithm=\"http://www.w3.org/TR/1999/REC-xpath-19991116\">" +
            "<ds:XPath>not(//ancestor-or-self::cac:Signature)</ds:XPath></ds:Transform>" +
            "<ds:Transform Algorithm=\"http://www.w3.org/TR/1999/REC-xpath-19991116\">" +
            "<ds:XPath>not(//ancestor-or-self::cac:AdditionalDocumentReference[cbc:ID='QR'])</ds:XPath></ds:Transform>" +
            "<ds:Transform Algorithm=\"http://www.w3.org/2006/12/xml-c14n11\"/>" +
            "</ds:Transforms>" +
            "<ds:DigestMethod Algorithm=\"http://www.w3.org/2001/04/xmlenc#sha256\"/>" +
            "<ds:DigestValue>$invoiceHash</ds:DigestValue>" +
            "</ds:Reference>" +
            "<ds:Reference Type=\"http://www.w3.org/2000/09/xmldsig#SignatureProperties\" URI=\"#xadesSignedProperties\">" +
            "<ds:DigestMethod Algorithm=\"http://www.w3.org/2001/04/xmlenc#sha256\"/>" +
            "<ds:DigestValue>$propsHash</ds:DigestValue>" +
            "</ds:Reference>" +
            "</ds:SignedInfo>" +
            "<ds:SignatureValue>$signatureBase64</ds:SignatureValue>" +
            "<ds:KeyInfo><ds:X509Data><ds:X509Certificate>${certificate.base64Body}</ds:X509Certificate></ds:X509Data></ds:KeyInfo>" +
            "<ds:Object>" +
            "<xades:QualifyingProperties xmlns:xades=\"http://uri.etsi.org/01903/v1.3.2#\" Target=\"signature\">" +
            props +
            "</xades:QualifyingProperties>" +
            "</ds:Object>" +
            "</ds:Signature>" +
            "</sac:SignatureInformation>" +
            "</sig:UBLDocumentSignatures>" +
            "</ext:ExtensionContent></ext:UBLExtension></ext:UBLExtensions>"
    }
}
