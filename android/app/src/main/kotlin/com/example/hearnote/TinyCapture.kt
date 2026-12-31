package com.example.hearnote

import android.Manifest.permission.RECORD_AUDIO
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager.PERMISSION_GRANTED
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.MethodChannel
import android.media.AudioManager
import android.media.AudioDeviceInfo
import android.media.audiofx.NoiseSuppressor
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference
import java.util.concurrent.Executors

class TinyCapture(private val activity: Activity, private val channel: MethodChannel) {
    companion object { const val REQUEST = 3471 }
    private class Session(val id: Int, val lang: String, val options: Map<*,*>, val start: MethodChannel.Result) {
        @Volatile var running = true
        @Volatile var cancelled = false
        var stop: MethodChannel.Result? = null
    }

    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private var current: Session? = null
    private var requesting = false
    private var managing = false

    init {
        channel.setMethodCallHandler { call, reply ->
            when (call.method) {
                "inputs" -> reply.success(inputs().associate { it.id.toString() to when (it.type) {
                    AudioDeviceInfo.TYPE_BUILTIN_MIC -> "Built-in microphone · #${it.id}"
                    AudioDeviceInfo.TYPE_BLUETOOTH_SCO,AudioDeviceInfo.TYPE_BLE_HEADSET -> "Bluetooth · ${it.productName} · #${it.id}"
                    AudioDeviceInfo.TYPE_WIRED_HEADSET -> "Wired headset · #${it.id}"
                    else -> "USB · ${it.productName} · #${it.id}"
                } } +
                    ("noise" to NoiseSuppressor.isAvailable().toString()))
                "models","download","remove","clearCache" -> {
                    if (current != null || managing) return@setMethodCallHandler reply.error("busy",null,null)
                    managing = true
                    worker.execute {
                        try {
                            val result = SpeechModels(activity).manage(call.method,call.argument<String>("name"))
                            main.post { managing = false; reply.success(result) }
                        } catch (_: Exception) {
                            main.post { managing = false; reply.error("storage",null,null) }
                        }
                    }
                }
                "settings" -> {
                    activity.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.parse("package:" + activity.packageName)))
                    reply.success(null)
                }
                "start" -> {
                    if (current != null || requesting || managing) {
                        reply.error("busy", null, null)
                        return@setMethodCallHandler
                    }
                    current = Session(call.argument<Int>("id")!!, call.argument<String>("lang")!!, call.arguments as Map<*,*>, reply)
                    if (activity.checkSelfPermission(RECORD_AUDIO) == PERMISSION_GRANTED) {
                        permissionResult()
                    } else {
                        requesting = true
                        activity.requestPermissions(arrayOf(RECORD_AUDIO), REQUEST)
                    }
                }
                "stop", "cancel" -> {
                    val session = current
                    if (session == null) {
                        reply.success(null)
                    } else if (requesting) {
                        current = null
                        session.start.error("cancelled", null, null)
                        reply.success(null)
                    } else {
                        session.stop?.success(null)
                        session.stop = reply
                        session.cancelled = call.method == "cancel"
                        session.running = false
                    }
                }
                else -> reply.notImplemented()
            }
        }
    }

    fun permissionResult() {
        requesting = false
        val session = current ?: return
        if (activity.checkSelfPermission(RECORD_AUDIO) != PERMISSION_GRANTED) {
            current = null
            session.start.error("permission", null, null)
            return
        }
        worker.execute { capture(session) }
    }

    private val audio get() = activity.getSystemService(AudioManager::class.java)
    private fun inputs() = audio.getDevices(AudioManager.GET_DEVICES_INPUTS).filter {
        it.type in listOf(AudioDeviceInfo.TYPE_BUILTIN_MIC,AudioDeviceInfo.TYPE_WIRED_HEADSET,
            AudioDeviceInfo.TYPE_BLUETOOTH_SCO, AudioDeviceInfo.TYPE_USB_DEVICE,
            AudioDeviceInfo.TYPE_USB_HEADSET,AudioDeviceInfo.TYPE_BLE_HEADSET,AudioDeviceInfo.TYPE_USB_ACCESSORY)
    }

    private fun capture(s: Session) {
        var voice: VoiceMeter? = null
        var recorder: AudioRecord? = null
        var suppressor: NoiseSuppressor? = null
        var decoder: Decoder? = null
        var producer: Thread? = null
        var started = false
        var failure: String? = null
        var stage = "model"
        val queue = ArrayBlockingQueue<SpeechFrame>(150)
        val readFailure = AtomicReference<String>()
        try {
            val models = SpeechModels(activity)
            val meterVoice = VoiceMeter(models)
            voice = meterVoice
            val eco = s.options["eco"] == true
            val hint = (s.options["hint"] as? String ?: "").take(512).encodeToByteArray()
            val emit: (String) -> Unit = { events ->
                main.post {
                    if (!s.cancelled) channel.invokeMethod("events", mapOf("id" to s.id,"data" to events))
                }
            }
            val recognizer = when (s.options["engine"]) {
                "whisper" -> WhisperDecoder(models,s.lang,eco,hint,emit)
                "vosk" -> {
                    require(s.lang == "en")
                    VoskDecoder(models,emit)
                }
                else -> TinyDecoder(models,s.lang,s.options["detection"] as? String ?: "manual",eco,hint,emit)
            }
            decoder = recognizer
            if (!s.running) return
            stage = "audio"
            val mono = AudioFormat.CHANNEL_IN_MONO
            val pcm = AudioFormat.ENCODING_PCM_16BIT
            val size = AudioRecord.getMinBufferSize(16000, mono, pcm)
            check(size > 0)
            val mic = AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION,
                16000, mono, pcm, maxOf(size, 64000))
            recorder = mic
            val id = s.options["input"] as? Int ?: 0
            if (id != 0) {
                stage = "route"
                val device = inputs().first { it.id == id }
                check(mic.setPreferredDevice(device))
            }
            if (s.options["noise"] == true && NoiseSuppressor.isAvailable()) {
                suppressor = runCatching { NoiseSuppressor.create(mic.audioSessionId)?.also { it.enabled = true } }.getOrNull()
            }
            mic.startRecording()
            check(mic.recordingState == AudioRecord.RECORDSTATE_RECORDING)
            if (id != 0) check(mic.routedDevice?.id == id)
            val gain = (s.options["gain"] as? Number)?.toDouble()?.coerceIn(0.5,3.0) ?: 1.0
            val pause = (s.options["pause"] as? Int ?: 0) * 10
            started = true
            main.post { s.start.success(null) }
            // Read continuously even while an offline recognizer finalizes a turn.
            val meter = FrameMeter(gain)
            producer = Thread {
                var last = 0.0
                try {
                    while (s.running) {
                        val frame = ShortArray(1600)
                        val n = mic.read(frame,0,frame.size)
                        if (!s.running && n <= 0) break
                        check(n == frame.size)
                        if (id != 0 && mic.routedDevice?.id != id) {
                            readFailure.set("route")
                            break
                        }
                        val measured = meter.measure(frame)
                        val level = meterVoice.level(measured)
                        if (level > 0 || level != last) {
                            last = level
                            main.post {
                                if (s.running && !s.cancelled) channel.invokeMethod("voice",mapOf("id" to s.id,"level" to level))
                            }
                        }
                        if (pause > 0 && measured.quietFrames >= pause) s.running = false
                        if (!queue.offer(measured)) {
                            readFailure.set("slow")
                            break
                        }
                    }
                } catch (_: Exception) {
                    if (s.running) readFailure.set("audio")
                } finally {
                    runCatching { mic.stop() }
                }
            }.also { it.start() }
            stage = "model"
            while (!s.cancelled && (producer.isAlive || queue.isNotEmpty())) {
                val frame = queue.poll(100,TimeUnit.MILLISECONDS) ?: continue
                recognizer.push(frame.samples,frame.quietFrames)
            }
            if (!s.cancelled) recognizer.finish()
            failure = readFailure.get()
        } catch (_: MissingPack) {
            failure = "pack"
        } catch (_: LinkageError) {
            failure = "model"
        } catch (_: Exception) {
            failure = stage
        } finally {
            s.running = false
            runCatching { recorder?.stop() }
            producer?.join()
            suppressor?.release()
            recorder?.release()
            decoder?.close()
            voice?.close()
            main.post {
                current = null
                if (!started) s.start.error(failure ?: "cancelled", null, null)
                if (started && failure != null && !s.cancelled) {
                    if (s.stop != null) s.stop?.error(failure, null, null)
                    else channel.invokeMethod("failed", mapOf("id" to s.id,"code" to failure))
                } else if (started && !s.cancelled && s.stop == null) {
                    channel.invokeMethod("done",mapOf("id" to s.id))
                } else {
                    s.stop?.success(if (s.cancelled) null else "[]")
                }
            }
        }
    }

    fun dispose() {
        current?.let { it.cancelled = true; it.running = false }
        channel.setMethodCallHandler(null)
        worker.shutdown()
    }
}
