package com.example.hearnote

import android.content.Context
import java.io.File
import java.io.InputStream
import java.net.URL
import java.security.MessageDigest
import java.util.zip.GZIPInputStream
import javax.net.ssl.HttpsURLConnection

// All model operations are serialized with recognition on the capture worker.
class SpeechModels(private val context: Context) {
    private val builtIn = mapOf(
        "en-ru-uk.tzf" to "78ab8bfdf294829dcc804ec9403283bb9ce4e69483ea59812c49ea5934b7ee69",
        "hi-mr-ur.tzf" to "8b936c34c4aa1857425c016e5e304db87419129d3509835fd539ade5ddd4a133",
        "silero_vad.onnx" to "f6f4407b41e05e277e7f5cfd9b9ae957b1dfe763c6076a934734c0b448e09b31",
        "tinylid.bin" to "fd4535843d26625a3267b5ca269e145007c62188da718672930bb409653e64bc",
    )
    private val extra = mapOf(
        "ar.tzf" to "9d7104277ee5cb5e6e2b66ad135ea1eea841ea43b1eb4108227e1ad47bcfaf41",
        "en-es-it-pt.tzf" to "93d31b5893148bc52012611ad0075fd84d1b51eee5b32bac8fca39fa1c8afdf3"
    )
    private fun cache(name: String) = File(context.cacheDir,"tiny-c2e03f26-$name")
    private fun download(name: String) = File(context.noBackupFilesDir, name)
    private val verified = mutableSetOf<String>()

    private fun valid(file: File, expected: String): Boolean {
        if (!file.isFile) return false
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use {
            val buffer = ByteArray(65536)
            while (true) {
                val n = it.read(buffer)
                if (n < 0) break
                digest.update(buffer,0,n)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) } == expected
    }

    private fun install(file: File, expected: String, input: InputStream) {
        val temp = File.createTempFile("lc-pack-", ".part", file.parentFile)
        try {
            temp.outputStream().use { output ->
                val buf = ByteArray(65536)
                while (true) {
                    val n = input.read(buf)
                    if (n < 0) break
                    check(output.channel.position() + n <= 64L * 1024 * 1024)
                    output.write(buf,0,n)
                }
            }
            check(valid(temp, expected))
            check(temp.renameTo(file))
        } finally { temp.delete() }
    }

    fun model(name: String): File {
        val file = if (name in extra) download(name) else cache(name)
        if (name in verified && file.exists()) return file
        val hash = extra[name] ?: builtIn.getValue(name)
        if (!valid(file,hash)) {
            if (name in extra) throw MissingPack()
            context.assets.open("tinyasr/$name").use { install(file,hash,it) }
        }
        verified.add(name)
        return file
    }

    // Remove only obsolete, app-owned model copies when upgrading.
    fun clearRetiredModels() {
        for (name in listOf("whisper.bin", "vosk", "vosk.part")) {
            cache(name).deleteRecursively()
        }
    }

    fun manage(action: String, name: String?): Map<String,Long> {
        val files = builtIn.keys.map { cache(it) }
        for (dir in listOf(context.cacheDir,context.noBackupFilesDir)) {
            dir.listFiles()?.filter { it.name.startsWith("lc-pack-") && it.name.endsWith(".part") }
                ?.forEach { it.delete() }
        }
        when (action) {
            "clearCache" -> files.forEach { check(it.deleteRecursively()) }
            "download","remove" -> {
                require(name != null && name in extra)
                val file = download(name)
                if (action == "remove") {
                    check(!file.exists() || file.delete())
                } else {
                    val revision = "c2e03f26442ab2e4b9e14c3919a85eede2f86d84"
                    val connection = URL("https://raw.githubusercontent.com/dkaraush/tinyasr/$revision/models/$name.gz")
                        .openConnection() as HttpsURLConnection
                    try {
                        connection.connectTimeout = 15000
                        connection.readTimeout = 30000
                        connection.instanceFollowRedirects = false
                        connection.setRequestProperty("Accept-Encoding","identity")
                        check(connection.responseCode == 200)
                        connection.inputStream.use { stream ->
                            GZIPInputStream(stream.buffered()).use { install(file,extra.getValue(name),it) }
                        }
                    } finally { connection.disconnect() }
                }
            }
        }
        val sizes = extra.mapValues { (name,hash) ->
            val file = download(name)
            if (file.exists() && !valid(file,hash)) -1L else file.length()
        }
        return sizes + ("cache" to files.sumOf { dir -> dir.walk().filter { it.isFile }.sumOf { it.length() } })
    }
}
class MissingPack : Exception()
