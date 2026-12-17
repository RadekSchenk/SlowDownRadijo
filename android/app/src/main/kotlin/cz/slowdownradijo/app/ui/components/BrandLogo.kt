package cz.slowdownradijo.app.ui.components

import androidx.compose.foundation.Image
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.painterResource
import cz.slowdownradijo.app.R

/**
 * The warm band of light that sweeps the logo's sun and the Síň slávy medals, as
 * `AnimatedBrandLogo.swift`: sunlight yellow at the rims, near-white in the middle.
 */
object Shine {
    val stops = arrayOf(
        0f to Color(0x00FFD66B),
        0.3f to Color(0xD9FFD66B),
        0.5f to Color(0xF2FFF6DC),
        0.7f to Color(0xD9FFD66B),
        1f to Color(0x00FFD66B),
    )

    /**
     * Where the band is at [time] seconds: 0 waits left of the area, 1 has passed out
     * right. It sweeps for [sweep] seconds (by default the first 30 % of every [period],
     * the design's `shine` keyframes) after [delay], with an ease in and out.
     */
    fun progress(time: Double, delay: Double, period: Double, sweep: Double = period * 0.3): Float {
        if (time < delay) return 0f
        val into = (time - delay) % period
        return smooth(into / sweep).toFloat()
    }

    /** Draws the band across [area] (band 70 % of its width), at [progress]. */
    fun DrawScope.drawBand(area: Rect, progress: Float, alpha: Float = 1f, blendMode: BlendMode = BlendMode.SrcOver) {
        if (progress <= 0f || progress >= 1f) return
        val band = area.width * 0.7f
        val left = area.left - band + progress * (area.width + band)
        clipRect(area.left, area.top, area.right, area.bottom) {
            drawRect(
                Brush.horizontalGradient(*stops, startX = left, endX = left + band),
                topLeft = Offset(left, area.top),
                size = androidx.compose.ui.geometry.Size(band, area.height),
                alpha = alpha,
                blendMode = blendMode,
            )
        }
    }

    /** The sun in `BrandLogo.png` (1225 × 1015), as fractions (as `AnimatedBrandLogo.swift`). */
    val SUN = Rect(0.378f, 0.069f, 0.378f + 0.258f, 0.069f + 0.315f)
}

/**
 * The white wordmark whose sun catches the band of light now and then (the iOS
 * `AnimatedBrandLogo`): after [delay] seconds, then every [period] seconds. Only the
 * sun's stripes light up: the band is kept within the sun and drawn only where the
 * logo is. Still with reduced motion and in tests.
 */
@Composable
fun AnimatedBrandLogo(modifier: Modifier = Modifier, delay: Double = 2.0, period: Double = 60.0, sweep: Double = 1.6, description: String? = null) {
    val animate = LocalAnimationsEnabled.current && !LocalReduceMotion.current
    val start = androidx.compose.runtime.remember { System.nanoTime() / 1e9 }
    val clock = frameClock(animate)
    Image(
        painterResource(R.drawable.brand_logo),
        contentDescription = description,
        modifier = modifier
            .graphicsLayer(compositingStrategy = CompositingStrategy.Offscreen)
            .drawWithContent {
                drawContent()
                if (!animate) return@drawWithContent
                val sun = Rect(
                    Shine.SUN.left * size.width, Shine.SUN.top * size.height,
                    Shine.SUN.right * size.width, Shine.SUN.bottom * size.height,
                )
                with(Shine) { drawBand(sun, progress(clock.value - start, delay, period, sweep), blendMode = BlendMode.SrcAtop) }
            },
    )
}
