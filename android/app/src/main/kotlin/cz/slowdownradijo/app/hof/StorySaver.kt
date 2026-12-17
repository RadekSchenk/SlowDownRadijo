package cz.slowdownradijo.app.hof

import android.Manifest
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CheckCircleOutline
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.ErrorOutline
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.core.content.ContextCompat
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.analytics.AnalyticsEvent
import cz.slowdownradijo.app.app
import cz.slowdownradijo.app.l10n.LocalAppLanguage
import cz.slowdownradijo.app.ui.components.ToastCenter
import kotlinx.coroutines.launch
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean

private val saving = AtomicBoolean(false)

/**
 * Saving a winner's story: [award] under [name]. "Ukládám story…", the video rendered
 * and put in the gallery, then "Story je v Galerii." or what went wrong. Android 8–9
 * ask for storage first. [source] (`congrats`, `profile`, `chat`) goes to analytics.
 */
@Composable
fun rememberStorySaver(source: String): (HofAward, String) -> Unit {
    val context = LocalContext.current
    val app = context.app
    val english = LocalAppLanguage.current.isEnglish
    var waiting by remember { mutableStateOf<Pair<HofAward, String>?>(null) }

    fun toast(text: Int, icon: androidx.compose.ui.graphics.vector.ImageVector) =
        ToastCenter.show(ToastCenter.Toast(icon, context.getString(text)))

    fun start(award: HofAward, name: String) {
        val kind = award.type ?: return
        if (!saving.compareAndSet(false, true)) return
        toast(R.string.hofStorySaving, Icons.Rounded.Download)
        val texts = StoryTexts.of(context, english, kind, award.day, award.value, name)
        val savedText = context.getString(R.string.hofStorySaved)
        val failedText = context.getString(R.string.hofStorySaveFailed)
        app.scope.launch {
            val file = File(app.cacheDir, "story-${System.currentTimeMillis()}.mp4")
            try {
                StoryVideo.render(StoryRenderer(app, texts, HofColors.of(kind)), file)
                StoryVideo.saveToGallery(app, file, StoryVideo.fileName(kind, award.day)) ?: throw StoryVideo.Failure.Failed()
                ToastCenter.show(ToastCenter.Toast(Icons.Rounded.CheckCircleOutline, savedText))
                app.analytics.track(AnalyticsEvent.HallOfFameStorySaved(kind.id, source))
            } catch (_: Exception) {
                ToastCenter.show(ToastCenter.Toast(Icons.Rounded.ErrorOutline, failedText))
            } finally {
                file.delete()
                saving.set(false)
            }
        }
    }

    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        val pending = waiting
        waiting = null
        if (granted && pending != null) start(pending.first, pending.second)
        else if (!granted) toast(R.string.hofStoryNoAccess, Icons.Rounded.ErrorOutline)
    }

    return { award, name ->
        @Suppress("DEPRECATION")
        val storage = Manifest.permission.WRITE_EXTERNAL_STORAGE
        if (StoryVideo.needsStoragePermission && ContextCompat.checkSelfPermission(context, storage) != PackageManager.PERMISSION_GRANTED) {
            waiting = award to name
            permission.launch(storage)
        } else {
            start(award, name)
        }
    }
}
