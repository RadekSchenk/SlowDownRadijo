package cz.slowdownradijo.app.ui.components

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.ui.theme.Theme

/**
 * The red dot breathing next to ON-AIR, shown while a hosted show is on
 * (`OnAirBadge.swift`). [filled] adds the faint red pill behind it; the app
 * header shows the dot and label alone.
 */
@Composable
fun OnAirBadge(filled: Boolean = true) {
    val animate = LocalAnimationsEnabled.current && !LocalReduceMotion.current
    val pulse = if (animate) {
        rememberInfiniteTransition(label = "onair").animateFloat(
            0.35f, 1f, infiniteRepeatable(Motion.easeInOut(Motion.PULSE), RepeatMode.Reverse), label = "dot",
        ).value
    } else 1f
    Row(
        Modifier
            .background(Theme.onAirRed.copy(alpha = if (filled) 0.15f else 0f), RoundedCornerShape(Theme.Radius.tile))
            .padding(horizontal = 12.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.sm),
    ) {
        Box(Modifier.size(10.dp).alpha(pulse).background(Theme.onAirRed, CircleShape))
        Text(stringResource(R.string.onAir), style = Theme.Typography.Copy.bodyStrong, color = Theme.onAirRed)
    }
}
