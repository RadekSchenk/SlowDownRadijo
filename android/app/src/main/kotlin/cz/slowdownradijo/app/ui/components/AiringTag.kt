package cz.slowdownradijo.app.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.data.Airing
import cz.slowdownradijo.app.l10n.L10nLogic
import cz.slowdownradijo.app.l10n.LocalAppLanguage
import cz.slowdownradijo.app.ui.theme.Theme
import java.time.Instant

/** "Premiéra" or "Repríza" beside a show that repeats its episodes (1.8, `AiringTag.swift`). */
@Composable
fun AiringTag(airing: Airing, modifier: Modifier = Modifier) {
    val premiere = airing == Airing.PREMIERE
    Text(
        stringResource(if (premiere) R.string.airingPremiere else R.string.airingRerun),
        style = Theme.Typography.Copy.microStrong, color = if (premiere) Theme.liveText else Theme.mutedText,
        maxLines = 1, softWrap = false,
        modifier = modifier
            .background(if (premiere) Theme.liveRed.copy(alpha = 0.16f) else Theme.divider, RoundedCornerShape(Theme.Radius.badge))
            .padding(horizontal = 7.dp, vertical = 3.dp),
    )
}

/** The show on air: "Repríza ze čtvrtka 24. 12."; the day comes once the songs heard confirm the episode. */
@Composable
fun OnAirAiringLine(airing: Airing, rerunOf: Instant?, now: Instant) {
    Row(
        Modifier.semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        AiringTag(airing)
        if (airing == Airing.RERUN && rerunOf != null) {
            Text(
                L10nLogic.airingRerunFrom(LocalAppLanguage.current.isEnglish, rerunOf, now),
                style = Theme.Typography.Copy.caption, color = Theme.mutedText, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
    }
}
