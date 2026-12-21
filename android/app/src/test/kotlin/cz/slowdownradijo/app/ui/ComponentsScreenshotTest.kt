package cz.slowdownradijo.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.unit.dp
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.github.takahirom.roborazzi.RobolectricDeviceQualifiers
import com.github.takahirom.roborazzi.captureRoboImage
import cz.slowdownradijo.app.home.PlayButton
import cz.slowdownradijo.app.l10n.AppLanguage
import cz.slowdownradijo.app.l10n.ProvideAppLanguage
import cz.slowdownradijo.app.player.PlaybackState
import cz.slowdownradijo.app.ui.components.LocalAnimationsEnabled
import cz.slowdownradijo.app.ui.components.OnAirBadge
import cz.slowdownradijo.app.ui.components.ToastCenter
import cz.slowdownradijo.app.ui.components.ToastView
import cz.slowdownradijo.app.ui.theme.SlowDownTheme
import cz.slowdownradijo.app.ui.theme.Theme
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/** The shared components whose shadow, edge or variants a screen's screenshot doesn't show. */
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(qualifiers = RobolectricDeviceQualifiers.Pixel7)
class ComponentsScreenshotTest {
    @get:Rule val compose = createComposeRule()

    @Test fun components() {
        compose.setContent {
            CompositionLocalProvider(LocalAnimationsEnabled provides false) {
                ProvideAppLanguage(AppLanguage.CS) {
                    SlowDownTheme {
                        Column(
                            Modifier.background(Theme.statsCard).padding(20.dp),
                            verticalArrangement = Arrangement.spacedBy(24.dp),
                        ) {
                            ToastView(ToastCenter.Toast(Icons.Filled.Notifications, "Dáme ti vědět, až začne Bass Time."))
                            ToastView(ToastCenter.Toast(Icons.Filled.Notifications, "Oznámení jsou vypnutá.", "Nastavení", {}))
                            Row(horizontalArrangement = Arrangement.spacedBy(24.dp), verticalAlignment = Alignment.CenterVertically) {
                                OnAirBadge()
                                OnAirBadge(filled = false)
                                PlayButton(PlaybackState.Playing, {})
                            }
                        }
                    }
                }
            }
        }
        compose.onRoot().captureRoboImage("src/test/screenshots/components_cs.png")
    }
}
