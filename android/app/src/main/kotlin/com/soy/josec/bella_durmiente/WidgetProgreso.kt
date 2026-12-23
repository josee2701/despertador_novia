package com.soy.josec.bella_durmiente

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.time.LocalDateTime
import org.json.JSONArray
import org.json.JSONObject

/** Los textos que muestra el widget. */
data class TextosWidget(
    val titulo: String,
    val alarma: String,
    val meta: String,
    val cuenta: String
)

/**
 * Widget de la pantalla de inicio: próxima alarma y días cumplidos.
 *
 * Solo LEE lo que guarda shared_preferences (claves en constantes.dart); nunca
 * escribe ni programa nada, así que no puede afectar a una alarma.
 */
class WidgetProgreso : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val vista = RemoteViews(context.packageName, R.layout.widget_progreso)
        val textos = try {
            val datos = context.getSharedPreferences(
                "FlutterSharedPreferences", Context.MODE_PRIVATE
            )
            textosWidget(
                datos.getString("flutter.alarmas", null),
                datos.getString("flutter.perfil", null),
                datos.getString("flutter.registrosDia", null),
                LocalDateTime.now()
            )
        } catch (e: Exception) {
            // Solo el tipo: el mensaje citaría lo guardado.
            RegistroDiagnostico.registrar(
                context, "⚠ Widget: no se pudo leer (${e.javaClass.simpleName})"
            )
            TextosWidget("Próxima alarma", "—", context.getString(R.string.widget_abre), "")
        }
        vista.setTextViewText(R.id.widget_titulo, textos.titulo)
        vista.setTextViewText(R.id.widget_alarma, textos.alarma)
        vista.setTextViewText(R.id.widget_meta, textos.meta)
        vista.setTextViewText(R.id.widget_cuenta, textos.cuenta)
        vista.setOnClickPendingIntent(
            R.id.widget_raiz,
            PendingIntent.getActivity(
                context, 0, Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
        )
        manager.updateAppWidget(ids, vista)
    }

    companion object {
        /** Redibuja los widgets puestos, si hay alguno. */
        fun refrescar(context: Context) {
            try {
                val manager = AppWidgetManager.getInstance(context)
                val ids = manager.getAppWidgetIds(
                    ComponentName(context, WidgetProgreso::class.java)
                )
                if (ids.isNotEmpty()) WidgetProgreso().onUpdate(context, manager, ids)
            } catch (e: Exception) {
                RegistroDiagnostico.registrar(
                    context, "⚠ Widget: no se pudo refrescar (${e.javaClass.simpleName})"
                )
            }
        }
    }
}

/** Así marca shared_preferences una lista de textos guardada como JSON. */
private const val PREFIJO_LISTA = "VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu!"

private val DIAS = listOf("Lun", "Mar", "Mié", "Jue", "Vie", "Sáb", "Dom")

private fun horaAmPm(hora: Int, minuto: Int): String {
    val h = if (hora % 12 == 0) 12 else hora % 12
    return "$h:${minuto.toString().padStart(2, '0')} ${if (hora < 12) "AM" else "PM"}"
}

/**
 * Función pura. Lanza si algo guardado no se puede leer.
 *
 * shortcut: los días sin registro se cierran en Dart al abrir la app; si pasa
 * días sin abrirse, la cuenta va atrasada hasta entonces.
 */
fun textosWidget(
    alarmas: String?,
    perfil: String?,
    registros: String?,
    ahora: LocalDateTime
): TextosWidget {
    var activas = 0
    var proxima: LocalDateTime? = null
    if (alarmas != null) {
        require(alarmas.startsWith(PREFIJO_LISTA)) { "formato de lista" }
        val lista = JSONArray(alarmas.removePrefix(PREFIJO_LISTA))
        for (i in 0 until lista.length()) {
            val a = JSONObject(lista.getString(i))
            if (!a.getBoolean("activa")) continue
            activas++
            val hora = LocalDateTime.parse(a.getString("hora"))
            if (hora.isAfter(ahora) && (proxima == null || hora.isBefore(proxima))) {
                proxima = hora
            }
        }
    }
    val titulo = if (activas > 1) "Próxima alarma · $activas activas" else "Próxima alarma"
    val textoAlarma = proxima?.let {
        "${DIAS[it.dayOfWeek.value - 1]} ${horaAmPm(it.hour, it.minute)}"
    } ?: "Sin alarmas"

    if (perfil == null) return TextosWidget(titulo, textoAlarma, "Ponte una meta en la app", "")

    val p = JSONObject(perfil)
    var cumplidas = 0
    var noCumplidas = 0
    val dias = JSONArray(registros ?: "[]")
    for (i in 0 until dias.length()) {
        val d = dias.getJSONObject(i)
        if (d.isNull("cumplida")) continue
        if (d.getBoolean("cumplida")) cumplidas++ else noCumplidas++
    }
    return TextosWidget(
        titulo,
        textoAlarma,
        "Mi meta: ${horaAmPm(p.getInt("metaHora"), p.getInt("metaMinuto"))}",
        "✓ $cumplidas ${if (cumplidas == 1) "cumplida" else "cumplidas"}" +
            "   ✗ $noCumplidas ${if (noCumplidas == 1) "no cumplida" else "no cumplidas"}"
    )
}
