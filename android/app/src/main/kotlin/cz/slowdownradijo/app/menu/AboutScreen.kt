package cz.slowdownradijo.app.menu

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.Image
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.OpenInNew
import androidx.compose.material.icons.rounded.Email
import androidx.compose.material.icons.rounded.Phone
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.ui.components.BackHeader
import cz.slowdownradijo.app.ui.components.ListDivider
import cz.slowdownradijo.app.ui.components.ListRow
import cz.slowdownradijo.app.ui.components.ListRowChevron
import cz.slowdownradijo.app.ui.components.ListRowIcon
import cz.slowdownradijo.app.ui.theme.Theme
import cz.slowdownradijo.app.ui.theme.contentColumn

/** Menu → "O rádiu" (1.5), as `AboutView.swift`: who we are, contact, the operator and partners. */
@Composable
fun AboutScreen(back: () -> Unit, onLinkOpened: (String) -> Unit = {}) {
    val context = LocalContext.current
    fun open(url: String, target: String) {
        onLinkOpened(target)
        runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
    }
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .contentColumn()
            .padding(horizontal = Theme.Spacing.page)
            .padding(top = 20.dp, bottom = Theme.Spacing.xl),
        verticalArrangement = Arrangement.spacedBy(Theme.Spacing.lg),
    ) {
        BackHeader(stringResource(R.string.aboutTitle), stringResource(R.string.close), back)

        Column(verticalArrangement = Arrangement.spacedBy(Theme.Spacing.md)) {
            Image(
                painterResource(R.drawable.brand_logo), contentDescription = null,
                contentScale = ContentScale.Fit, alignment = Alignment.CenterStart, modifier = Modifier.height(64.dp),
            )
            Text(stringResource(R.string.aboutTagline), style = Theme.Typography.Heading.hero, color = Theme.textPrimary)
            Text(stringResource(R.string.aboutText), style = Theme.Typography.Copy.reading.copy(lineHeight = 24.sp), color = Theme.textPrimary.copy(alpha = 0.92f))
            Text(stringResource(R.string.aboutHistory), style = Theme.Typography.Copy.body, color = Theme.mutedText)
        }

        Section(stringResource(R.string.aboutContactTitle)) {
            ListDivider()
            ListRow(EMAIL, stringResource(R.string.aboutEmail), onClick = { open("mailto:$EMAIL", "about_email") }, leading = { ListRowIcon(Icons.Rounded.Email) }) { ListRowChevron() }
            ListDivider()
            ListRow(PHONE, stringResource(R.string.aboutPhone), onClick = { open("tel:${PHONE.replace(" ", "")}", "about_phone") }, leading = { ListRowIcon(Icons.Rounded.Phone) }) { ListRowChevron() }
            ListDivider()
        }

        Section(stringResource(R.string.aboutOperatorTitle)) {
            SelectionContainer {
                Text("Slow Down Radio s.r.o.\nIČO 23309440\nJeseniova 1575/69, 130 00 Praha 3", style = Theme.Typography.Copy.body.copy(lineHeight = 21.sp), color = Theme.mutedText)
            }
        }

        Section(stringResource(R.string.aboutPartnersTitle)) {
            PARTNERS.forEach { (name, url) ->
                ListDivider()
                Row(
                    Modifier.fillMaxWidth().clickable(role = Role.Button) { open(url, "partner") }.padding(vertical = Theme.Spacing.md),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(name, style = Theme.Typography.Heading.item, color = Theme.textPrimary, modifier = Modifier.weight(1f))
                    Icon(Icons.AutoMirrored.Rounded.OpenInNew, contentDescription = null, tint = Theme.textPrimary, modifier = Modifier.size(20.dp))
                }
            }
            ListDivider()
        }
    }
}

@Composable
private fun Section(title: String, content: @Composable () -> Unit) {
    Column(Modifier.padding(top = Theme.Spacing.sm)) {
        Text(title, style = Theme.Typography.Heading.section, color = Theme.textPrimary, modifier = Modifier.padding(bottom = 10.dp).semantics { heading() })
        content()
    }
}

private const val EMAIL = "info@slowdownradijo.cz"
private const val PHONE = "+420 724 820 859"
private val PARTNERS = listOf(
    "Molotow Praha" to "https://blog.molotow.cz/molotow-praha/",
    "U Merkura" to "https://www.umerkura.cz/",
    "Brýlárna" to "https://brylarna.cz/",
    "Sonos" to "https://www.sonos.com/cs-cz",
    "moovement" to "https://www.instagram.com/m.o.o.v.e.m.e.n.t/",
)
