#!/usr/bin/env python3
"""Genera assets/alarma.wav, el sonido de la alarma. Uso: python3 tool/generar_sonido.py

Pensado para despertar, no para gustar:
- 520 Hz cuadrada: lo que mejor despierta según los estudios de alarmas de humo.
- 2-4 kHz: donde el oído es más sensible y el altavoz del móvil suena más fuerte.
- Volumen que vibra a 30-150 Hz: la aspereza de un grito.
- Cuatro partes distintas y sin silencios largos, para que no se vuelva fondo.
"""
import array, math, pathlib, wave

HZ = 22050
TAU = 2 * math.pi


def cuadrada(fase):  # suavizada, para no crear zumbidos falsos
    return math.tanh(4 * math.sin(fase))


def aspereza(t, hz):
    return 0.55 + 0.45 * cuadrada(TAU * hz * t)


def pitidos(t, f):
    """520 Hz con golpes agudos, cada vez más seguidos."""
    ritmo = 5 + t
    if (t * ritmo) % 1 > 0.7:
        return 0, 520
    return cuadrada(f[0]) * 0.6 + cuadrada(f[0] * 6) * 0.4, 520


def sirena(t, f):
    """Sube y baja entre 2 y 4 kHz seis veces por segundo."""
    return cuadrada(f[0]) * aspereza(t, 70), 3000 + 1000 * math.sin(TAU * 6 * t)


def grito(t, f):
    """Dos notas casi iguales que chocan, subiendo como un chillido."""
    base = 1800 + 1600 * ((t * 1.5) % 1)
    return (cuadrada(f[0]) + cuadrada(f[0] * 1.06)) / 2 * aspereza(t, 45), base


def bocina(t, f):
    """Alterna grave y agudo diez veces por segundo."""
    agudo = int(t * 10) % 2
    return cuadrada(f[0]) * aspereza(t, 100), 3100 if agudo else 520


muestras = array.array('h')
for parte in (pitidos, sirena, grito, bocina):
    fase = [0.0]
    n = 3 * HZ
    for i in range(n):
        v, freq = parte(i / HZ, fase)
        fase[0] += TAU * freq / HZ
        borde = min(1, i / 60, (n - i) / 60)  # evita chasquidos al unir
        muestras.append(int(32000 * max(-1, min(1, v * borde))))

destino = pathlib.Path(__file__).parent.parent / 'assets' / 'alarma.wav'
with wave.open(str(destino), 'wb') as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(HZ)
    w.writeframes(muestras.tobytes())
