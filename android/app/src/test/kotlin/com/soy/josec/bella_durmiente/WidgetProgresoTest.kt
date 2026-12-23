package com.soy.josec.bella_durmiente

import java.time.LocalDateTime
import org.json.JSONArray
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class WidgetProgresoTest {
    // Miércoles.
    private val ahora = LocalDateTime.of(2026, 12, 23, 9, 0)
    private val perfil = """{"nombre":"Ana","metaHora":7,"metaMinuto":5,"diasMeta":[1],"desde":"2026-12-01T00:00:00.000"}"""

    private fun alarma(hora: String, activa: Boolean = true) =
        """{"id":1,"hora":"$hora","activa":$activa,"etiqueta":"x"}"""

    private fun lista(vararg a: String) =
        "VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu!" + JSONArray(a.toList())

    @Test
    fun `sin nada guardado invita a la meta`() {
        assertEquals(
            TextosWidget("Próxima alarma", "Sin alarmas", "Ponte una meta en la app", ""),
            textosWidget(null, null, null, ahora)
        )
    }

    @Test
    fun `elige la activa futura mas cercana`() {
        val t = textosWidget(
            lista(
                alarma("2026-12-25T06:30:00.000"),
                alarma("2026-12-24T12:05:00.123456"),
                alarma("2026-12-23T10:00:00.000", activa = false),
                alarma("2026-12-23T08:00:00.000")
            ),
            null, null, ahora
        )
        assertEquals("Jue 12:05 PM", t.alarma)
        assertEquals("Próxima alarma · 3 activas", t.titulo)
    }

    @Test
    fun `cuenta cumplidas y no cumplidas sin los pendientes`() {
        val t = textosWidget(
            null, perfil,
            """[{"cumplida":true},{"cumplida":true},{"cumplida":false},{"cumplida":null}]""",
            ahora
        )
        assertEquals("Mi meta: 7:05 AM", t.meta)
        assertEquals("✓ 2 cumplidas   ✗ 1 no cumplida", t.cuenta)
    }

    @Test
    fun `lo ilegible lanza`() {
        assertThrows(Exception::class.java) { textosWidget("basura", null, null, ahora) }
        assertThrows(Exception::class.java) { textosWidget(null, perfil, "basura", ahora) }
    }
}
