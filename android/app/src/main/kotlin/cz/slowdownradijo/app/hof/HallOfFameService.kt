package cz.slowdownradijo.app.hof

import android.content.SharedPreferences
import cz.slowdownradijo.app.account.AccountError
import cz.slowdownradijo.app.account.AccountService
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.postgrest.postgrest
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.flow.launchIn
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.onEach
import kotlinx.coroutines.launch
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import java.time.Instant

/**
 * Síň slávy (1.7), as `HallOfFameService.swift`: the winners for everyone, the signed-in
 * listener's own awards and races, the switch to hide from it, the chat's cards and
 * badges, and the congratulation sheet once per award (remembered on this phone).
 */
class HallOfFameService(
    private val supabase: SupabaseClient,
    private val account: AccountService,
    private val prefs: SharedPreferences,
    private val scope: CoroutineScope,
    private val now: () -> Instant = Instant::now,
) {
    private val _hall = MutableStateFlow<HallOfFame?>(null)
    /** Everyone's winners; null until loaded. */
    val hall: StateFlow<HallOfFame?> = _hall.asStateFlow()
    private val _loadFailed = MutableStateFlow(false)
    val loadFailed: StateFlow<Boolean> = _loadFailed.asStateFlow()

    private val _mine = MutableStateFlow<MyHallOfFame?>(null)
    /** The signed-in listener's awards and races; null signed out or not loaded. */
    val mine: StateFlow<MyHallOfFame?> = _mine.asStateFlow()

    private val _congratulation = MutableStateFlow<HofAward?>(null)
    /** A 1st place to congratulate on (the sheet on opening the app). */
    val congratulation: StateFlow<HofAward?> = _congratulation.asStateFlow()

    private val _open = MutableStateFlow<String?>(null)
    /** The Síň slávy page is open, and from where (`stats`, `profile`, `chat`). */
    val openSource: StateFlow<String?> = _open.asStateFlow()

    private var started = false

    fun start() {
        if (started) return
        started = true
        // Signing in or out: the listener's own part changes.
        account.state.map { it is AccountService.State.SignedIn }.distinctUntilChanged().drop(1)
            .onEach { signedIn ->
                if (signedIn) refreshMine(checkCongratulation = true) else {
                    _mine.value = null
                    _congratulation.value = null
                }
            }.launchIn(scope)
    }

    fun open(source: String) {
        _open.value = source
    }

    fun close() {
        _open.value = null
    }

    /** Everyone's winners, and the listener's own when signed in. */
    suspend fun refresh() {
        try {
            _hall.value = supabase.postgrest.rpc("get_hall_of_fame").decodeAs<HallOfFame>()
            _loadFailed.value = false
        } catch (_: Exception) {
            if (_hall.value == null) _loadFailed.value = true
        }
        refreshMine()
    }

    /** On opening the app and coming back to it: the listener's awards, and a new win to celebrate. */
    fun foreground() {
        scope.launch { refreshMine(checkCongratulation = true) }
    }

    suspend fun refreshMine(checkCongratulation: Boolean = false) {
        if (account.state.value !is AccountService.State.SignedIn) {
            _mine.value = null
            return
        }
        val fresh = runCatching { supabase.postgrest.rpc("get_my_hall_of_fame").decodeAs<MyHallOfFame>() }.getOrNull() ?: return
        _mine.value = fresh
        if (checkCongratulation && _congratulation.value == null) {
            _congratulation.value = HofLogic.congratulation(fresh.awards, shown(), now())
        }
    }

    /** The sheet was seen (saved or "Později"): never again for this award on this phone. */
    fun congratulationShown(award: HofAward) {
        prefs.edit().putStringSet(SHOWN, shown() + award.key).apply()
        if (_congratulation.value?.key == award.key) _congratulation.value = null
    }

    private fun shown(): Set<String> = prefs.getStringSet(SHOWN, emptySet()).orEmpty()

    /** "Ukázat mě v Síni slávy" in Profil. */
    suspend fun setHidden(hidden: Boolean) {
        try {
            supabase.postgrest.rpc("set_hall_of_fame_hidden", buildJsonObject { put("p_hidden", hidden) })
        } catch (e: Exception) {
            throw AccountError.from(e)
        }
        _mine.value = _mine.value?.copy(hidden = hidden)
        // Names and badges change with it.
        scope.launch { refresh() }
    }

    /** The badge sheet in the chat; null when that Slowrider hides themselves. */
    suspend fun userCard(userId: String): HofUserCard? =
        supabase.postgrest.rpc("hof_user_card", buildJsonObject { put("p_user", userId) }).decodeAsOrNull<HofUserCard>()

    /** Screenshot tests. */
    internal fun preview(hall: HallOfFame?, mine: MyHallOfFame? = null) {
        _hall.value = hall
        _mine.value = mine
    }

    companion object {
        private const val SHOWN = "hof.congratulated"

        /** The chat's cards of the last 45 days (merged into the stream by `announced_at`). */
        suspend fun recentAnnouncements(supabase: SupabaseClient): List<HofAnnouncement> =
            supabase.postgrest.rpc("hof_recent_announcements").decodeList<HofAnnouncement>()

        /** The titles held now; one badge per listener. */
        suspend fun currentBadges(supabase: SupabaseClient): Map<String, HofBadge> =
            HofLogic.badges(supabase.postgrest.rpc("hof_current_badges").decodeList<HofBadge>())
    }
}
