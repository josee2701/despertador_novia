package com.soy.josec.bella_durmiente

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import com.gdelataillade.alarm.api.AlarmApiImpl
import com.gdelataillade.alarm.services.AlarmStorage

/**
 * Reprograma las alarmas tras un arranque rápido o una actualización de la app.
 *
 * El BootReceiver del package `alarm` solo atiende ACTION_BOOT_COMPLETED, que
 * MIUI y HONOR no siempre entregan cuando el arranque es "rápido". Sin esto,
 * las alarmas se pierden en silencio tras reiniciar el teléfono.
 *
 * BOOT_COMPLETED solo se anota en el registro (de reprogramar se encarga el
 * package): si tras un reinicio falta esa línea, el fabricante bloqueó la app.
 *
 * Depende de clases internas de `alarm` 5.15.0: revisar si se sube de versión.
 */
class ArranqueReceiver : BroadcastReceiver() {
    companion object {
        private const val TAG = "ArranqueReceiver"

        private val ACCIONES = setOf(
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON",
            Intent.ACTION_MY_PACKAGE_REPLACED
        )

        /**
         * Desplazamiento con el que las versiones ANTIGUAS de la app
         * programaban el aviso de "suena en 30 minutos" como alarma nativa.
         *
         * Hoy ese aviso es una notificación local y la app ya no crea ningún
         * ID por encima de este valor. Rearmar uno de los heredados que quedan
         * en el AlarmStorage de la versión vieja reproduce el bug original: el
         * recordatorio dispara, deja vivo el foreground service con
         * `ringingAlarmIds` ocupado y el package descarta la alarma real de la
         * mañana. Por eso se saltan aquí.
         */
        private const val OFFSET_RECORDATORIO_HEREDADO = 10000

        /** Criterio puro: ni recordatorios heredados ni alarmas con fecha pasada. */
        fun debeReprogramar(id: Int, fechaMs: Long, ahoraMs: Long): Boolean =
            id <= OFFSET_RECORDATORIO_HEREDADO && fechaMs > ahoraMs
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            RegistroDiagnostico.registrar(context, "Sistema: teléfono encendido")
            return
        }
        if (intent.action !in ACCIONES) return

        // AlarmStorage usa runBlocking sobre DataStore, tanto al leer como al
        // guardar cada alarma. Hacerlo en el hilo principal consume el
        // presupuesto de ~10 s del broadcast y puede provocar un ANR con
        // varias alarmas guardadas. goAsync() permite salir del hilo principal
        // manteniendo vivo el proceso hasta llamar a finish().
        val pendiente = goAsync()
        val accion = intent.action
        RegistroDiagnostico.registrar(context, "Sistema: recibido $accion")
        Thread {
            try {
                reprogramarAlarmas(context, accion)
            } catch (e: Exception) {
                Log.e(TAG, "Fallo al reprogramar tras $accion", e)
                RegistroDiagnostico.registrar(
                    context,
                    "⚠ ERROR al reprogramar tras $accion: ${e.javaClass.simpleName}"
                )
            } finally {
                // Debe liberarse en TODOS los caminos, también en el de error:
                // un PendingResult sin finish() deja el proceso retenido.
                pendiente.finish()
            }
        }.start()
    }

    private fun reprogramarAlarmas(context: Context, accion: String?) {
        val alarmas = try {
            AlarmStorage(context).getSavedAlarms()
        } catch (e: Exception) {
            Log.e(TAG, "No se pudieron leer las alarmas guardadas", e)
            RegistroDiagnostico.registrar(
                context,
                "⚠ ERROR: no se pudieron leer las alarmas guardadas " +
                    "(${e.javaClass.simpleName})"
            )
            return
        }

        Log.i(TAG, "Revisando ${alarmas.size} alarma(s) guardada(s) tras $accion")
        RegistroDiagnostico.registrar(
            context,
            "Sistema: revisando ${alarmas.size} alarma(s) guardada(s)"
        )

        val ahora = System.currentTimeMillis()
        val api = AlarmApiImpl(context)
        for (alarma in alarmas) {
            if (!debeReprogramar(alarma.id, alarma.dateTime.time, ahora)) {
                Log.i(
                    TAG,
                    "Alarma ${alarma.id} omitida: recordatorio heredado (la app " +
                        "ya no programa avisos como alarmas) o fecha ya pasada " +
                        "(reprogramarla la haría sonar de inmediato)"
                )
                RegistroDiagnostico.registrar(
                    context,
                    "Sistema: alarma #${alarma.id} omitida (" +
                        (if (alarma.id > OFFSET_RECORDATORIO_HEREDADO)
                            "recordatorio antiguo" else "fecha ya pasada") + ")"
                )
                continue
            }
            try {
                val lista = api.setAlarm(alarma)
                RegistroDiagnostico.registrar(
                    context,
                    if (lista) "Sistema: alarma #${alarma.id} reprogramada"
                    else "⚠ ERROR: el sistema no aceptó la alarma #${alarma.id}"
                )
            } catch (e: Exception) {
                Log.e(TAG, "No se pudo reprogramar la alarma ${alarma.id}", e)
                RegistroDiagnostico.registrar(
                    context,
                    "⚠ ERROR: no se pudo reprogramar la alarma #${alarma.id} " +
                        "(${e.javaClass.simpleName})"
                )
            }
        }
    }
}
