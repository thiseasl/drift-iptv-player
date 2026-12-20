package com.drift.iptvplayer.data.settings

import java.security.MessageDigest
import java.security.SecureRandom

/** Salted SHA-256 storage for the Kids Mode PIN. The raw PIN is never persisted. */
object ParentalPinHasher {
    private const val PREFIX = "v1"
    private val random = SecureRandom()

    fun isValidNewPin(pin: String): Boolean =
        pin.length in 6..12 && pin.all(Char::isDigit)

    fun isValidExistingPin(pin: String): Boolean =
        pin.length in 4..12 && pin.all(Char::isDigit)

    fun isHashedRecord(value: String): Boolean = value.startsWith("$PREFIX:")

    fun createRecord(pin: String): String {
        require(isValidNewPin(pin)) { "A Kids Mode PIN must contain 6 to 12 digits." }
        val salt = ByteArray(16).also(random::nextBytes).toHex()
        return "$PREFIX:$salt:${digest("$salt:$pin")}"
    }

    fun verify(pin: String, record: String): Boolean {
        if (!isValidExistingPin(pin) || !isHashedRecord(record)) return false
        val parts = record.split(':')
        if (parts.size != 3 || parts[1].isBlank() || parts[2].isBlank()) return false
        return digest("${parts[1]}:$pin") == parts[2]
    }

    private fun digest(value: String): String =
        MessageDigest.getInstance("SHA-256")
            .digest(value.toByteArray(Charsets.UTF_8))
            .toHex()

    private fun ByteArray.toHex(): String = joinToString("") { byte -> "%02x".format(byte) }
}
