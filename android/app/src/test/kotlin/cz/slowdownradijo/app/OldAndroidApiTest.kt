package cz.slowdownradijo.app

import org.junit.Assert.assertEquals
import org.junit.Test
import java.io.File

/**
 * Java methods that only newer Androids have: they compile and pass the tests
 * here, and crash on an older phone (`LocalDate.ofInstant` in 1.7, Android 14+).
 */
class OldAndroidApiTest {
    @Test fun noMethodsOlderPhonesLack() {
        val newer = Regex("""(LocalDate|LocalTime)\.ofInstant\(|\.to(Days|Hours|Minutes|Seconds|Millis)Part\(|\.datesUntil\(|\.readNBytes\(|\.transferTo\(""")
        val found = File("src/main/kotlin").walk().filter { it.extension == "kt" }.flatMap { file ->
            file.readLines().filter { newer.containsMatchIn(it) && !it.trim().startsWith("//") }.map { "${file.name}: ${it.trim()}" }
        }.toList()
        assertEquals(emptyList<String>(), found)
    }
}
