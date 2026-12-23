package com.soy.josec.bella_durmiente

import android.content.Context
import java.io.File
import java.io.RandomAccessFile
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Añade eventos nativos al mismo registro que escribe LogService en Dart.
 *
 * `getDir("flutter")` es lo que path_provider_android devuelve como
 * getApplicationDocumentsDirectory: si cambia, cambiar también aquí.
 */
object RegistroDiagnostico {
    private const val ARCHIVO = "diagnostico_alarmas.log"

    @Synchronized
    fun registrar(context: Context, evento: String) {
        try {
            val archivo = File(context.getDir("flutter", Context.MODE_PRIVATE), ARCHIVO)
            val marca = SimpleDateFormat("dd/MM/yyyy HH:mm:ss.SSS", Locale.US).format(Date())
            // Una línea cortada por una muerte del proceso se cierra antes.
            val cortada = archivo.length() > 0 && RandomAccessFile(archivo, "r").use {
                it.seek(it.length() - 1)
                it.read() != '\n'.code
            }
            val linea = (if (cortada) "\n" else "") +
                "[$marca] ${evento.replace('\n', ' ')}\n"
            java.io.FileOutputStream(archivo, true).use {
                it.write(linea.toByteArray(Charsets.UTF_8))
            }
        } catch (_: Exception) {
            // El diagnóstico nunca puede romper una reprogramación.
        }
    }
}
