package dev.meia.color_game

import android.os.Build
import android.view.HapticFeedbackConstants
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dev.meia.color_game/haptics")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "answer" -> {
                        val correct = call.arguments as? Boolean
                        if (correct == null) {
                            result.error("invalid_answer", "Expected a Boolean answer.", null)
                        } else {
                            playAnswerHaptic(correct)
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun playAnswerHaptic(correct: Boolean) {
        val effect = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            if (correct) HapticFeedbackConstants.CONFIRM else HapticFeedbackConstants.REJECT
        } else {
            if (correct) HapticFeedbackConstants.VIRTUAL_KEY else HapticFeedbackConstants.LONG_PRESS
        }
        window.decorView.performHapticFeedback(effect)
    }
}
