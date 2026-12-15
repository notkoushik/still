package dev.onehour.stilltime

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build

internal object FocusAudio {
    private var player: MediaPlayer? = null
    private var focusRequest: AudioFocusRequest? = null

    var trackId: String = "soul_pad"
        private set
    var isPlaying: Boolean = false
        private set
    var armedForTimer: Boolean = false
        private set
    var volume: Float = 0.7f
        private set
    var syncWithTimer: Boolean = true
        private set

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> pause()
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK ->
                player?.setVolume((volume * 0.35f), (volume * 0.35f))
            AudioManager.AUDIOFOCUS_GAIN ->
                player?.setVolume(volume, volume)
        }
    }

    private fun resIdFor(id: String): Int = when (id) {
        "rain" -> R.raw.sound_rain
        "alpha" -> R.raw.sound_alpha
        "brown" -> R.raw.sound_brown
        else -> R.raw.sound_soul_pad
    }

    @Synchronized
    fun play(context: Context, requestedTrackId: String? = null, requestedVolume: Float? = null): Map<String, Any> {
        val app = context.applicationContext
        val nextTrack = requestedTrackId ?: trackId
        if (requestedVolume != null) {
            volume = requestedVolume.coerceIn(0f, 1f)
        }

        if (player == null || nextTrack != trackId) {
            releasePlayer()
            trackId = nextTrack
            val mp = MediaPlayer.create(app, resIdFor(nextTrack))
            if (mp != null) {
                mp.setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                mp.isLooping = true
                mp.setVolume(volume, volume)
                player = mp
            }
        } else {
            player?.setVolume(volume, volume)
        }

        requestAudioFocus(app)
        player?.let { mp ->
            if (!mp.isPlaying) mp.start()
            isPlaying = true
            armedForTimer = true
        }
        return stateMap()
    }

    @Synchronized
    fun pause(): Map<String, Any> {
        player?.let { mp ->
            if (mp.isPlaying) mp.pause()
        }
        isPlaying = false
        return stateMap()
    }

    @Synchronized
    fun pauseFromTimer() {
        if (!syncWithTimer) return
        if (isPlaying) {
            armedForTimer = true
            pause()
        }
    }

    @Synchronized
    fun resumeFromTimer(context: Context) {
        if (!syncWithTimer || !armedForTimer) return
        play(context)
    }

    @Synchronized
    fun setVolume(newVolume: Float): Map<String, Any> {
        volume = newVolume.coerceIn(0f, 1f)
        player?.setVolume(volume, volume)
        return stateMap()
    }

    @Synchronized
    fun setSyncWithTimer(enabled: Boolean): Map<String, Any> {
        syncWithTimer = enabled
        return stateMap()
    }

    @Synchronized
    fun stateMap(): Map<String, Any> = mapOf(
        "trackId" to trackId,
        "isPlaying" to isPlaying,
        "volume" to volume.toDouble(),
        "syncWithTimer" to syncWithTimer
    )

    private fun requestAudioFocus(app: Context) {
        val am = app.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                .setOnAudioFocusChangeListener(focusListener)
                .build()
            focusRequest = req
            am.requestAudioFocus(req)
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(
                focusListener,
                AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN
            )
        }
    }

    private fun releasePlayer() {
        runCatching {
            player?.let {
                if (it.isPlaying) it.stop()
                it.release()
            }
        }
        player = null
        isPlaying = false
    }
}
