package com.example.listencare

import android.content.Context
import java.io.File
import java.io.InputStream
import java.net.URL
import java.security.MessageDigest
import java.util.zip.GZIPInputStream
import java.util.zip.ZipInputStream
import javax.net.ssl.HttpsURLConnection

// All model operations are serialized with recognition on the capture worker.
class SpeechModels(private val context: Context) {
    private val builtIn = mapOf(
        "en-ru-uk.tzf" to "78ab8bfdf294829dcc804ec9403283bb9ce4e69483ea59812c49ea5934b7ee69",
        "hi-mr-ur.tzf" to "8b936c34c4aa1857425c016e5e304db87419129d3509835fd539ade5ddd4a133",
        "silero_vad.onnx" to "f6f4407b41e05e277e7f5cfd9b9ae957b1dfe763c6076a934734c0b448e09b31",
        "tinylid.bin" to "fd4535843d26625a3267b5ca269e145007c62188da718672930bb409653e64bc",
        "whisper.bin" to "818710568da3ca15689e31a743197b520007872ff9576237bda97bd1b469c3d7"
    )
    private val extra = mapOf(
        "ar.tzf" to "9d7104277ee5cb5e6e2b66ad135ea1eea841ea43b1eb4108227e1ad47bcfaf41",
        "en-es-it-pt.tzf" to "93d31b5893148bc52012611ad0075fd84d1b51eee5b32bac8fca39fa1c8afdf3"
    )
    private val vosk = mapOf(
        "am/final.mdl" to "75370a0137f9daf8f469dedd7daa4513ae7a621f03240c6e512e2b50b656a7b6",
        "graph/disambig_tid.int" to "9ad87cc166d0998f08f758f47a6223a120dfffcbee805c4849c3aa5e6bb3c0fc",
        "graph/HCLr.fst" to "5caafba3081e1646545ac6bff0dd7a318e53dcbdc86f237909ce1d2ac1293d34",
        "graph/Gr.fst" to "023c8b7e30704a9e37765c635c252e608a02f361235bf94abdcf2a5225d85b20",
        "graph/phones/word_boundary.int" to "da199d9c991e0e84681ddbb34627b915b26302d50a8fdaa23c51e2bc3a50b5c3",
        "conf/model.conf" to "8f14cb1eeb07c762c371db648c6be688d347236155ca0f64fb13b6567a8ce81f",
        "conf/mfcc.conf" to "1e2228006d01d805ad1c267fee9f79709ca87ac51bd82b0e3f5c69ba543f0fc4",
        "ivector/splice.conf" to "9f0c5f7c82d18eaf25d8bce470efa9f7741f88411fe428774bc0a9bb69a24756",
        "ivector/final.dubm" to "8c5d7dd69d2122313baaf19f61f35dd3fa18b70c62ac0687e311e1c46e6daca7",
        "ivector/global_cmvn.stats" to "33be09afcc80059847a275c3d043b51f1ab954c7c2438ddbbf4745e8ba144ff9",
        "ivector/final.ie" to "3f37faf90c375b9e4740b569398b5829ed9cc07d19be6d441f72c3b71d7efcc6",
        "ivector/online_cmvn.conf" to "a2f3571754b64297cb7efb2e7ca3df61995c5a45fcbb97188f90613552bb2dfe",
        "ivector/final.mat" to "ddd83586dc5f928cda8738b922c85ffe38fc789cb5f9151a712ca12f37265382",
        "README" to "c0cf286e4f7783306c5f6469b37db69228fb16803b03cae661edb2d7bba64ebb",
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

    fun voskPath(): String {
        val dest = cache("vosk")
        fun complete(dir: File) = vosk.all { (name, hash) -> valid(File(dir,name),hash) }
        if (!complete(dest)) {
            val temp = cache("vosk.part")
            temp.deleteRecursively()
            try {
                ZipInputStream(context.assets.open("vosk-model-small-en-us-0.15.zip").buffered()).use { zip ->
                    while (true) {
                        val entry = zip.nextEntry ?: break
                        if (entry.isDirectory) continue
                        val name = entry.name.substringAfter('/')
                        val hash = vosk.getValue(name)
                        val file = File(temp,name)
                        file.parentFile!!.mkdirs()
                        install(file,hash,zip)
                    }
                }
                check(complete(temp))
                dest.deleteRecursively()
                check(temp.renameTo(dest))
            } finally { temp.deleteRecursively() }
        }
        return dest.path
    }

    fun manage(action: String, name: String?): Map<String,Long> {
        val files = (builtIn.keys + listOf("vosk","vosk.part")).map { cache(it) }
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
