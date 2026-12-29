package cz.slowdownradijo.app.player

/** The two live streams, as `LiveStream` on iOS; where they are is in [StreamAddresses]. */
enum class LiveStream(val id: String) {
    /** MP3, 160 kbps, 48 kHz stereo (~72 MB an hour). */
    MP3("mp3"),

    /** AAC-LC, 96 kbps, 48 kHz stereo (~43 MB an hour). */
    AAC("aac");

    val other: LiveStream get() = if (this == MP3) AAC else MP3
}

/**
 * Settings ▸ Kvalita zvuku, as `StreamQuality` on iOS. [AUTO] plays the MP3
 * on a network that isn't metered (Wi-Fi, Ethernet) and the AAC on mobile
 * data or a hotspot.
 */
enum class StreamQuality(val id: String) {
    AUTO("auto"), HIGH("high"), LOW("low");

    fun stream(metered: Boolean): LiveStream = when (this) {
        AUTO -> if (metered) LiveStream.AAC else LiveStream.MP3
        HIGH -> LiveStream.MP3
        LOW -> LiveStream.AAC
    }

    companion object {
        fun fromId(id: String?): StreamQuality = entries.firstOrNull { it.id == id } ?: AUTO
    }
}
