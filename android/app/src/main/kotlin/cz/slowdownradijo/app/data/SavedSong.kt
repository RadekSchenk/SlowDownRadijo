package cz.slowdownradijo.app.data

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import java.time.Instant

/**
 * A song the listener saved with the heart (1.8). The same JSON on the device
 * and from the server (`042_saved_songs.sql`). As `SavedSong.swift`.
 */
@Serializable
data class SavedSong(
    val artist: String,
    val title: String,
    @SerialName("artwork_url") val artworkUrl: String? = null,
    @SerialName("apple_music_url") val appleMusicUrl: String? = null,
    /** Where it was heard; the name as it was then, the show may end. */
    @SerialName("show_id") val showId: String? = null,
    @SerialName("show_name") val showName: String? = null,
    @SerialName("played_at") @Serializable(TimestampSerializer::class) val playedAt: Instant? = null,
    @SerialName("saved_at") @Serializable(TimestampSerializer::class) val savedAt: Instant = Instant.EPOCH,
) {
    constructor(track: RecognizedTrack, showName: String?) :
        this(track.artist, track.title, track.artworkUrl, track.appleMusicUrl, track.showId, showName, track.playedAt)

    val key: String get() = key(artist, title)
    val thumbnailUrl: String? get() = Tracklist.thumbnail(artworkUrl)
    val appleMusicLink: String get() = Tracklist.appleMusicLink(appleMusicUrl, artist, title)

    companion object {
        /** Songs have no id of their own anywhere: the same artist and title is the same song, as on the server. */
        fun key(artist: String, title: String): String = "${artist.trim()}|${title.trim()}".lowercase()
    }
}
