package com.abdinet.app.zatca

import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Encrypts ZATCA secrets at rest (private key, CSID secrets) with an
 * AES-256-GCM key held in the Android Keystore (available since API 23,
 * so the SUNMI V2 on Android 7.1.1/API 25 is covered). The Keystore key
 * never leaves the device and is not part of any backup — which is why
 * restoring a backup on a new device requires a fresh OTP onboarding.
 *
 * If the Keystore is unavailable for any reason we fall back to storing
 * the value Base64-encoded in the app's private database (still inside
 * the app sandbox, but not encrypted) and prefix it so we can tell.
 * Callers must not put these values in the JSON backup either way.
 */
object ZatcaSecrets {
    private const val KEY_ALIAS = "duyun-zatca-aes"
    private const val PREFIX_ENCRYPTED = "enc1:"
    private const val PREFIX_PLAIN = "plain1:"

    fun protect(plain: ByteArray): String {
        return try {
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE, keystoreKey())
            val iv = cipher.iv
            val ciphertext = cipher.doFinal(plain)
            PREFIX_ENCRYPTED + encodeBase64(iv) + ":" + encodeBase64(ciphertext)
        } catch (e: Throwable) {
            PREFIX_PLAIN + encodeBase64(plain)
        }
    }

    fun unprotect(stored: String): ByteArray? {
        if (stored.isBlank()) return null
        return try {
            when {
                stored.startsWith(PREFIX_ENCRYPTED) -> {
                    val parts = stored.removePrefix(PREFIX_ENCRYPTED).split(":")
                    if (parts.size != 2) return null
                    val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                    cipher.init(
                        Cipher.DECRYPT_MODE, keystoreKey(),
                        GCMParameterSpec(128, decodeBase64(parts[0]))
                    )
                    cipher.doFinal(decodeBase64(parts[1]))
                }
                stored.startsWith(PREFIX_PLAIN) ->
                    decodeBase64(stored.removePrefix(PREFIX_PLAIN))
                else -> null
            }
        } catch (e: Throwable) {
            null
        }
    }

    fun protectText(plain: String): String = protect(plain.toByteArray(Charsets.UTF_8))

    fun unprotectText(stored: String): String? =
        unprotect(stored)?.let { String(it, Charsets.UTF_8) }

    private fun keystoreKey(): SecretKey {
        val keyStore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (keyStore.getEntry(KEY_ALIAS, null) as? KeyStore.SecretKeyEntry)?.let {
            return it.secretKey
        }
        val generator = KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore"
        )
        val builder = KeyGenParameterSpec.Builder(
            KEY_ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
        if (Build.VERSION.SDK_INT >= 28) {
            // StrongBox only where present; never require it (SUNMI has none).
            try {
                builder.setIsStrongBoxBacked(false)
            } catch (e: Throwable) {
                // ignore
            }
        }
        generator.init(builder.build())
        return generator.generateKey()
    }
}
