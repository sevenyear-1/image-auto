package com.cropper.crop_app

import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val channelName = "com.cropper.app/save"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveImage" -> {
                        try {
                            val bytes = call.argument<ByteArray>("bytes")
                                ?: throw IllegalArgumentException("bytes is null")
                            val fileName = call.argument<String>("fileName")
                                ?: throw IllegalArgumentException("fileName is null")
                            val mimeType = call.argument<String>("mimeType")
                                ?: throw IllegalArgumentException("mimeType is null")
                            val folderName = call.argument<String>("folderName") ?: "裁剪输出"
                            val conflictStrategy = call.argument<String>("conflictStrategy") ?: "append"
                            val savedPath = saveImage(bytes, fileName, mimeType, folderName, conflictStrategy)
                            if (savedPath == "__SKIPPED__") {
                                result.success("__SKIPPED__")
                            } else {
                                result.success(savedPath)
                            }
                        } catch (e: Exception) {
                            result.error("SAVE_FAILED", e.message, e.toString())
                        }
                    }
                    "openAlbum" -> {
                        try {
                            val folderName = call.argument<String>("folderName") ?: "裁剪输出"
                            openAlbum(folderName)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("OPEN_ALBUM_FAILED", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun saveImage(
        bytes: ByteArray,
        fileName: String,
        mimeType: String,
        folderName: String,
        conflictStrategy: String
    ): String {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            saveWithMediaStore(bytes, fileName, mimeType, folderName, conflictStrategy)
        } else {
            saveLegacy(bytes, fileName, folderName, conflictStrategy)
        }
    }

    private fun saveWithMediaStore(
        bytes: ByteArray,
        fileName: String,
        mimeType: String,
        folderName: String,
        conflictStrategy: String
    ): String {
        // 检查重名
        val existingUri = queryExistingFile(fileName, folderName)
        if (existingUri != null) {
            when (conflictStrategy) {
                "skip" -> return "__SKIPPED__"
                "overwrite" -> {
                    contentResolver.delete(existingUri, null, null)
                }
                "append" -> {
                    val newName = generateUniqueName(fileName, folderName)
                    return saveWithMediaStore(bytes, newName, mimeType, folderName, "overwrite")
                }
            }
        }

        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
            put(MediaStore.Images.Media.MIME_TYPE, mimeType)
            put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/$folderName")
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val collection = MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val uri = contentResolver.insert(collection, values)
            ?: throw IllegalStateException("无法创建 MediaStore 条目")
        try {
            contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
                ?: throw IllegalStateException("无法写入文件")
            values.clear()
            values.put(MediaStore.Images.Media.IS_PENDING, 0)
            contentResolver.update(uri, values, null, null)
            return uri.toString()
        } catch (e: Exception) {
            contentResolver.delete(uri, null, null)
            throw e
        }
    }

    private fun queryExistingFile(fileName: String, folderName: String): Uri? {
        val projection = arrayOf(MediaStore.Images.Media._ID)
        val selection = "${MediaStore.Images.Media.DISPLAY_NAME} = ? AND ${MediaStore.Images.Media.RELATIVE_PATH} = ?"
        val selectionArgs = arrayOf(fileName, "${Environment.DIRECTORY_PICTURES}/$folderName/")
        contentResolver.query(
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
            projection,
            selection,
            selectionArgs,
            null
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                val id = cursor.getLong(cursor.getColumnIndexOrThrow(MediaStore.Images.Media._ID))
                return Uri.withAppendedPath(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, id.toString())
            }
        }
        return null
    }

    private fun generateUniqueName(fileName: String, folderName: String): String {
        val dotIndex = fileName.lastIndexOf('.')
        val baseName = if (dotIndex > 0) fileName.substring(0, dotIndex) else fileName
        val ext = if (dotIndex > 0) fileName.substring(dotIndex) else ""
        var counter = 1
        while (queryExistingFile("${baseName}_$counter$ext", folderName) != null) {
            counter++
        }
        return "${baseName}_$counter$ext"
    }

    @Suppress("DEPRECATION")
    private fun saveLegacy(
        bytes: ByteArray,
        fileName: String,
        folderName: String,
        conflictStrategy: String
    ): String {
        val dir = File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES),
            folderName
        )
        if (!dir.exists()) dir.mkdirs()

        var targetName = fileName
        val targetFile = File(dir, targetName)
        if (targetFile.exists()) {
            when (conflictStrategy) {
                "skip" -> return "__SKIPPED__"
                "overwrite" -> targetFile.delete()
                "append" -> {
                    val dotIndex = fileName.lastIndexOf('.')
                    val baseName = if (dotIndex > 0) fileName.substring(0, dotIndex) else fileName
                    val ext = if (dotIndex > 0) fileName.substring(dotIndex) else ""
                    var counter = 1
                    while (File(dir, "${baseName}_$counter$ext").exists()) {
                        counter++
                    }
                    targetName = "${baseName}_$counter$ext"
                }
            }
        }

        val file = File(dir, targetName)
        FileOutputStream(file).use { it.write(bytes) }
        sendBroadcast(
            Intent(Intent.ACTION_MEDIA_SCANNER_SCAN_FILE, Uri.fromFile(file))
        )
        return file.absolutePath
    }

    /**
     * 打开相册查看裁剪结果：优先打开目标文件夹里最新的一张图片，
     * 相册 App 会定位到这张图（比打开媒体集合地址可靠，避免"找不到指定项"）
     */
    private fun openAlbum(folderName: String) {
        val uri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            queryLatestImage(folderName)
        } else {
            queryLatestLegacy(folderName)
        }
        if (uri == null) {
            throw IllegalStateException("输出文件夹中没有图片")
        }
        val intent = Intent(Intent.ACTION_VIEW)
        intent.setDataAndType(uri, "image/*")
        intent.flags = Intent.FLAG_ACTIVITY_NEW_TASK
        startActivity(intent)
    }

    /** Android 10+：查询目标文件夹中最新的一张图片的 content URI */
    private fun queryLatestImage(folderName: String): Uri? {
        val collection = MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val selection = "${MediaStore.Images.Media.RELATIVE_PATH} = ?"
        val selectionArgs = arrayOf("${Environment.DIRECTORY_PICTURES}/$folderName/")
        contentResolver.query(
            collection,
            arrayOf(MediaStore.Images.Media._ID),
            selection,
            selectionArgs,
            "${MediaStore.Images.Media.DATE_ADDED} DESC"
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                val id = cursor.getLong(cursor.getColumnIndexOrThrow(MediaStore.Images.Media._ID))
                return Uri.withAppendedPath(collection, id.toString())
            }
        }
        return null
    }

    /** Android 9-：查询目标文件夹中最新的一张图片的文件 URI */
    @Suppress("DEPRECATION")
    private fun queryLatestLegacy(folderName: String): Uri? {
        val dir = File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES),
            folderName
        )
        if (!dir.exists()) return null
        val files = dir.listFiles { f ->
            f.isFile && (f.extension == "jpg" || f.extension == "jpeg" ||
                    f.extension == "png" || f.extension == "webp" ||
                    f.extension == "gif" || f.extension == "bmp")
        }
        val latest = files?.maxByOrNull { it.lastModified() } ?: return null
        return Uri.fromFile(latest)
    }
}
