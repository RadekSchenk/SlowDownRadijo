package cz.slowdownradijo.app.account

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.auth.Auth
import io.github.jan.supabase.auth.MemoryCodeVerifierCache
import io.github.jan.supabase.auth.MemorySessionManager
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.auth.user.UserSession
import io.github.jan.supabase.createSupabaseClient
import kotlinx.coroutines.runBlocking
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test
import org.junit.runner.RunWith

/**
 * The listener stays signed in while the radio plays in the background (1.4.1): a stats
 * upload never makes a new anonymous user while a session is kept on the phone.
 */
@RunWith(AndroidJUnit4::class)
class SupabaseSessionTest {
    private val context: Context = ApplicationProvider.getApplicationContext()
    private val server = MockWebServer().apply { start() }

    @After fun tearDown() = server.shutdown()

    private fun client(): SupabaseClient = createSupabaseClient(server.url("/").toString().trimEnd('/'), "anon") {
        install(Auth) {
            sessionManager = MemorySessionManager()
            codeVerifierCache = MemoryCodeVerifierCache()
            autoLoadFromStorage = false
            alwaysAutoRefresh = false
            enableLifecycleCallbacks = false
        }
    }

    private fun provider(supabase: SupabaseClient) =
        SupabaseSessionProvider(supabase, context.getSharedPreferences("test-stats-session", Context.MODE_PRIVATE))

    @Test
    fun theAppKeepsTheSessionInTheBackground() {
        assertFalse(createAppSupabase(context).auth.config.enableLifecycleCallbacks)
    }

    @Test
    fun aKeptSessionIsUsedInsteadOfANewAnonymousUser() = runBlocking {
        val supabase = client()
        supabase.auth.awaitInitialization()
        // Kept on the phone, but not the SDK's current session (as in the background before 1.4.1).
        supabase.auth.sessionManager.saveSession(UserSession("signed-in", "refresh", expiresIn = 3600, tokenType = "bearer"))

        assertEquals("signed-in", provider(supabase).accessToken(createAnonymous = true))
        assertEquals(0, server.requestCount)
    }

    @Test
    fun withNothingKeptTheFirstUploadMakesAnAnonymousUser() = runBlocking {
        server.enqueue(MockResponse().setHeader("Content-Type", "application/json").setBody(
            """{"access_token":"anonymous","token_type":"bearer","expires_in":3600,"refresh_token":"r",
               "user":{"id":"00000000-0000-0000-0000-000000000001","aud":"authenticated","is_anonymous":true}}""",
        ))
        val supabase = client()

        assertEquals("anonymous", provider(supabase).accessToken(createAnonymous = true))
        assertEquals("/auth/v1/signup", server.takeRequest().requestUrl?.encodedPath)
    }
}
