"""Sintetiza los tres sonidos de la caida del firewall (zona 01).

Uso, desde la raiz del proyecto: python tools/sonidos_caida.py   (pide numpy)
No usa grabaciones: ruido filtrado, un golpe grave que baja de tono y, en
la alarma, dos notas. La semilla es fija, asi que siempre salen iguales.
"""
import wave

import numpy as np

HZ = 44100
azar = np.random.default_rng(7)


def ruido(n, corte):
    """Ruido blanco pasado por un filtro grave de `corte` Hz."""
    esp = np.fft.rfft(azar.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / HZ)
    x = np.fft.irfft(esp / (1 + (f / corte) ** 2), n)
    return x / np.abs(x).max()


def explosion(dura, grave, cola):
    n = int(HZ * dura)
    t = np.arange(n) / HZ
    golpe = np.sin(2 * np.pi * np.cumsum(grave * (0.45 + np.exp(-t * 9))) / HZ)
    x = 1.1 * golpe * np.exp(-t * 5 / cola)
    x += 1.2 * ruido(n, 900) * np.exp(-t * 7 / cola)
    x += 0.9 * ruido(n, 160) * np.exp(-t * 2.6 / cola)
    x += 0.5 * ruido(n, 7000) * np.exp(-t * 38)
    # Cascotes: chasquidos sueltos que se van espaciando.
    for _ in range(int(26 * cola)):
        i = int(HZ * (0.12 + azar.exponential(0.28 * cola)))
        m = int(HZ * 0.03)
        if i + m < n:
            x[i:i + m] += (0.25 * azar.random() * ruido(m, 4500)
                           * np.exp(-np.arange(m) / HZ * 160))
    return np.tanh(1.6 * x)


def alarma():
    dura = 2.7
    t = np.arange(int(HZ * dura)) / HZ
    nota = np.where((t % 0.9) < 0.45, 622.0, 466.0)
    fase = 2 * np.pi * np.cumsum(nota) / HZ
    x = np.sin(fase) + 0.35 * np.sin(3 * fase) + 0.15 * np.sin(5 * fase)
    return x * np.minimum(1, (t % 0.45) / 0.01) * np.minimum(1, (0.45 - t % 0.45) / 0.03)


def guardar(nombre, x):
    n = int(HZ * 0.05)
    x[-n:] *= np.linspace(1, 0, n)
    x = x / np.abs(x).max() * 0.85
    with wave.open(f"audio/{nombre}.wav", "wb") as w:
        w.setparams((1, 2, HZ, 0, "NONE", ""))
        w.writeframes((x * 32767).astype("<i2").tobytes())


guardar("explosion", explosion(1.5, 62, 1.0))
guardar("explosion_final", explosion(3.4, 48, 2.1))
guardar("alarma_caida", alarma())
