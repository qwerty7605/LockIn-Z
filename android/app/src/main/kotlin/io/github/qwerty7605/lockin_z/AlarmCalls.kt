package io.github.qwerty7605.lockin_z

import android.app.Activity
import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/** Sets [Alarms] for alarms.dart. */
internal class AlarmCalls :
    FlutterPlugin,
    ActivityAware,
    MethodChannel.MethodCallHandler,
    PluginRegistry.ActivityResultListener {
    private var channel: MethodChannel? = null
    private var alarms: Alarms? = null
    private var activity: ActivityPluginBinding? = null
    private var picking: MethodChannel.Result? = null

    /** Setting many alarms would hold up the screen. */
    private var worker: ExecutorService? = null
    private val main = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        alarms = Alarms(binding.applicationContext)
        worker = Executors.newSingleThreadExecutor()
        channel =
            MethodChannel(binding.binaryMessenger, "lockin_z/alarms").apply {
                setMethodCallHandler(this@AlarmCalls)
            }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        // What was asked for still gets done.
        worker?.shutdown()
        worker = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val alarms = alarms ?: return result.success(null)
        when (call.method) {
            "set" -> {
                val wanted =
                    call.arguments<List<Map<String, Any>>>().orEmpty().take(MOST).map { each ->
                        Alarm(
                            id = 0,
                            at = (each["at"] as Number).toLong(),
                            title = each["title"] as String,
                            starts = (each["starts"] as Number).toLong(),
                            allDay = each["allDay"] == true,
                        )
                    }
                work(result) { alarms.plan(wanted) }
            }
            "state" -> work(result) { alarms.state() }
            "test" -> work(result) { alarms.test((call.arguments as Number).toLong()) }
            "forgetSilenced" -> work(result) { alarms.forgetSilenced() }
            "turnUp" -> work(result) { alarms.turnUp() }
            "pickSound" -> pickSound(alarms, result)
            "askForFullScreen" -> {
                askForFullScreen()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** Does [work] off the main thread, and answers [result] with what it returns. */
    private fun work(result: MethodChannel.Result, work: () -> Any?) {
        worker?.execute {
            val done = runCatching(work)
            main.post {
                done.fold(
                    { result.success(it.takeIf { it !is Unit }) },
                    { result.error("alarms", it.message, null) },
                )
            }
        } ?: result.success(null)
    }

    /** Opens the phone's own list of alarm sounds and ringtones. */
    private fun pickSound(alarms: Alarms, result: MethodChannel.Result) {
        val activity = activity?.activity
        if (activity == null || picking != null) return result.success("none")
        val intent =
            Intent(RingtoneManager.ACTION_RINGTONE_PICKER)
                .putExtra(
                    RingtoneManager.EXTRA_RINGTONE_TYPE,
                    RingtoneManager.TYPE_ALARM or RingtoneManager.TYPE_RINGTONE,
                )
                .putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "Alarm sound")
                .putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                .putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
                .putExtra(
                    RingtoneManager.EXTRA_RINGTONE_DEFAULT_URI,
                    Settings.System.DEFAULT_ALARM_ALERT_URI,
                )
                .putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, alarms.chosenSound())
        picking = result
        try {
            activity.startActivityForResult(intent, PICK_SOUND)
        } catch (e: Exception) {
            picking = null
            result.error("no_sounds", e.message, null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != PICK_SOUND) return false
        val result = picking ?: return true
        picking = null
        val picked =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                data?.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                data?.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
            }
        if (resultCode != Activity.RESULT_OK || picked == null) {
            result.success("none")
        } else {
            work(result) { if (alarms?.setSound(picked) == true) "picked" else "unusable" }
        }
        return true
    }

    private fun askForFullScreen() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return
        val activity = activity?.activity ?: return
        activity.startActivity(
            Intent(
                Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                Uri.fromParts("package", activity.packageName, null),
            ),
        )
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding
        binding.addActivityResultListener(this)
    }

    override fun onDetachedFromActivity() {
        activity?.removeActivityResultListener(this)
        activity = null
        picking?.success("none")
        picking = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    private companion object {
        const val PICK_SOUND = 7606

        /** Android allows an app 500, and the reminders are some too. */
        const val MOST = 200
    }
}
