package com.example.buildify_flutter

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.File
import java.io.FileNotFoundException
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

internal class DeviceEnrollmentStorage(context: Context, messenger: BinaryMessenger) {
    private val directory = context.noBackupFilesDir
    private val keyAlias = "buildify.device-enrollment.v1"
    private val transformation = "AES/GCM/NoPadding"
    private val ivSize = 12

    init {
        MethodChannel(
            messenger,
            "buildify.ai/device-enrollment-storage",
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        )
            .setMethodCallHandler { call, result ->
                val scope = call.argument<String>("scope")
                if (scope == null || !scope.matches(Regex("[a-z0-9.-]{1,253}_[a-f0-9-]{36}"))) {
                    result.error("invalid_scope", "Invalid enrollment scope.", null)
                    return@setMethodCallHandler
                }
                val file = AtomicFile(File(directory, "device-enrollment-$scope"))
                try {
                    when (call.method) {
                        "read" -> result.success(read(file, scope))
                        "write" -> {
                            val value = requireNotNull(call.argument<String>("value"))
                            require(value.length <= 1024)
                            write(file, scope, value)
                            result.success(null)
                        }
                        "delete" -> {
                            file.delete()
                            check(read(file, scope) == null)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("storage_failed", "Device credential storage is unavailable.", null)
                }
            }
    }

    private fun key(create: Boolean): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = store.getKey(keyAlias, null) as? SecretKey
        if (existing != null) return existing
        check(create)
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
            init(
                KeyGenParameterSpec.Builder(keyAlias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .build()
            )
            generateKey()
        }
    }

    private fun read(file: AtomicFile, scope: String): String? {
        val bytes = try {
            file.readFully()
        } catch (error: FileNotFoundException) {
            if (file.baseFile.exists()) throw error
            return null
        }
        require(bytes.size > ivSize)
        return Cipher.getInstance(transformation).run {
            init(Cipher.DECRYPT_MODE, key(create = false), GCMParameterSpec(128, bytes, 0, ivSize))
            updateAAD(scope.toByteArray(Charsets.UTF_8))
            doFinal(bytes, ivSize, bytes.size - ivSize).toString(Charsets.UTF_8)
        }
    }

    private fun write(file: AtomicFile, scope: String, value: String) {
        val bytes = Cipher.getInstance(transformation).run {
            init(Cipher.ENCRYPT_MODE, key(create = true))
            check(iv.size == ivSize)
            updateAAD(scope.toByteArray(Charsets.UTF_8))
            iv + doFinal(value.toByteArray(Charsets.UTF_8))
        }
        val output = file.startWrite()
        try {
            output.write(bytes)
            file.finishWrite(output)
        } catch (error: Exception) {
            file.failWrite(output)
            throw error
        }
        check(read(file, scope) == value)
    }
}
