package io.github.sheepstand.crossword_english

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

class MainActivity : FlutterActivity() {
    private var pendingExport: PendingExport? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            EXPORT_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method != "exportBackup") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val fileName = call.argument<String>("fileName")
            val bytes = call.argument<ByteArray>("bytes")
            if (fileName.isNullOrBlank() || bytes == null) {
                result.error("invalid_arguments", "A filename and backup data are required.", null)
                return@setMethodCallHandler
            }
            if (pendingExport != null) {
                result.error("export_in_progress", "An export is already in progress.", null)
                return@setMethodCallHandler
            }

            pendingExport = PendingExport(bytes, result)
            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "application/json"
                putExtra(Intent.EXTRA_TITLE, fileName)
            }
            try {
                startActivityForResult(intent, EXPORT_REQUEST_CODE)
            } catch (exception: ActivityNotFoundException) {
                pendingExport = null
                result.error("export_unavailable", "No document picker is available.", exception.message)
            } catch (exception: SecurityException) {
                pendingExport = null
                result.error("export_unavailable", "Unable to open the document picker.", exception.message)
            }
        }
    }

    @Deprecated("Deprecated in Android")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != EXPORT_REQUEST_CODE) return

        val export = pendingExport ?: return
        pendingExport = null
        if (resultCode == Activity.RESULT_CANCELED) {
            export.result.success(null)
            return
        }
        val uri: Uri = data?.data
            ?: run {
                export.result.error("export_failed", "The selected file could not be created.", null)
                return
            }

        try {
            val output = contentResolver.openOutputStream(uri, "w")
                ?: throw IOException("Unable to open the selected file.")
            output.use { it.write(export.bytes) }
            export.result.success(true)
        } catch (exception: IOException) {
            export.result.error("export_failed", "Unable to write the backup file.", exception.message)
        } catch (exception: SecurityException) {
            export.result.error("export_failed", "Permission to write the backup file was denied.", exception.message)
        }
    }

    private data class PendingExport(
        val bytes: ByteArray,
        val result: MethodChannel.Result,
    )

    private companion object {
        const val EXPORT_CHANNEL = "io.github.sheepstand.crossword_english/export"
        const val EXPORT_REQUEST_CODE = 42816
    }
}
