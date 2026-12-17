package cz.slowdownradijo.app.menu

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class DabTransmitterTest {
    /** "ze čtrnácti vysílačů" in `listenDabText`; change both together. */
    @Test fun fourteenTransmittersOnTwelvePins() {
        assertEquals(14, DabTransmitter.ALL.map { it.id }.toSet().size)
        assertEquals(12, DabTransmitter.PINS.size)
    }

    @Test fun tappingAPinGoesThroughItsTransmitters() {
        val pin = DabTransmitter.PINS.first { it.first().place == "České Budějovice" }
        val first = DabTransmitter.next(pin, "Praha")
        assertEquals("České Budějovice-KLET", first)
        val second = DabTransmitter.next(pin, first)
        assertEquals("České Budějovice-TOWN", second)
        assertNull(DabTransmitter.next(pin, second))
    }
}
