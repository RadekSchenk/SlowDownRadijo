package cz.slowdownradijo.app.hof

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.ui.theme.Theme

/**
 * The congratulation (WinnerSheet.dc.html), on the first open after winning: the medal
 * popping in, "GRATULUJEME, JAZZOVA_SOVA / POSLUCHAČ LISTOPADU" at −3°, the value,
 * "Uložit story" with what it makes, and "Později".
 */
@Composable
fun HofCongratsContent(award: HofAward, name: String, onSaveStory: () -> Unit, onLater: () -> Unit) {
    val kind = award.type ?: return
    Column(
        Modifier.fillMaxWidth().padding(horizontal = Theme.Spacing.lg).padding(top = Theme.Spacing.xs, bottom = 28.dp).navigationBarsPadding(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        HofMedal(
            kind, medalBig(kind, award.day, yearNumber = false), 120.dp, kickerSize = 12f, bigSize = 28f,
            pop = true, popDelay = 300, shine = true, shineDelay = 1.4, shinePeriod = 5.0,
            modifier = Modifier.padding(top = Theme.Spacing.sm), description = kindTitle(kind, award.day),
        )
        Column(
            Modifier.graphicsLayer { rotationZ = -3f }.semantics(mergeDescendants = true) { heading() },
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(2.dp),
        ) {
            Text(stringResource(R.string.hofCongratulations, name).uppercase(), style = Theme.Typography.Copy.captionStrong.copy(letterSpacing = 2.sp), color = Theme.sunYellow, textAlign = TextAlign.Center)
            Text(kindTitle(kind, award.day).uppercase(), style = Theme.Typography.manrope(30f, FontWeight.ExtraBold).copy(letterSpacing = (-0.5).sp, lineHeight = 31.sp), color = Theme.textPrimary, textAlign = TextAlign.Center)
        }
        Text(
            stringResource(R.string.hofCongratsBody, periodInSentence(kind, award.day), longValue(kind, award.value)),
            style = Theme.Typography.manrope(15f, FontWeight.Medium).copy(lineHeight = 22.sp), color = Theme.hofText, textAlign = TextAlign.Center,
        )
        WhiteButton(stringResource(R.string.hofSaveStory), modifier = Modifier.padding(top = 6.dp), onClick = onSaveStory)
        Text(stringResource(R.string.hofSaveStoryHint), style = Theme.Typography.manrope(13f, FontWeight.Medium).copy(lineHeight = 18.sp), color = Theme.hofLabel, textAlign = TextAlign.Center)
        Box(Modifier.heightIn(min = 48.dp).clickable(role = Role.Button, onClick = onLater).padding(horizontal = Theme.Spacing.md), contentAlignment = Alignment.Center) {
            Text(stringResource(R.string.hofLater), style = Theme.Typography.manrope(15f, FontWeight.Bold), color = Theme.hofText)
        }
    }
}

/** [HofCongratsContent] as the purple sheet. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HofCongratsSheet(award: HofAward, name: String, onSaveStory: () -> Unit, onDismiss: () -> Unit) {
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = Theme.brandPurple,
        shape = RoundedCornerShape(topStart = 28.dp, topEnd = 28.dp),
        dragHandle = { Box(Modifier.padding(top = 10.dp, bottom = 6.dp).size(40.dp, 5.dp).background(Color.White.copy(alpha = 0.35f), RoundedCornerShape(3.dp))) },
    ) {
        HofCongratsContent(award, name, onSaveStory, onDismiss)
    }
}
