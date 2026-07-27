package com.example.UnSpot

import android.os.Handler
import android.os.Looper
import android.util.Log
import com.pierfrancescosoffritti.androidyoutubeplayer.core.player.PlayerConstants
import com.pierfrancescosoffritti.androidyoutubeplayer.core.player.YouTubePlayer
import com.pierfrancescosoffritti.androidyoutubeplayer.core.player.listeners.AbstractYouTubePlayerListener
import com.pierfrancescosoffritti.androidyoutubeplayer.core.player.views.YouTubePlayerView
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class YoutubePlayerNativeManager(
    private val methodChannel: MethodChannel,
    private val eventChannel: EventChannel
) : AbstractYouTubePlayerListener() {

    private var youTubePlayer: YouTubePlayer? = null
    private var eventSink: EventChannel.EventSink? = null
    private var youTubePlayerView: YouTubePlayerView? = null

    private val mainHandler = Handler(Looper.getMainLooper())

    // Cache for current position and duration
    private var lastKnownPositionSeconds: Float = 0f
    private var lastKnownDurationSeconds: Float = 0f

    init {
        eventChannel.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                eventSink = events
                Log.d(TAG, "EventChannel onListen - events sink attached")
            }

            override fun onCancel(arguments: Any?) {
                eventSink = null
                Log.d(TAG, "EventChannel onCancel - events sink detached")
            }
        })

        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "loadVideo" -> {
                    val videoId = call.argument<String>("videoId")
                    val startSeconds = call.argument<Double>("startSeconds")?.toFloat() ?: 0f
                    if (videoId != null && youTubePlayer != null) {
                        youTubePlayer?.loadVideo(videoId, startSeconds)
                        result.success(null)
                        Log.d(TAG, "Loading video: $videoId at $startSeconds s")
                    } else {
                        result.error("UNAVAILABLE", "Player not ready or videoId missing", null)
                        Log.e(TAG, "Failed to load video: Player not ready or videoId missing.")
                    }
                }
                "cueVideo" -> {
                    val videoId = call.argument<String>("videoId")
                    val startSeconds = call.argument<Double>("startSeconds")?.toFloat() ?: 0f
                    if (videoId != null && youTubePlayer != null) {
                        youTubePlayer?.cueVideo(videoId, startSeconds)
                        result.success(null)
                        Log.d(TAG, "Cued video: $videoId at $startSeconds s")
                    } else {
                        result.error("UNAVAILABLE", "Player not ready or videoId missing", null)
                        Log.e(TAG, "Failed to cue video: Player not ready or videoId missing.")
                    }
                }
                "play" -> {
                    youTubePlayer?.play()
                    result.success(null)
                    Log.d(TAG, "Playing video.")
                }
                "pause" -> {
                    youTubePlayer?.pause()
                    result.success(null)
                    Log.d(TAG, "Pausing video.")
                }
                "seekTo" -> {
                    val positionSeconds = call.argument<Double>("positionSeconds")?.toFloat()
                    if (positionSeconds != null && youTubePlayer != null) {
                        youTubePlayer?.seekTo(positionSeconds)
                        result.success(null)
                        Log.d(TAG, "Seeking to: $positionSeconds s")
                    } else {
                        result.error("INVALID_ARG", "Position missing", null)
                        Log.e(TAG, "Failed to seek: Position missing.")
                    }
                }
                "getCurrentPosition" -> {
                    val currentPosition = lastKnownPositionSeconds.toInt()
                    result.success(currentPosition)
                }
                "getDuration" -> {
                    val duration = lastKnownDurationSeconds.toInt()
                    result.success(duration)
                }
                "setVolume" -> {
                    val volume = call.argument<Int>("volume")
                    if (volume != null && youTubePlayer != null) {
                        youTubePlayer?.setVolume(volume)
                        result.success(null)
                    } else {
                        result.error("INVALID_ARG", "Volume missing", null)
                    }
                }
                "mute" -> {
                    youTubePlayer?.mute()
                    result.success(null)
                }
                "unMute" -> {
                    youTubePlayer?.unMute()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun initPlayerView(view: YouTubePlayerView) {
        this.youTubePlayerView = view
        view.addYouTubePlayerListener(this)
        Log.d(TAG, "Manager added as listener to YouTubePlayerView.")
    }

    fun releasePlayerView() {
        youTubePlayerView?.removeYouTubePlayerListener(this)
        youTubePlayerView?.release()
        youTubePlayer = null
        youTubePlayerView = null
        Log.d(TAG, "Player view listener removed and references cleared.")
    }

    override fun onReady(youTubePlayer: YouTubePlayer) {
        this.youTubePlayer = youTubePlayer
        mainHandler.post {
            eventSink?.success(mapOf("event" to "ready"))
            Log.d(TAG, "Player State: Ready")
        }
    }

    override fun onStateChange(youTubePlayer: YouTubePlayer, state: PlayerConstants.PlayerState) {
        mainHandler.post {
            val stateString = when (state) {
                PlayerConstants.PlayerState.UNKNOWN -> "unknown"
                PlayerConstants.PlayerState.UNSTARTED -> "unstarted"
                PlayerConstants.PlayerState.ENDED -> "ended"
                PlayerConstants.PlayerState.PLAYING -> "playing"
                PlayerConstants.PlayerState.PAUSED -> "paused"
                PlayerConstants.PlayerState.BUFFERING -> "buffering"
                PlayerConstants.PlayerState.VIDEO_CUED -> "cued"
                else -> "unrecognized"
            }
            eventSink?.success(mapOf("event" to "stateChange", "state" to stateString))
            Log.d(TAG, "Player State: $stateString")
        }
    }

    override fun onError(youTubePlayer: YouTubePlayer, error: PlayerConstants.PlayerError) {
        mainHandler.post {
            val errorString = when (error) {
                PlayerConstants.PlayerError.UNKNOWN -> "unknown"
                PlayerConstants.PlayerError.VIDEO_NOT_FOUND -> "video_not_found"
                PlayerConstants.PlayerError.HTML_5_PLAYER -> "html_5_player"
                PlayerConstants.PlayerError.VIDEO_NOT_PLAYABLE_IN_EMBEDDED_PLAYER -> "not_playable_in_embedded"
                else -> when (error.name) {
                    "BAD_REQUEST" -> "bad_request"
                    "INVALID_PARAM" -> "invalid_param"
                    "NO_HTTP_CONNECTION" -> "no_http_connection"
                    "UNRECOGNIZED" -> "unrecognized"
                    else -> "unhandled_error"
                }
            }
            eventSink?.success(mapOf("event" to "error", "errorReason" to errorString))
            Log.e(TAG, "Player Error: $errorString")
        }
    }

    override fun onCurrentSecond(youTubePlayer: YouTubePlayer, second: Float) {
        Log.d(TAG, "onCurrentSecond Fired: $second")
        lastKnownPositionSeconds = second
        mainHandler.post {
            eventSink?.success(mapOf("event" to "positionUpdate", "positionSeconds" to second))
        }
    }

    override fun onVideoDuration(youTubePlayer: YouTubePlayer, duration: Float) {
        Log.d(TAG, "onVideoDuration Fired: $duration")
        lastKnownDurationSeconds = duration
        mainHandler.post {
            eventSink?.success(mapOf("event" to "durationUpdate", "durationSeconds" to duration))
        }
    }

    override fun onApiChange(youTubePlayer: YouTubePlayer) {
        Log.d(TAG, "Player Event: API Change")
    }

    override fun onPlaybackQualityChange(youTubePlayer: YouTubePlayer, playbackQuality: PlayerConstants.PlaybackQuality) {
        Log.d(TAG, "Player Event: Playback Quality Change")
    }

    override fun onPlaybackRateChange(youTubePlayer: YouTubePlayer, playbackRate: PlayerConstants.PlaybackRate) {
        Log.d(TAG, "Player Event: Playback Rate Change")
    }

    override fun onVideoId(youTubePlayer: YouTubePlayer, videoId: String) {
        Log.d(TAG, "Player Event: Video ID Set - $videoId")
    }

    companion object {
        private const val TAG = "YoutubeNativeManager"
    }
}