package com.example.hearnote

import kotlin.math.sqrt

data class SpeechFrame(val samples: ShortArray, val quietFrames: Int)

// Run before queuing inference so auto-pause follows microphone time even if
// decoding a previous phrase takes several seconds. Frames are 100 ms long.
class FrameMeter(private val gain: Double) {
    private var quiet = 0
    private var floor = 0.0

    fun measure(samples: ShortArray): SpeechFrame {
        var energy = 0.0
        for (i in samples.indices) {
            val sample = (samples[i]*gain).toInt().coerceIn(-32768,32767)
            samples[i] = sample.toShort()
            energy += sample.toDouble()*sample
        }
        val rms = sqrt(energy/samples.size)
        // Follow steady background sound slowly. Cap the threshold to keep
        // softer voices audible even after a loud passage.
        floor += (rms.coerceAtMost(350.0)-floor) * if (rms < floor) 0.35 else 0.025
        quiet = if (rms < maxOf(146.63, floor*1.55)) quiet+1 else 0
        return SpeechFrame(samples,quiet)
    }
}

// Separate state from the decoder so the visual feedback follows live speech
// even while a language is being selected or a phrase is being finalized.
class VoiceMeter(models: SpeechModels) : java.io.Closeable {
    private external fun create(model: ByteArray): Long
    private external fun probability(handle: Long, audio: ShortArray): Float
    private external fun release(handle: Long)
    private val handle: Long
    private var hold = 0
    private var strength = 0.0
    init {
        System.loadLibrary("listen")
        handle = create(models.model("silero_vad.onnx").readBytes())
        check(handle != 0L)
    }
    fun level(frame: SpeechFrame): Double {
        val p = probability(handle,frame.samples)
        if (p >= (if (hold > 0) .35f else .60f) && frame.quietFrames == 0) {
            hold = 2
            val rms = sqrt(frame.samples.sumOf { it.toDouble()*it }/frame.samples.size)
            strength = .58 + .42 * (rms/4100).coerceAtMost(1.0)
        } else if (hold > 0) {
            hold--
        } else {
            strength = 0.0
        }
        return strength
    }
    override fun close() = release(handle)
}
