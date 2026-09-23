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
                    "saveFile" -> {
                        try {
                            val bytes = call.argument<ByteArray>("bytes")
                                ?: throw IllegalArgumentException("bytes is null")
                            val fileName = call.argument<String>("fileName")
                                ?: throw IllegalArgumentException("fileName is null")
                            val mimeType = call.argument<String>("mimeType")
                                ?: throw IllegalArgumentException("mimeType is null")
                            val isVideo = call.argument<Boolean>("isVideo") ?: false
                            val folderName = call.argument<String>("folderName") ?: "裁剪输出"
                            val targetDir = call.argument<String>("targetDir")
                            val conflictStrategy = call.argument<String>("conflictStrategy") ?: "append"
                            val savedPath = saveFile(bytes, fileName, mimeType, isVideo, folderName, targetDir, conflictStrategy)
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

    private fun saveFile(
        bytes: ByteArray,
        fileName: String,
        mimeType: String,
        isVideo: Boolean,
        folderName: String,
        targetDir: String?,
        conflictStrategy: String
    ): String {
        // 计算实际保存的相对路径（相册 Pictures 下）
        val relativePath = resolveRelativePath(folderName, targetDir)
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            saveWithMediaStore(bytes, fileName, mimeType, isVideo, relativePath, conflictStrategy)
        } else {
            saveLegacy(bytes, fileName, folderName, conflictStrategy)
        }
    }

    /**
     * 计算 MediaStore 的 RELATIVE_PATH。
     * 如果 targetDir 是公共存储下的目录，提取其相对路径；
     * 否则回退到 Pictures/<folderName>。
     */
    private fun resolveRelativePath(folderName: String, targetDir: String?): String {
        if (targetDir.isNullOrEmpty()) {
            return "${Environment.DIRECTORY_PICTURES}/$folderName"
        }
        // 尝试从绝对路径中提取 /storage/emulated/0/ 之后的部分
        val lower = targetDir.lowercase()
        val marker = "/storage/emulated/0/"
        val idx = lower.indexOf(marker)
        if (idx >= 0) {
            val rel = targetDir.substring(idx + marker.length).trim('/')
            if (rel.isNotEmpty()) {
                return "$rel"
            }
        }
        return "${Environment.DIRECTORY_PICTURES}/$folderName"
    }

    private fun saveWithMediaStore(
        bytes: ByteArray,
        fileName: String,
        mimeType: String,
        isVideo: Boolean,
        relativePath: String,
        conflictStrategy: String
    ): String {
        // 检查重名
        val existingUri = queryExistingFile(fileName, relativePath, isVideo)
        if (existingUri != null) {
            when (conflictStrategy) {
                "skip" -> return "__SKIPPED__"
                "overwrite" -> {
                    contentResolver.delete(existingUri, null, null)
                }
                "append" -> {
                    val newName = generateUniqueName(fileName, relativePath, isVideo)
                    return saveWithMediaStore(bytes, newName, mimeType, isVideo, relativePath, "overwrite")
                }
            }
        }

        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
            put(MediaStore.MediaColumns.RELATIVE_PATH, "$relativePath/")
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val collection = if (isVideo) {
            MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        } else {
            MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        }
        val uri = contentResolver.insert(collection, values)
            ?: throw IllegalStateException("无法创建 MediaStore 条目")
        try {
            contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
                ?: throw IllegalStateException("无法写入文件")
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            contentResolver.update(uri, values, null, null)
            return uri.toString()
        } catch (e: Exception) {
            contentResolver.delete(uri, null, null)
            throw e
        }
    }

    private fun queryExistingFile(fileName: String, relativePath: String, isVideo: Boolean): Uri? {
        val collection = if (isVideo) {
            MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        } else {
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        }
        val projection = arrayOf(MediaStore.MediaColumns._ID)
        val selection = "${MediaStore.MediaColumns.DISPLAY_NAME} = ? AND ${MediaStore.MediaColumns.RELATIVE_PATH} = ?"
        val selectionArgs = arrayOf(fileName, "$relativePath/")
        contentResolver.query(
            collection,
            projection,
            selection,
            selectionArgs,
            null
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                val id = cursor.getLong(cursor.getColumnIndexOrThrow(MediaStore.MediaColumns._ID))
                return Uri.withAppendedPath(collection, id.toString())
            }
        }
        return null
    }

    private fun generateUniqueName(fileName: String, relativePath: String, isVideo: Boolean): String {
        val dotIndex = fileName.lastIndexOf('.')
        val baseName = if (dotIndex > 0) fileName.substring(0, dotIndex) else fileName
        val ext = if (dotIndex > 0) fileName.substring(dotIndex) else ""
        var counter = 1
        while (queryExistingFile("${baseName}_$counter$ext", relativePath, isVideo) != null) {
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
