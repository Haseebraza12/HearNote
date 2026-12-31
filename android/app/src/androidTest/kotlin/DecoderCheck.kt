package com.example.hearnote

import android.app.Activity
import android.app.Instrumentation
import android.os.Bundle
import java.nio.ByteBuffer
import java.nio.ByteOrder
import org.json.JSONArray

// Test APK only. Never records audio or accesses personal notes.
class DecoderCheck : Instrumentation() {
    private var checkDownloads = false
    override fun onCreate(arguments: Bundle?) {
        checkDownloads = arguments?.getString("downloads") == "yes"
        start()
    }
    override fun onStart() {
        val report = StringBuilder()
        var code = Activity.RESULT_OK
        try {
            val testMeter = FrameMeter(2.0)
            check(testMeter.measure(shortArrayOf(20000,-20000)).samples.contentEquals(shortArrayOf(32767,-32768)))
            repeat(30) { check(testMeter.measure(ShortArray(1600)).quietFrames == it+1) }
            check(testMeter.measure(ShortArray(1600){500}).quietFrames == 0)
            val models = SpeechModels(targetContext)
            if (checkDownloads) {
                for (pack in listOf("ar.tzf","en-es-it-pt.tzf")) {
                    if (models.manage("models",null).getValue(pack) != 0L) continue
                    check(models.manage("download",pack).getValue(pack) > 0)
                    check(models.manage("remove",pack).getValue(pack) == 0L)
                    report.append("Installed and removed $pack\n")
                }
            }
            models.manage("clearCache",null)
            val emit: (String) -> Unit = { raw ->
                val events = JSONArray(raw)
                for (i in 0 until events.length()) {
                    val e = events.getJSONObject(i)
                    if (e.has("code")) report.append("[" + e.getString("code") + "] ")
                    if (e.getString("type") == "commit") {
                        val words = e.getJSONArray("words")
                        for (j in 0 until words.length())
                            report.append(words.getJSONObject(j).getString("text") + " ")
                    }
                }
            }
            VoiceMeter(models).use { voice ->
                repeat(10) { check(voice.level(testMeter.measure(ShortArray(1600)))==0.0) }
                val pcm = ByteBuffer.wrap(context.assets.open("eng.pcm").use { it.readBytes() })
                    .order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
                var spoken = 0
                var last = 0.0
                while (pcm.remaining() >= 1600) {
                    val frame = ShortArray(1600)
                    pcm.get(frame)
                    last=voice.level(testMeter.measure(frame))
                    if (last>0) spoken++
                }
                check(spoken>0 && last==0.0)
                report.append("Silero active in $spoken of 40 frames, silent at end")
            }
            for (name in listOf("tiny","whisper","vosk","pair","hi","mr","ru","uk","auto")) {
                report.append("\n$name ")
                val offset = report.length
                val single = name in listOf("hi","mr","ru","uk")
                val decoder = when(name) {
                    "whisper" -> WhisperDecoder(models,"en",false,byteArrayOf(),emit)
                    "vosk" -> VoskDecoder(models,emit)
                    else -> TinyDecoder(models,if(single) name else "en",name,false,byteArrayOf(),emit)
                }
                decoder.use {
                    val meter = FrameMeter(1.0)
                    for (clip in if (single) listOf(name) else if (name == "pair") listOf("ur","eng") else listOf("eng")) {
                        val pcm = ByteBuffer.wrap(context.assets.open("$clip.pcm").use { it.readBytes() })
                            .order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
                        while (pcm.remaining() >= 1600) {
                            val frame = ShortArray(1600)
                            pcm.get(frame)
                            decoder.push(frame,meter.measure(frame).quietFrames)
                        }
                    }
                    decoder.finish()
                }
                if (name == "pair") {
                    check(report.substring(offset).matches(Regex(".*\\[ur] .*السلام.*\\[en] .*")))
                }
                if (single) {
                    check("[$name]" in report.substring(offset))
                    if (report.substring(offset).substringAfter("]").isBlank()) report.append("(no words)")
                } else check("you" in report.substring(offset).lowercase())
            }
            val file = models.model("en-ru-uk.tzf")
            file.writeText("bad")
            check(SpeechModels(targetContext).model("en-ru-uk.tzf").length() == 38257705L)
            report.append("\nCache recovered")
        } catch (e: Throwable) {
            report.append(e.stackTraceToString())
            code = Activity.RESULT_CANCELED
        }
        finish(code, Bundle().apply { putString("stream",report.toString()) })
    }
}
