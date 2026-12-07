package hu.csakos.delve

import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ComponentName
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.Parcelable
import android.os.PowerManager
import android.os.Environment
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.webkit.MimeTypeMap
import io.flutter.embedding.android.FlutterFragment
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors

/**
 * "Share to Delve": photos, files and text from other apps.
 *
 * The share intent is kept until Dart asks for it ("take"), so a share that
 * arrives before the Flutter side listens is not lost. A share while the app
 * runs comes through onNewIntent (singleTask) and is announced with
 * "changed"; Dart then takes it. The shared items are copied into the app's
 * cache (cacheDir/shared/<uuid>/<name>) on a background thread, at most
 * MAX_FILES of them; Dart reads the copies like picked files.
 *
 * A FlutterFragmentActivity: local_auth's BiometricPrompt (the terminal's
 * lock) needs a FragmentActivity.
 *
 * A second channel (TERMINAL_CHANNEL) starts and stops TerminalKeepService
 * (the terminal stays connected in the background, T4) and asks for the
 * battery-optimization exemption it needs.
 *
 * A third one (FILES_CHANNEL) serves the Files tab (F1): a scratch folder
 * in the cache, moving a finished download into Downloads/Delve through
 * MediaStore (no storage permission), opening it in another app, and the
 * PDF preview's pages (PdfPages).
 *
 * A fourth one (TRANSFERS_CHANNEL) runs TransfersService (F3b): Dart shows,
 * updates and stops its notification and posts the "finished" one; the
 * notification's Cancel all comes back as "cancelAll", its Open (and a tap)
 * as "open" – or, when the app was not running, waits for "takeOpen".
 *
 * A fifth one (MIRROR_CHANNEL) is the page of notification mirroring (DA2b):
 * what NotificationMirrorService is allowed and doing, its switch and chosen
 * apps (MirrorStore), and the server's address and token for it – the
 * service itself runs without this activity.
 *
 * A sixth one (LAUNCH_CHANNEL) hands Dart the chat the assistant's
 * Continue in Delve asked for (V): kept until "take", or "openChat" to a
 * running app.
 *
 * A seventh one (AssistantChannel) is Settings → Assistant (V1b).
 *
 * An eighth one (HapticsChannel) plays the app's haptic recipes (H0).
 */
class MainActivity : FlutterFragmentActivity() {
    private var channel: MethodChannel? = null
    private var terminal: MethodChannel? = null
    private var files: MethodChannel? = null
    private var transfers: MethodChannel? = null
    private var mirror: MethodChannel? = null
    private var launch: MethodChannel? = null
    private var assistant: MethodChannel? = null
    private var haptics: MethodChannel? = null

    /** The chat the assistant's Continue in Delve asked for (until Dart takes it). */
    private var launchChat: String? = null

    /** The app was opened from a transfers notification (until Dart asks). */
    private var openTransfers = false
    private var pending: Intent? = null
    private val io = Executors.newSingleThreadExecutor()
    private val pdfs = PdfPages()
    private val main = Handler(Looper.getMainLooper())

    /**
     * H5a: predictive back. The activity's own FlutterFragment hands the
     * framework only "back" – never the gesture's start, progress or cancel –
     * so no page followed the finger: the same fragment, with
     * [BackGestureFragment]'s back callback.
     */
    override fun createFlutterFragment(): FlutterFragment {
        val built = super.createFlutterFragment()
        return BackGestureFragment().apply {
            arguments = Bundle(built.arguments ?: Bundle())
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "take" -> take(result)
                    else -> result.notImplemented()
                }
            }
        }
        terminal = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            TERMINAL_CHANNEL,
        ).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> result.success(startKeep(call.argument<String>("text") ?: ""))
                    "stop" -> {
                        stopService(Intent(this, TerminalKeepService::class.java))
                        result.success(null)
                    }
                    "batteryExempt" -> result.success(batteryExempt())
                    "requestBatteryExempt" -> result.success(requestBatteryExempt())
                    else -> result.notImplemented()
                }
            }
        }
        files = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            FILES_CHANNEL,
        ).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "scratchDir" -> {
                        val dir = File(cacheDir, FILES_DIR)
                        dir.mkdirs()
                        result.success(dir.absolutePath)
                    }
                    "publish" -> {
                        val path = call.argument<String>("path")
                        val name = call.argument<String>("name")
                        val mime = call.argument<String>("mime")
                        val folder = call.argument<String>("folder")
                        if (path == null || name == null) {
                            result.error("args", "path and name", null)
                        } else {
                            io.execute {
                                try {
                                    val uri = publish(File(path), name, mime, folder)
                                    main.post { result.success(uri) }
                                } catch (e: Exception) {
                                    main.post { result.error("publish", e.message ?: "$e", null) }
                                }
                            }
                        }
                    }
                    "freeFolder" -> {
                        val name = call.argument<String>("name")
                        if (name == null) {
                            result.error("args", "name", null)
                        } else {
                            io.execute {
                                try {
                                    val free = freeFolder(name)
                                    main.post { result.success(free) }
                                } catch (e: Exception) {
                                    main.post { result.error("freeFolder", e.message ?: "$e", null) }
                                }
                            }
                        }
                    }
                    "open" -> result.success(
                        openUri(call.argument<String>("uri"), call.argument<String>("mime")),
                    )
                    "share" -> {
                        val uri = call.argument<String>("uri")
                        if (uri == null) {
                            result.error("args", "uri", null)
                        } else {
                            shareUri(uri, call.argument<String>("mime"))
                            result.success(null)
                        }
                    }
                    "pdfOpen" -> {
                        val path = call.argument<String>("path")
                        if (path == null) {
                            result.error("args", "path", null)
                        } else {
                            pdfCall(result) { pdfs.open(path) }
                        }
                    }
                    "pdfRender" -> {
                        val id = call.argument<Int>("id")
                        val page = call.argument<Int>("page")
                        val width = call.argument<Int>("width")
                        if (id == null || page == null || width == null) {
                            result.error("args", "id, page and width", null)
                        } else {
                            pdfCall(result) { pdfs.render(id, page, width) }
                        }
                    }
                    "pdfClose" -> {
                        val id = call.argument<Int>("id")
                        if (id == null) {
                            result.error("args", "id", null)
                        } else {
                            pdfCall(result) { pdfs.close(id) }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
        transfers = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            TRANSFERS_CHANNEL,
        ).also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "show" -> result.success(
                        TransfersService.show(
                            this,
                            TransfersService.Progress.from(call.arguments as? Map<*, *> ?: emptyMap<String, Any>()),
                        ),
                    )
                    "stop" -> {
                        TransfersService.stop(this)
                        result.success(null)
                    }
                    "finished" -> {
                        TransfersService.finished(
                            this,
                            title = call.argument<String>("title") ?: "",
                            text = call.argument<String>("text") ?: "",
                            uri = call.argument<String>("uri"),
                            mime = call.argument<String>("mime"),
                            openLabel = call.argument<String>("open") ?: "Open",
                        )
                        result.success(null)
                    }
                    "takeOpen" -> {
                        result.success(openTransfers)
                        openTransfers = false
                    }
                    else -> result.notImplemented()
                }
            }
            TransfersService.listener = { event -> ch.invokeMethod(event, null) }
        }
        mirror = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            MIRROR_CHANNEL,
        ).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "state" -> mirrorCall(result) { mirrorState() }
                    "setEnabled" -> {
                        val on = call.argument<Boolean>("on") ?: false
                        mirrorCall(result) {
                            MirrorStore.setEnabled(this, on)
                            if (on) {
                                rebindMirror()
                            } else {
                                // the server's address and token stay here only while it is on
                                MirrorStore.clearCredentials(this)
                                mirrorStopped()
                            }
                            mirrorState()
                        }
                    }
                    "setSelected" -> {
                        val pkg = call.argument<String>("package")
                        val on = call.argument<Boolean>("on") ?: false
                        if (pkg.isNullOrEmpty()) {
                            result.error("args", "package", null)
                        } else {
                            mirrorCall(result) {
                                MirrorStore.setSelected(this, pkg, on)
                                mirrorState()
                            }
                        }
                    }
                    "setCredentials" -> {
                        val server = call.argument<String>("server")
                        val token = call.argument<String>("token")
                        if (server == null || token == null) {
                            result.error("args", "server and token", null)
                        } else {
                            mirrorCall(result) { MirrorStore.setCredentials(this, server, token) }
                        }
                    }
                    "clearCredentials" -> mirrorCall(result) {
                        MirrorStore.clearCredentials(this)
                        mirrorStopped()
                        null
                    }
                    "wipe" -> mirrorCall(result) {
                        MirrorStore.wipe(this)
                        mirrorStopped()
                        null
                    }
                    "openAccess" -> result.success(openMirrorAccess())
                    "requestBatteryExempt" -> result.success(requestBatteryExempt())
                    else -> result.notImplemented()
                }
            }
        }
        launch = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            LAUNCH_CHANNEL,
        ).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "take" -> {
                        result.success(launchChat)
                        launchChat = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
        assistant = AssistantChannel.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        haptics = HapticsChannel.attach(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    /** Runs a mirror call off the main thread (preferences, the Keystore), answers on it. */
    private fun mirrorCall(result: MethodChannel.Result, block: () -> Any?) {
        try {
            io.execute {
                try {
                    val value = block()
                    main.post { result.success(value) }
                } catch (e: Exception) {
                    main.post { result.error("mirror", e.javaClass.simpleName, null) }
                }
            }
        } catch (e: Exception) {
            // the activity is going away
            result.error("mirror", e.javaClass.simpleName, null)
        }
    }

    /** What the Mirroring page shows; no notification content in it. */
    private fun mirrorState(): Map<String, Any?> {
        val status = MirrorSender.status
        return mapOf(
            "granted" to mirrorGranted(),
            "connected" to NotificationMirrorService.connected,
            "enabled" to MirrorStore.enabled(this),
            "credentials" to MirrorStore.hasCredentials(this),
            "batteryExempt" to batteryExempt(),
            "okAt" to status.okAt,
            "failAt" to status.failAt,
            "failure" to status.failure,
            "desk" to status.desk,
            "apps" to MirrorStore.apps(this).map {
                mapOf(
                    "package" to it.pkg,
                    "label" to it.label,
                    "last" to it.last,
                    "selected" to it.selected,
                )
            },
        )
    }

    /** The user allowed NotificationMirrorService to read notifications. */
    private fun mirrorGranted(): Boolean {
        val component = NotificationMirrorService.component(this)
        if (Build.VERSION.SDK_INT >= 27) {
            return getSystemService(NotificationManager::class.java)
                .isNotificationListenerAccessGranted(component)
        }
        val listed = Settings.Secure.getString(contentResolver, "enabled_notification_listeners") ?: ""
        return listed.split(":").contains(component.flattenToString())
    }

    /** Allowed but not bound (after an update, a crash): asks the system to bind it again. */
    private fun rebindMirror() {
        if (NotificationMirrorService.connected || !mirrorGranted()) return
        try {
            NotificationListenerService.requestRebind(NotificationMirrorService.component(this))
        } catch (e: Exception) {
            // the system binds it on its own time
        }
    }

    private fun mirrorStopped() {
        MirrorSender.clear()
        NotificationMirrorService.forgetSent()
    }

    /**
     * The listener's own page in the system settings, else the list of
     * listeners; false: neither could be shown.
     */
    private fun openMirrorAccess(): Boolean {
        if (Build.VERSION.SDK_INT >= 30) {
            try {
                startActivity(
                    Intent(Settings.ACTION_NOTIFICATION_LISTENER_DETAIL_SETTINGS).putExtra(
                        Settings.EXTRA_NOTIFICATION_LISTENER_COMPONENT_NAME,
                        NotificationMirrorService.component(this).flattenToString(),
                    ),
                )
                return true
            } catch (e: Exception) {
                // fall through to the list
            }
        }
        return try {
            startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
            true
        } catch (e: Exception) {
            false
        }
    }

    /** Runs a PDF call on the PDF thread, answers on the main thread. */
    private fun pdfCall(result: MethodChannel.Result, block: () -> Any?) {
        pdfs.run(block) { outcome ->
            main.post {
                outcome.fold(
                    { result.success(if (it is Unit) null else it) },
                    { e -> result.error(PdfPages.code(e), e.message ?: "$e", null) },
                )
            }
        }
    }

    /**
     * Moves [src] into Downloads/Delve (or [folder] under it) as [name]
     * (MediaStore renames it when the name is taken) and returns the entry's
     * content URI. Pending until the copy is complete, so no half file shows
     * up in other apps.
     */
    @android.annotation.TargetApi(Build.VERSION_CODES.Q)
    private fun publish(src: File, name: String, mime: String?, folder: String?): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            throw IllegalStateException("Android 10 or newer is needed")
        }
        val resolver = contentResolver
        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, name)
            if (mime != null) put(MediaStore.Downloads.MIME_TYPE, mime)
            val under = if (folder.isNullOrEmpty()) "" else "/$folder"
            put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/Delve" + under)
            put(MediaStore.Downloads.IS_PENDING, 1)
        }
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            ?: throw IllegalStateException("MediaStore refused the entry")
        try {
            val out = resolver.openOutputStream(uri) ?: throw IllegalStateException("not writable")
            out.use { dst -> src.inputStream().use { it.copyTo(dst, 256 * 1024) } }
            values.clear()
            values.put(MediaStore.Downloads.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        } finally {
            src.delete()
        }
        return uri.toString()
    }

    /**
     * [name], or "name (2)", "name (3)"… – the first folder under
     * Downloads/Delve with none of this app's entries in it (MediaStore only
     * shows an app its own downloads without a storage permission).
     */
    @android.annotation.TargetApi(Build.VERSION_CODES.Q)
    private fun freeFolder(name: String): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return name
        val base = Environment.DIRECTORY_DOWNLOADS + "/Delve/"
        fun like(s: String) = s.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
        fun taken(candidate: String): Boolean {
            val dir = base + candidate + "/"
            contentResolver.query(
                MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                arrayOf(MediaStore.Downloads._ID),
                "${MediaStore.Downloads.RELATIVE_PATH} LIKE ? ESCAPE '\\'",
                arrayOf(like(dir) + "%"),
                null,
            )?.use { return it.count > 0 }
            return false
        }
        if (!taken(name)) return name
        var n = 2
        while (n < 1000) {
            val candidate = "$name ($n)"
            if (!taken(candidate)) return candidate
            n++
        }
        return "$name ($n)"
    }

    private fun openUri(uri: String?, mime: String?): Boolean {
        if (uri == null) return false
        val intent = Intent(Intent.ACTION_VIEW)
            .setDataAndType(Uri.parse(uri), mime ?: "*/*")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        return try {
            startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }

    /**
     * The share sheet for one of [publish]'s entries (a General export).
     * Delve itself is left out: its own "Share to Delve" would take it.
     */
    private fun shareUri(uri: String, mime: String?) {
        val content = Uri.parse(uri)
        val send = Intent(Intent.ACTION_SEND)
            .setType(mime ?: "application/octet-stream")
            .putExtra(Intent.EXTRA_STREAM, content)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        send.clipData = ClipData.newRawUri("", content)
        val chooser = Intent.createChooser(send, null)
            .putExtra(
                Intent.EXTRA_EXCLUDE_COMPONENTS,
                arrayOf<Parcelable>(ComponentName(this, MainActivity::class.java)),
            )
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        startActivity(chooser)
    }

    /** Starts (or updates the text of) the keep-alive service; false: not allowed now. */
    private fun startKeep(text: String): Boolean {
        val intent = Intent(this, TerminalKeepService::class.java)
            .setAction(TerminalKeepService.ACTION_START)
            .putExtra(TerminalKeepService.EXTRA_TEXT, text)
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun batteryExempt(): Boolean {
        val power = getSystemService(Context.POWER_SERVICE) as PowerManager
        return power.isIgnoringBatteryOptimizations(packageName)
    }

    /** The system dialog that exempts Delve; false: it could not be shown. */
    @android.annotation.SuppressLint("BatteryLife")
    private fun requestBatteryExempt(): Boolean {
        if (batteryExempt()) return true
        return try {
            startActivity(
                Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                    .setData(Uri.parse("package:$packageName")),
            )
            true
        } catch (e: Exception) {
            false
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) {
            // copies of earlier shares and leftovers of downloads; the
            // executor runs this before any take
            io.execute {
                File(cacheDir, SHARED_DIR).deleteRecursively()
                File(cacheDir, FILES_DIR).deleteRecursively()
            }
            keep(intent)
            if (intent?.action == TransfersService.ACTION_OPEN) openTransfers = true
            launchChat = chatOf(intent)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (keep(intent)) channel?.invokeMethod("changed", null)
        if (intent.action == TransfersService.ACTION_OPEN) {
            val ch = transfers
            if (ch == null) openTransfers = true else ch.invokeMethod("open", null)
        }
        chatOf(intent)?.let { id ->
            val ch = launch
            if (ch == null) launchChat = id else ch.invokeMethod("openChat", id)
        }
    }

    /** The assistant's Continue in Delve (V): the chat to open; not when replayed from the recents. */
    private fun chatOf(intent: Intent?): String? {
        if (intent == null) return null
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return null
        return intent.getStringExtra(EXTRA_OPEN_CHAT)?.trim()?.takeIf { it.isNotEmpty() }
    }

    override fun onDestroy() {
        channel?.setMethodCallHandler(null)
        terminal?.setMethodCallHandler(null)
        files?.setMethodCallHandler(null)
        transfers?.setMethodCallHandler(null)
        mirror?.setMethodCallHandler(null)
        launch?.setMethodCallHandler(null)
        assistant?.setMethodCallHandler(null)
        haptics?.setMethodCallHandler(null)
        // the transfers run in this activity's Flutter engine, which goes too
        TransfersService.listener = null
        TransfersService.stop(this)
        io.shutdown()
        pdfs.shutdown()
        super.onDestroy()
    }

    /** A share intent, not one replayed from the recents screen. */
    private fun keep(intent: Intent?): Boolean {
        if (intent == null) return false
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return false
        if (intent.action != Intent.ACTION_SEND && intent.action != Intent.ACTION_SEND_MULTIPLE) {
            return false
        }
        pending = intent
        return true
    }

    private fun take(result: MethodChannel.Result) {
        val intent = pending
        pending = null
        if (intent == null) {
            result.success(null)
            return
        }
        io.execute {
            val payload: Map<String, Any?> = try {
                read(intent)
            } catch (e: Exception) {
                mapOf("files" to emptyList<Any>(), "text" to null, "skipped" to 0, "failed" to 1)
            }
            main.post { result.success(payload) }
        }
    }

    private fun read(intent: Intent): Map<String, Any?> {
        // content:// only: a file:// path could point into this app's own data
        val uris = streams(intent).filter { it.scheme == "content" }.distinct()
        val files = mutableListOf<Map<String, Any?>>()
        var failed = 0
        for (uri in uris.take(MAX_FILES)) {
            try {
                files.add(copy(uri, intent.type))
            } catch (e: Exception) {
                failed++
            }
        }
        return mapOf(
            "files" to files,
            "text" to text(intent),
            "skipped" to (uris.size - MAX_FILES).coerceAtLeast(0),
            "failed" to failed,
        )
    }

    private fun streams(intent: Intent): List<Uri> {
        val out = mutableListOf<Uri>()
        if (intent.action == Intent.ACTION_SEND_MULTIPLE) {
            val list: List<Uri>? = if (Build.VERSION.SDK_INT >= 33) {
                intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM)
            }
            if (list != null) out.addAll(list)
        } else {
            val one: Uri? = if (Build.VERSION.SDK_INT >= 33) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(Intent.EXTRA_STREAM)
            }
            if (one != null) out.add(one)
        }
        // some apps only fill the clip data
        if (out.isEmpty()) {
            val clip = intent.clipData
            if (clip != null) {
                for (i in 0 until clip.itemCount) {
                    val u = clip.getItemAt(i).uri
                    if (u != null) out.add(u)
                }
            }
        }
        return out
    }

    /** Subject and text; a link shared from a browser comes with its title. */
    private fun text(intent: Intent): String? {
        val body = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.trim().orEmpty()
        val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT)?.trim().orEmpty()
        val joined = when {
            body.isEmpty() -> subject
            subject.isEmpty() || body.contains(subject) -> body
            else -> "$subject\n$body"
        }
        return joined.ifEmpty { null }
    }

    /** Copies one shared item; over the size cap only its name and size. */
    private fun copy(uri: Uri, intentType: String?): Map<String, Any?> {
        val resolver = contentResolver
        var displayName: String? = null
        var declared: Long? = null
        resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null)
            ?.use { c ->
                if (c.moveToFirst()) {
                    val n = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    val s = c.getColumnIndex(OpenableColumns.SIZE)
                    if (n >= 0 && !c.isNull(n)) displayName = c.getString(n)
                    if (s >= 0 && !c.isNull(s)) declared = c.getLong(s)
                }
            }
        val mime = resolver.getType(uri) ?: intentType?.takeIf { !it.contains('*') }
        val name = safeName(displayName ?: uri.lastPathSegment, mime)
        val cap = if (mime?.startsWith("image/") == true) MAX_IMAGE_COPY else MAX_FILE_COPY
        val known = declared ?: 0L
        if (known > cap) {
            return mapOf("name" to name, "mime" to mime, "size" to known, "path" to null)
        }
        val dir = File(File(cacheDir, SHARED_DIR), UUID.randomUUID().toString())
        if (!dir.mkdirs()) throw IllegalStateException("no cache dir")
        val out = File(dir, name)
        var copied = 0L
        val input = resolver.openInputStream(uri) ?: throw IllegalStateException("unreadable")
        input.use { src ->
            out.outputStream().use { dst ->
                val buf = ByteArray(64 * 1024)
                while (true) {
                    val n = src.read(buf)
                    if (n < 0) break
                    copied += n
                    if (copied > cap) break
                    dst.write(buf, 0, n)
                }
            }
        }
        if (copied > cap) {
            dir.deleteRecursively()
            return mapOf("name" to name, "mime" to mime, "size" to copied, "path" to null)
        }
        return mapOf("name" to name, "mime" to mime, "size" to copied, "path" to out.absolutePath)
    }

    /** The last path part, without control characters or leading dots; an extension from the type when it has none. */
    private fun safeName(raw: String?, mime: String?): String {
        var n = (raw ?: "").substringAfterLast('/')
            .filter { it >= ' ' && it != '\u007f' }
            .trim()
            .trimStart('.')
        if (n.length > 120) n = n.takeLast(120)
        if (n.isEmpty()) n = "shared"
        if (!n.contains('.') && mime != null) {
            val ext = MimeTypeMap.getSingleton().getExtensionFromMimeType(mime)
            if (ext != null) n = "$n.$ext"
        }
        return n
    }

    companion object {
        private const val CHANNEL = "hu.csakos.delve/share"
        private const val TERMINAL_CHANNEL = "hu.csakos.delve/terminal"
        private const val FILES_CHANNEL = "hu.csakos.delve/files"
        private const val TRANSFERS_CHANNEL = "hu.csakos.delve/transfers"
        private const val MIRROR_CHANNEL = "hu.csakos.delve/mirror"

        /** The Linux runner's name too (`lib/app/launch.dart`). */
        private const val LAUNCH_CHANNEL = "delve/launch"

        /** AssistActivity's Continue in Delve: the chat id to open. */
        const val EXTRA_OPEN_CHAT = "hu.csakos.delve.OPEN_CHAT"
        private const val FILES_DIR = "files"
        private const val SHARED_DIR = "shared"

        /** Attachments per message (decision 336). */
        private const val MAX_FILES = 4

        /** Files over this are not copied (the server takes 20 MiB). */
        private const val MAX_FILE_COPY = 20L * 1024 * 1024

        /** Photos are resized on the phone, so a larger original is fine. */
        private const val MAX_IMAGE_COPY = 64L * 1024 * 1024
    }
}
