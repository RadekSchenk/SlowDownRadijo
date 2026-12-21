package cz.slowdownradijo.app.hof

import android.content.ContentValues
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.compose.ui.graphics.toArgb
import androidx.core.content.res.ResourcesCompat
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.l10n.L10nLogic
import cz.slowdownradijo.app.stats.StatsFormat
import cz.slowdownradijo.app.ui.theme.Theme
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileInputStream
import kotlin.math.max
import kotlin.math.min

/**
 * The words on a story, resolved in the app's language (pass the app's language
 * context, `LocalContext` in a composable).
 */
data class StoryTexts(
    val kicker: String,
    val line1: String,
    val line2: String,
    val medalKicker: String,
    val medalBig: String,
    val name: String,
    val detail: String,
    val domain: String,
) {
    companion object {
        fun of(context: Context, english: Boolean, kind: HofKind, period: java.time.LocalDate, value: Long, name: String): StoryTexts {
            val title = context.getString(
                when (kind) {
                    HofKind.LISTENER_MONTH -> R.string.hofListenerOfMonth
                    HofKind.CHAT_MONTH -> R.string.hofChatterOfMonth
                    HofKind.LISTENER_YEAR -> R.string.hofListenerOfYear
                    HofKind.CHAT_YEAR -> R.string.hofChatterOfYear
                }
            )
            // "Posluchač / měsíce" on two lines.
            val space = title.indexOf(' ')
            val periodText = if (kind.isYear) context.getString(R.string.hofYearPeriod, period.year).replaceFirstChar { it.uppercase() }
            else "${L10nLogic.hofMonth(english, period.monthValue, genitive = false).replaceFirstChar { it.uppercase() }} ${period.year}"
            val amount = if (kind.isListening) context.getString(R.string.statsWithRadio, hoursText(english, value))
            else "${StatsFormat.number(english, value.toInt())} ${L10nLogic.memberMessages(english, value.toInt())}"
            return StoryTexts(
                kicker = context.getString(R.string.hofTitle).uppercase(),
                line1 = (if (space > 0) title.substring(0, space) else title).uppercase(),
                line2 = (if (space > 0) title.substring(space + 1) else "").uppercase(),
                medalKicker = context.getString(
                    when (kind) {
                        HofKind.LISTENER_MONTH -> R.string.hofMedalMonth
                        HofKind.CHAT_MONTH -> R.string.hofMedalChat
                        else -> R.string.hofMedalYear
                    }
                ),
                medalBig = if (kind.isYear) "${period.year}" else "#1",
                name = name,
                detail = "$periodText · $amount",
                domain = context.getString(R.string.hofStoryDomain),
            )
        }
    }
}

/**
 * The story (Story.dc.html) drawn frame by frame on a 360 × 640 design scaled to the
 * video: brand purple, the logo with its shine, the slanted "SÍŇ SLÁVY / POSLUCHAČ
 * MĚSÍCE" rising in, the medal popping in and catching the light, the name and the
 * period, SLOWDOWNRADIJO.CZ at the bottom. [draw] at [time] seconds into the video.
 */
class StoryRenderer(context: Context, private val texts: StoryTexts, private val colors: HofColors) {
    private val extraBold = font(context, R.font.manrope_extrabold, Typeface.BOLD)
    private val bold = font(context, R.font.manrope_bold, Typeface.BOLD)
    private val logo: Bitmap? = BitmapFactory.decodeResource(context.resources, R.drawable.brand_logo)
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)

    private fun font(context: Context, id: Int, fallback: Int): Typeface =
        runCatching { ResourcesCompat.getFont(context, id) }.getOrNull() ?: Typeface.create(Typeface.SANS_SERIF, fallback)

    fun draw(canvas: Canvas, time: Double) {
        val scale = canvas.width / W
        canvas.save()
        canvas.scale(scale, scale)
        drawBackground(canvas)
        drawLogo(canvas, shine(time, 0.8, 1.5))

        // The middle group between the logo and the footer, spaced evenly (justify-content: space-between).
        val logoBottom = TOP + LOGO_H
        val footerTop = H - BOTTOM - 20f
        val top = logoBottom + (footerTop - logoBottom - GROUP_H) / 2

        // Headline: rises in at 0.1 s, at −4°.
        val headline = ease((time - 0.1) / 0.7)
        canvas.save()
        canvas.translate(0f, (1 - headline) * 24f)
        canvas.rotate(-4f, W / 2, top + 44f)
        text(canvas, texts.kicker, W / 2, top + 13f, 13f, extraBold, Theme.sunYellow.toArgb(), headline, spacing = 2.5f)
        text(canvas, texts.line1, W / 2, top + 13f + 4f + 32f, 34f, extraBold, WHITE, headline, spacing = -0.8f)
        if (texts.line2.isNotEmpty()) text(canvas, texts.line2, W / 2, top + 13f + 4f + 32f + 34f, 34f, extraBold, WHITE, headline, spacing = -0.8f)
        canvas.restore()

        // Medal: pops in at 0.4 s, the band sweeps it at 1.6 s.
        val medalTop = top + 88f + 18f + 4f
        drawMedal(canvas, W / 2, medalTop + MEDAL_H / 2, time - 0.4, shine(time, 1.6, 1.5))

        // Name and period: rise in at 0.9 s.
        val lower = ease((time - 0.9) / 0.7)
        val nameTop = medalTop + MEDAL_H + 18f
        canvas.save()
        canvas.translate(0f, (1 - lower) * 24f)
        text(canvas, texts.name, W / 2, nameTop + 30f, fitSize(texts.name, 30f, extraBold, W - 56f), extraBold, WHITE, lower, spacing = -0.4f)
        text(canvas, texts.detail, W / 2, nameTop + 30f + 10f + 15f, 15f, bold, LILAC, lower)
        canvas.restore()

        drawFooter(canvas)
        canvas.restore()
    }

    private fun drawBackground(canvas: Canvas) {
        canvas.drawColor(Theme.brandPurple.toArgb())
        paint.reset(); paint.isAntiAlias = true
        paint.style = Paint.Style.STROKE
        paint.color = 0xFF3A2F75.toInt()
        paint.strokeWidth = 90f
        canvas.drawLine(-20f, 560f, 380f, 470f, paint)
        paint.color = Theme.sunYellow.toArgb()
        paint.strokeWidth = 4f
        canvas.drawLine(0f, 120f, 70f, 110f, paint)
        canvas.drawLine(290f, 600f, 360f, 590f, paint)
        paint.style = Paint.Style.FILL
    }

    private fun drawLogo(canvas: Canvas, shine: Float) {
        val bitmap = logo ?: return
        val rect = RectF((W - LOGO_W) / 2, TOP, (W + LOGO_W) / 2, TOP + LOGO_H)
        val layer = canvas.saveLayer(rect, null)
        paint.reset(); paint.isAntiAlias = true; paint.isFilterBitmap = true
        canvas.drawBitmap(bitmap, null, rect, paint)
        if (shine > 0f && shine < 1f) {
            // Only the sun's stripes: kept within the sun, drawn where the logo is.
            val sun = RectF(rect.left + 0.378f * LOGO_W, rect.top + 0.069f * LOGO_H, rect.left + 0.636f * LOGO_W, rect.top + 0.384f * LOGO_H)
            canvas.save()
            canvas.clipRect(sun)
            paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_ATOP)
            drawBand(canvas, sun, shine, 1f)
            paint.xfermode = null
            canvas.restore()
        }
        canvas.restoreToCount(layer)
    }

    private fun drawBand(canvas: Canvas, area: RectF, progress: Float, alpha: Float) {
        val band = area.width() * 0.7f
        val left = area.left - band + progress * (area.width() + band)
        paint.shader = LinearGradient(
            left, 0f, left + band, 0f,
            intArrayOf(0x00FFD66B, 0xD9FFD66B.toInt(), 0xF2FFF6DC.toInt(), 0xD9FFD66B.toInt(), 0x00FFD66B),
            floatArrayOf(0f, 0.3f, 0.5f, 0.7f, 1f), Shader.TileMode.CLAMP,
        )
        paint.alpha = (alpha * 255).toInt()
        canvas.drawRect(left, area.top, left + band, area.bottom, paint)
        paint.shader = null
        paint.alpha = 255
    }

    private fun hexagon(points: FloatArray, left: Float, top: Float, w: Float, h: Float) = Path().apply {
        for (i in points.indices step 2) {
            val x = left + points[i] / 96f * w
            val y = top + points[i + 1] / 104f * h
            if (i == 0) moveTo(x, y) else lineTo(x, y)
        }
        close()
    }

    private fun drawMedal(canvas: Canvas, cx: Float, cy: Float, since: Double, shine: Float) {
        // pop: scale .5 rotate −8° → 1.07 rotate 2° (70 %) → 1, fading in.
        val u = (since / 0.8).coerceIn(0.0, 1.0)
        if (u <= 0.0) return
        val (s, r) = if (u < 0.7) {
            val k = easeOutBack(u / 0.7)
            (0.5 + 0.57 * k) to (-8 + 10 * k)
        } else {
            val k = (u - 0.7) / 0.3
            (1.07 - 0.07 * k) to (2 - 2 * k)
        }
        val opacity = min(1.0, u / 0.7).toFloat()
        val left = cx - MEDAL_W / 2
        val top = cy - MEDAL_H / 2
        val layer = canvas.saveLayerAlpha(RectF(left - 20, top - 20, left + MEDAL_W + 20, top + MEDAL_H + 20), (opacity * 255).toInt())
        canvas.rotate(r.toFloat(), cx, cy)
        canvas.scale(s.toFloat(), s.toFloat(), cx, cy)
        val outer = hexagon(floatArrayOf(48f, 4f, 86f, 26f, 86f, 78f, 48f, 100f, 10f, 78f, 10f, 26f), left, top, MEDAL_W, MEDAL_H)
        paint.reset(); paint.isAntiAlias = true
        paint.color = colors.fill.toArgb()
        canvas.drawPath(outer, paint)
        paint.style = Paint.Style.STROKE
        paint.color = colors.ring.toArgb()
        paint.strokeWidth = 2.5f * MEDAL_W / 96f
        canvas.drawPath(hexagon(floatArrayOf(48f, 12f, 79f, 30f, 79f, 74f, 48f, 92f, 17f, 74f, 17f, 30f), left, top, MEDAL_W, MEDAL_H), paint)
        paint.alpha = (0.45f * 255).toInt()
        paint.strokeWidth = 1f * MEDAL_W / 96f
        canvas.drawPath(hexagon(floatArrayOf(48f, 19f, 73f, 33.5f, 73f, 70.5f, 48f, 85f, 23f, 70.5f, 23f, 33.5f), left, top, MEDAL_W, MEDAL_H), paint)
        paint.style = Paint.Style.FILL
        paint.alpha = 255
        val ink = colors.ink.toArgb()
        text(canvas, texts.medalKicker, cx, cy - 6f, 12f, extraBold, ink, 1f, spacing = 1.5f)
        text(canvas, texts.medalBig, cx, cy + 22f, 26f, extraBold, ink, 1f)
        if (shine > 0f && shine < 1f) {
            canvas.save()
            canvas.clipPath(outer)
            drawBand(canvas, RectF(left, top, left + MEDAL_W, top + MEDAL_H), shine, 0.55f)
            canvas.restore()
        }
        canvas.restoreToCount(layer)
    }

    private fun drawFooter(canvas: Canvas) {
        val baseline = H - BOTTOM - 5f
        paint.reset(); paint.isAntiAlias = true
        paint.typeface = extraBold
        paint.textSize = 14f
        paint.letterSpacing = 1.5f / 14f
        paint.textAlign = Paint.Align.LEFT
        val width = paint.measureText(texts.domain)
        val total = 30f + 10f + width + 10f + 30f
        var x = (W - total) / 2
        paint.color = Theme.sunYellow.toArgb()
        canvas.drawRect(x, baseline - 6.5f, x + 30f, baseline - 3.5f, paint)
        x += 40f
        paint.color = WHITE
        canvas.drawText(texts.domain, x, baseline, paint)
        x += width + 10f
        paint.color = Theme.sunYellow.toArgb()
        canvas.drawRect(x, baseline - 6.5f, x + 30f, baseline - 3.5f, paint)
    }

    /** Centred text on a baseline. */
    private fun text(canvas: Canvas, value: String, cx: Float, baseline: Float, size: Float, face: Typeface, color: Int, alpha: Float, spacing: Float = 0f) {
        if (alpha <= 0f) return
        paint.reset(); paint.isAntiAlias = true
        paint.typeface = face
        paint.textSize = size
        paint.letterSpacing = spacing / size
        paint.color = color
        paint.alpha = (alpha.coerceIn(0f, 1f) * (color ushr 24)).toInt()
        paint.textAlign = Paint.Align.CENTER
        canvas.drawText(value, cx, baseline, paint)
    }

    /** A long nickname gets smaller rather than cut. */
    private fun fitSize(value: String, size: Float, face: Typeface, width: Float): Float {
        paint.reset(); paint.typeface = face; paint.textSize = size
        val measured = paint.measureText(value)
        return if (measured <= width) size else max(16f, size * width / measured)
    }

    private fun shine(time: Double, delay: Double, sweep: Double): Float {
        val u = (time - delay) / sweep
        if (u <= 0 || u >= 1) return 0f
        return cz.slowdownradijo.app.ui.components.smooth(u).toFloat()
    }

    companion object {
        const val W = 360f
        const val H = 640f
        private const val TOP = 72f
        private const val BOTTOM = 104f
        private const val LOGO_W = 84f
        private const val LOGO_H = 70f
        private const val MEDAL_W = 112f
        private const val MEDAL_H = 122f
        /** Headline 88, gap 18 + 4, medal, gap 18, name and period 65. */
        private const val GROUP_H = 88f + 22f + MEDAL_H + 18f + 65f
        private const val WHITE = -0x1
        private val LILAC = Theme.hofLabel.toArgb()

        private fun ease(u: Double): Float {
            val x = u.coerceIn(0.0, 1.0)
            return (1 - (1 - x) * (1 - x) * (1 - x)).toFloat()
        }

        private fun easeOutBack(u: Double): Double {
            val c1 = 1.70158
            val c3 = c1 + 1
            val x = u - 1
            return 1 + c3 * x * x * x + c1 * x * x
        }
    }
}

/**
 * The story as a short vertical video: about 6 s at 30 fps, H.264 in an MP4, then into
 * the gallery (Movies). As `StoryVideo.swift`.
 */
object StoryVideo {
    const val FPS = 30
    const val SECONDS = 6
    private const val MIME = MediaFormat.MIMETYPE_VIDEO_AVC

    sealed class Failure(message: String) : Exception(message) {
        class NoAccess : Failure("no access")
        class Failed(cause: Throwable? = null) : Failure("failed: $cause")
    }

    /** The largest of 1080 × 1920 and 720 × 1280 the phone's encoder takes. */
    private fun size(): Pair<Int, Int> {
        val codecs = MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos.filter { info -> info.isEncoder && info.supportedTypes.any { it.equals(MIME, true) } }
        for ((w, h) in listOf(1080 to 1920, 720 to 1280)) {
            if (codecs.any { runCatching { it.getCapabilitiesForType(MIME).videoCapabilities?.isSizeSupported(w, h) == true }.getOrDefault(false) }) return w to h
        }
        return 720 to 1280
    }

    /** Renders the video into [out]. */
    suspend fun render(renderer: StoryRenderer, out: File) = withContext(Dispatchers.Default) {
        val (width, height) = size()
        val format = MediaFormat.createVideoFormat(MIME, width, height).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
            setInteger(MediaFormat.KEY_BIT_RATE, if (width >= 1080) 8_000_000 else 5_000_000)
            setInteger(MediaFormat.KEY_FRAME_RATE, FPS)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        }
        val codec = MediaCodec.createEncoderByType(MIME)
        val muxer = MediaMuxer(out.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val pixels = IntArray(width * height)
        val info = MediaCodec.BufferInfo()
        var track = -1
        var muxing = false
        try {
            codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            codec.start()
            val frames = FPS * SECONDS
            var frame = 0
            var inputDone = false
            var outputDone = false
            while (!outputDone) {
                if (!inputDone) {
                    val index = codec.dequeueInputBuffer(10_000)
                    if (index >= 0) {
                        val pts = frame * 1_000_000L / FPS
                        if (frame == frames) {
                            codec.queueInputBuffer(index, 0, 0, pts, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            inputDone = true
                        } else {
                            renderer.draw(canvas, frame.toDouble() / FPS)
                            bitmap.getPixels(pixels, 0, width, 0, 0, width, height)
                            val image = codec.getInputImage(index) ?: throw IllegalStateException("no input image")
                            writeYuv(pixels, width, height, image)
                            codec.queueInputBuffer(index, 0, width * height * 3 / 2, pts, 0)
                            frame++
                        }
                    }
                }
                while (true) {
                    val index = codec.dequeueOutputBuffer(info, if (inputDone) 10_000 else 0)
                    when {
                        index == MediaCodec.INFO_TRY_AGAIN_LATER -> break
                        index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            track = muxer.addTrack(codec.outputFormat)
                            muxer.start()
                            muxing = true
                        }
                        index >= 0 -> {
                            val buffer = codec.getOutputBuffer(index)
                            if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0) info.size = 0
                            if (info.size > 0 && buffer != null && muxing) {
                                buffer.position(info.offset)
                                buffer.limit(info.offset + info.size)
                                muxer.writeSampleData(track, buffer, info)
                            }
                            codec.releaseOutputBuffer(index, false)
                            if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                                outputDone = true
                                break
                            }
                        }
                    }
                }
            }
        } finally {
            runCatching { codec.stop() }
            runCatching { codec.release() }
            runCatching { if (muxing) muxer.stop() }
            runCatching { muxer.release() }
            bitmap.recycle()
        }
    }

    /** ARGB to the encoder's YUV 4:2:0 (BT.601, video range), whatever its planes' layout. */
    private fun writeYuv(argb: IntArray, width: Int, height: Int, image: android.media.Image) {
        val planes = image.planes
        val y = planes[0]
        val yBuffer = y.buffer
        val row = ByteArray(width)
        for (j in 0 until height) {
            val base = j * width
            for (i in 0 until width) {
                val c = argb[base + i]
                val r = (c shr 16) and 0xFF
                val g = (c shr 8) and 0xFF
                val b = c and 0xFF
                row[i] = (((66 * r + 129 * g + 25 * b + 128) shr 8) + 16).toByte()
            }
            if (y.pixelStride == 1) {
                yBuffer.position(j * y.rowStride)
                yBuffer.put(row, 0, width)
            } else {
                for (i in 0 until width) yBuffer.put(j * y.rowStride + i * y.pixelStride, row[i])
            }
        }
        val u = planes[1]
        val v = planes[2]
        for (j in 0 until height / 2) {
            for (i in 0 until width / 2) {
                val c = argb[(j * 2) * width + i * 2]
                val r = (c shr 16) and 0xFF
                val g = (c shr 8) and 0xFF
                val b = c and 0xFF
                val uValue = (((-38 * r - 74 * g + 112 * b + 128) shr 8) + 128).toByte()
                val vValue = (((112 * r - 94 * g - 18 * b + 128) shr 8) + 128).toByte()
                u.buffer.put(j * u.rowStride + i * u.pixelStride, uValue)
                v.buffer.put(j * v.rowStride + i * v.pixelStride, vValue)
            }
        }
    }

    /** Whether saving needs WRITE_EXTERNAL_STORAGE first (Android 8–9). */
    val needsStoragePermission: Boolean get() = Build.VERSION.SDK_INT < Build.VERSION_CODES.Q

    /** Copies [file] into the gallery (Movies/Slow Down Radijo). */
    suspend fun saveToGallery(context: Context, file: File, displayName: String): Uri? = withContext(Dispatchers.IO) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = context.contentResolver
            val values = ContentValues().apply {
                put(MediaStore.Video.Media.DISPLAY_NAME, displayName)
                put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
                put(MediaStore.Video.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MOVIES}/$FOLDER")
                put(MediaStore.Video.Media.IS_PENDING, 1)
            }
            val uri = resolver.insert(MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY), values) ?: return@withContext null
            try {
                resolver.openOutputStream(uri)?.use { out -> FileInputStream(file).use { it.copyTo(out) } } ?: throw IllegalStateException("no stream")
                resolver.update(uri, ContentValues().apply { put(MediaStore.Video.Media.IS_PENDING, 0) }, null, null)
                uri
            } catch (e: Exception) {
                resolver.delete(uri, null, null)
                throw e
            }
        } else {
            @Suppress("DEPRECATION")
            val folder = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MOVIES), FOLDER).apply { mkdirs() }
            val target = File(folder, displayName)
            file.copyTo(target, overwrite = true)
            MediaScannerConnection.scanFile(context, arrayOf(target.absolutePath), arrayOf("video/mp4"), null)
            Uri.fromFile(target)
        }
    }

    private const val FOLDER = "Slow Down Radijo"

    /** "slowdownradijo-posluchac-2026-11.mp4" */
    fun fileName(kind: HofKind, period: java.time.LocalDate): String {
        val part = if (kind.isYear) "${period.year}" else "%d-%02d".format(period.year, period.monthValue)
        return "slowdownradijo-${kind.id.replace('_', '-')}-$part.mp4"
    }
}
