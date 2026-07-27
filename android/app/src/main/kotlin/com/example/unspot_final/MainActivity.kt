package com.example.UnSpot

import android.content.Context
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import com.pierfrancescosoffritti.androidyoutubeplayer.core.player.views.YouTubePlayerView
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class MainActivity : AudioServiceActivity() {

    private lateinit var youtubePlayerNativeManager: YoutubePlayerNativeManager

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // ✅ OPTIMIZATION: Set window format to RGB_565 to reduce buffer size/bandwidth
        // This helps with BLASTBufferQueue errors
        window.setFormat(android.graphics.PixelFormat.RGB_565)

        val methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.unspot.player_channel")
        val eventChannel = EventChannel(flutterEngine.dartExecutor.binaryMessenger, "com.unspot.player_events")

        youtubePlayerNativeManager = YoutubePlayerNativeManager(methodChannel, eventChannel)

        // Fixed: Use registry instead of viewFactories
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "youtube_player_view_type", 
            YouTubePlayerViewFactory(youtubePlayerNativeManager)
        )
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        super.cleanUpFlutterEngine(flutterEngine)
        youtubePlayerNativeManager.releasePlayerView()
    }
}

class YouTubePlayerViewFactory(
    private val youtubePlayerNativeManager: YoutubePlayerNativeManager
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val youTubePlayerView = YouTubePlayerView(context)
        val params = FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.MATCH_PARENT
        )
        youTubePlayerView.layoutParams = params
        
        youtubePlayerNativeManager.initPlayerView(youTubePlayerView)
        
        return object : PlatformView {
            override fun getView(): View {
                return youTubePlayerView
            }

            override fun dispose() {
                // Player cleanup handled by manager
            }
        }
    }
}
