package cz.slowdownradijo.app.data

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.io.File

/** A change on the server reaches the app without a new version, and stays without a connection. */
@RunWith(RobolectricTestRunner::class)
class RerunsRefreshTest {
    private val context: Context = ApplicationProvider.getApplicationContext()
    private val bonus = "bonus-beats-s-dj-larose"
    private val thursday = Reruns.Slot(5, "05:00")
    private val changed = """{"rules": [{"show": "$bonus", "premiere": {"start": "17:00", "weekday": 2}, "reruns": [{"start": "06:00", "weekday": 5}]}]}"""

    @After fun bundledAgain() {
        File(context.cacheDir, "reruns-web.json").delete()
        Reruns.load(context)
    }

    @Test fun aChangeOnTheServer() = runTest {
        Reruns.load(context)
        assertEquals(Airing.RERUN, Reruns.shared.airing(bonus, thursday))
        Reruns.refresh(context) { changed }
        assertNull(Reruns.shared.airing(bonus, thursday))
        // The next start, offline.
        Reruns.shared = Reruns()
        Reruns.load(context)
        assertEquals(Airing.RERUN, Reruns.shared.airing(bonus, Reruns.Slot(5, "06:00")))
        // Asked again only after a while.
        Reruns.refresh(context) { error("too soon") }
    }
}
