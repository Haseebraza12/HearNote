package com.example.listencare

import android.app.Activity
import android.app.Instrumentation
import android.os.Bundle
import java.nio.ByteBuffer
import java.nio.ByteOrder
import org.json.JSONArray

// Test APK only. Never records audio or accesses personal notes.
class DecoderCheck : Instrumentation() {
    override fun onCreate(arguments: Bundle?) { start() }
    override fun onStart() {
        val report = StringBuilder()
        var code = Activity.RESULT_OK
        try {
            val models = SpeechModels(targetContext)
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
            for (name in listOf("tiny","whisper","vosk","pair")) {
                report.append("\n$name ")
                val offset = report.length
                val decoder = when(name) {
                    "whisper" -> WhisperDecoder(models,"en",false,byteArrayOf(),emit)
                    "vosk" -> VoskDecoder(models,emit)
                    else -> TinyDecoder(models,"en",name,false,byteArrayOf(),emit)
                }
                decoder.use {
                    var quiet = 0
                    for (clip in if (name == "pair") listOf("ur","eng") else listOf("eng")) {
                        val pcm = ByteBuffer.wrap(context.assets.open("$clip.pcm").use { it.readBytes() })
                            .order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
                        while (pcm.remaining() >= 1600) {
                            val frame = ShortArray(1600)
                            pcm.get(frame)
                            quiet = if (frame.sumOf { it.toDouble()*it } < 21500*1600) quiet+1 else 0
                            decoder.push(frame,quiet)
                        }
                    }
                    decoder.finish()
                }
                check("you" in report.substring(offset).lowercase())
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
