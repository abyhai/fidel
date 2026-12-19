package com.fidelkids.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.app.Activity
import android.content.Intent
import android.util.AtomicFile
import java.io.File

class MainActivity : FlutterActivity() {
    private var exportResult: MethodChannel.Result? = null
    private var exportBytes: ByteArray? = null
    private val exportRequest = 4106

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fidelkids/purchase_journal")
            .setMethodCallHandler { call, result ->
                if (call.method !in listOf("read", "mark", "clear")) {
                    result.notImplemented(); return@setMethodCallHandler
                }
                if (call.arguments != null) {
                    result.error("unavailable", "Purchase recovery is unavailable", null)
                    return@setMethodCallHandler
                }
                try {
                    // Android excludes noBackupFilesDir from cloud backup/device transfer.
                    // Presence only blocks duplicate purchases; it is never entitlement.
                    val directory = noBackupFilesDir
                    check(directory.isDirectory)
                    val file = File(directory, "fidel-purchase-pending-v1")
                    val backup = File(file.path + ".bak")
                    val atomic = AtomicFile(file)
                    when (call.method) {
                        "read" -> result.success(file.exists() || backup.exists())
                        "mark" -> {
                            val stream = atomic.startWrite()
                            try {
                                stream.write(byteArrayOf(1))
                                stream.fd.sync()
                                atomic.finishWrite(stream)
                            } catch (error: Exception) {
                                atomic.failWrite(stream)
                                throw error
                            }
                            check(file.exists())
                            result.success(true)
                        }
                        "clear" -> {
                            atomic.delete()
                            check(!file.exists() && !backup.exists())
                            result.success(true)
                        }
                    }
                } catch (_: Exception) {
                    result.error("unavailable", "Purchase recovery is unavailable", null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fidelkids/local_documents")
            .setMethodCallHandler { call, result ->
                if (call.method != "export") { result.notImplemented(); return@setMethodCallHandler }
                val args = call.arguments as? Map<*, *>
                val filename = args?.get("filename") as? String
                val mime = args?.get("mime") as? String
                val bytes = args?.get("bytes") as? ByteArray
                if (filename == null || !Regex("^fidel-[a-z0-9-]{1,60}\\.(pdf|json)$").matches(filename) ||
                    mime !in listOf("application/pdf", "application/json") || bytes == null ||
                    bytes.isEmpty() || bytes.size > 8 * 1024 * 1024 || exportResult != null) {
                    result.error("unavailable", "Document export is unavailable", null)
                    return@setMethodCallHandler
                }
                exportResult = result
                exportBytes = bytes
                try {
                    startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = mime
                        putExtra(Intent.EXTRA_TITLE, filename)
                    }, exportRequest)
                } catch (_: Exception) {
                    exportResult = null; exportBytes = null
                    result.error("unavailable", "Document export is unavailable", null)
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != exportRequest) return
        val result = exportResult ?: return
        val bytes = exportBytes
        exportResult = null; exportBytes = null
        if (resultCode != Activity.RESULT_OK || data?.data == null || bytes == null) {
            result.success("cancelled"); return
        }
        try {
            val output = contentResolver.openOutputStream(data.data!!, "wt")
                ?: throw IllegalStateException("No destination")
            output.use { it.write(bytes) }
            result.success("exported")
        } catch (_: Exception) {
            result.error("unavailable", "The document could not be exported", null)
        }
    }
}
