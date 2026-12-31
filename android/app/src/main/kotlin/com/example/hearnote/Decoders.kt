package com.example.hearnote

import org.json.JSONArray
import org.json.JSONObject
import java.io.Closeable

interface Decoder : Closeable {
    fun push(frame: ShortArray, quiet: Int)
    fun finish()
}

// 16 kHz, 100 ms input frames. Only one recognizer is resident. In automatic
// mode retain the beginning of each turn until TinyLID has chosen a language.
class TinyDecoder(
    private val models: SpeechModels,
    private val fallback: String,
    detection: String,
    private val eco: Boolean,
    private val hint: ByteArray,
    private val emit: (String) -> Unit
) : Decoder {
    private external fun openStream(previous: Long, model: String, vad: String, language: String, eco: Boolean, hint: ByteArray): Long
    private external fun decode(handle: Long, input: ShortArray?, count: Int): ByteArray?
    private external fun closeStream(handle: Long)
    private external fun loadDetector(model: ByteArray, vad: ByteArray): Long
    private external fun freeDetector(handle: Long)
    private external fun detect(handle: Long, pcm: ShortArray, count: Int, candidates: String): String?

    private val candidates = when (detection) {
        "pair" -> "ur,en"
        "auto" -> "ur,en,hi,mr,ru,uk"
        else -> ""
    }
    private val vad = models.model("silero_vad.onnx")
    private var detector = 0L
    private var stream = 0L
    private var pack = ""
    private var frames = 0
    private var active = false
    private var language = ""
    private var trailingQuiet = 0
    private var heard = false
    private val pending = ArrayDeque<ShortArray>()

    init {
        System.loadLibrary("listen")
        if (candidates.isEmpty()) open(fallback)
        else {
            detector = loadDetector(models.model("tinylid.bin").readBytes(),vad.readBytes())
            check(detector != 0L)
        }
    }

    private fun open(lang: String) {
        val name = when (lang) {
            "ur","mr","hi" -> "hi-mr-ur.tzf"
            "en","ru","uk" -> "en-ru-uk.tzf"
            "ar" -> "ar.tzf"
            "es","it","pt" -> "en-es-it-pt.tzf"
            else -> error("language")
        }
        val file = models.model(name)
        val previous = stream
        stream = 0
        if (previous != 0L && pack != name) closeStream(previous)
        val code = if (lang == "hi" || lang == "mr") "$lang-Deva" else lang
        stream = openStream(if (pack == name) previous else 0L,file.path,vad.path,code,eco,hint)
        check(stream != 0L)
        pack = name
        active = true
        if (language != lang) emit("""[{"type":"language","code":"$lang"}]""")
        language = lang
    }

    private fun select() {
        val audio = ShortArray(pending.sumOf { it.size })
        var n = 0
        for (frame in pending) {
            frame.copyInto(audio,n)
            n += frame.size
        }
        val chosen = detect(detector,audio,n,candidates)
        open(chosen ?: fallback.takeIf { it in candidates.split(',') } ?: if (candidates == "ur,en") "ur" else "en")
        while (pending.isNotEmpty()) feed(pending.removeFirst())
    }

    private fun feed(frame: ShortArray) {
        decode(stream,frame,frame.size)?.let { emit(it.decodeToString()) }
        frames++
    }

    override fun push(frame: ShortArray, quiet: Int) {
        trailingQuiet = quiet
        if (quiet == 0) heard = true
        if (!active && detector == 0L) open(fallback)
        if (active) feed(frame)
        else {
            pending.addLast(frame)
            if (quiet >= pending.size) {
                if (pending.size > 2) pending.removeFirst()
                return
            }
            if (pending.size >= 24 || quiet >= 10) select()
        }
        if (active && (frames >= 200 || quiet >= 12 && frames >= 12)) finish()
    }

    override fun finish() {
        if (!active && heard && pending.isNotEmpty()) select()
        // Let Silero settle before finalizing Urdu. This adds no capture delay.
        if (active && language == "ur" && heard && trailingQuiet < 18) {
            val silence = ShortArray(1600)
            repeat(18-trailingQuiet) { feed(silence) }
        }
        if (active) decode(stream,null,0)?.let { emit(it.decodeToString()) }
        if (heard && trailingQuiet >= 12) emit("""[{"type":"boundary"}]""")
        heard = false
        active = false
        frames = 0
    }

    override fun close() {
        if (stream != 0L) closeStream(stream)
        if (detector != 0L) freeDetector(detector)
    }
}

private fun commit(words: JSONArray) =
    JSONArray().put(JSONObject().put("type","commit").put("break",true).put("words",words)).toString()

class WhisperDecoder(models: SpeechModels, private val lang: String, private val eco: Boolean,
                     private val hint: ByteArray, private val emit: (String) -> Unit) : Decoder {
    private external fun load(path: String): Long
    private external fun freeModel(handle: Long)
    private external fun recognize(handle: Long,input: ShortArray,n: Int,language: String,
                                   prompt: ByteArray,threads: Int,score: FloatArray): ByteArray?
    private val handle: Long
    private val pcm = ShortArray(160000)
    private var n = 0
    private var voiced = 0

    init {
        System.loadLibrary("lcwhisper")
        handle = load(models.model("whisper.bin").path)
        check(handle != 0L)
    }

    override fun push(frame: ShortArray, quiet: Int) {
        if (n + frame.size > pcm.size) finish()
        if (quiet == 0) voiced++
        if (voiced == 0 && n >= 3200) {
            pcm.copyInto(pcm,0,1600,n)
            n -= 1600
        }
        frame.copyInto(pcm,n)
        n += frame.size
        if (quiet >= 8 && voiced > 0 || n == pcm.size) finish()
    }

    override fun finish() {
        if (voiced >= 2) {
            val score = FloatArray(1)
            val text = checkNotNull(recognize(handle,pcm,n,lang,hint,if (eco) 1 else 3,score))
                .decodeToString().trim()
            if (text.isNotBlank()) emit(commit(JSONArray().put(JSONObject().put("text",text)
                .put("score",score[0].toDouble()))))
        }
        voiced = 0
        n = 0
    }
    override fun close() = freeModel(handle)
}

class VoskDecoder(models: SpeechModels, private val emit: (String) -> Unit) : Decoder {
    private external fun load(path: String): Long
    private external fun release(handle: Long)
    private external fun feed(handle: Long, frame: ShortArray?): String?
    private val handle: Long
    private var last = ""

    init {
        System.loadLibrary("lcvosk")
        handle = load(models.voskPath())
        check(handle != 0L)
    }
    private fun process(frame: ShortArray?) {
        val result = JSONObject(checkNotNull(feed(handle,frame)))
        if (result.has("partial")) {
            val text = result.getString("partial")
            if (last != text) {
                last = text
                emit("""[{"type":"partial","open":[],"tail":[{"text":${JSONObject.quote(text)}}]}]""")
            }
            return
        }
        val words = JSONArray()
        result.optJSONArray("result")?.let {
            for (i in 0 until it.length()) {
                val word = it.getJSONObject(i)
                words.put(JSONObject().put("text",word.getString("word")).put("score",word.getDouble("conf")))
            }
        }
        if (words.length() == 0 && result.optString("text").isNotBlank())
            words.put(JSONObject().put("text",result.getString("text")))
        last = ""
        emit(commit(words))
    }
    override fun push(frame: ShortArray, quiet: Int) = process(frame)
    override fun finish() = process(null)
    override fun close() = release(handle)
}
