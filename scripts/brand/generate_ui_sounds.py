#!/usr/bin/env python3
"""Genera los sonidos de la interfaz (app/assets/sounds/*.wav), sin licencias de terceros.

Timbre suave tipo «marimba de fieltro»: seno con un poco de segundo armónico que se apaga
antes que la nota, ataque redondeado de ~10 ms (sin «clic»), caída exponencial y un filtro
paso bajo que quita el brillo. Notas en la zona media (C5–C6), nunca agudos estridentes,
intervalos consonantes (quintas, cuartas y el acorde mayor) y nivel bajo (−10 dBFS de pico).

Uso:  python3 scripts/brand/generate_ui_sounds.py   (solo biblioteca estándar)
"""
import math
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'app' / 'assets' / 'sounds'
RATE = 44100

# Frecuencias (Hz) en temperamento igual, La4 = 440.
C5, D5, E5, G5, A5, C6 = 523.25, 587.33, 659.26, 783.99, 880.0, 1046.5
G4 = 392.0


def note(freq: float, dur: float, decay: float, attack: float = 0.010) -> list[float]:
    """Una nota con ataque de coseno alzado, caída exponencial y armónicos que se apagan antes."""
    n = int(dur * RATE)
    out = []
    a = max(1, int(attack * RATE))
    for i in range(n):
        t = i / RATE
        env = math.exp(-t / decay)
        if i < a:
            env *= 0.5 - 0.5 * math.cos(math.pi * i / a)
        # Fundamental + 2.º armónico suave (cuerpo) + un toque de 4.º que se va enseguida.
        s = (math.sin(2 * math.pi * freq * t)
             + 0.22 * math.exp(-t / (decay * 0.35)) * math.sin(2 * math.pi * 2 * freq * t)
             + 0.05 * math.exp(-t / (decay * 0.15)) * math.sin(2 * math.pi * 4 * freq * t))
        out.append(s * env)
    # Cola: los últimos 15 ms bajan a cero (sin cortes audibles).
    tail = min(n, int(0.015 * RATE))
    for i in range(tail):
        out[n - tail + i] *= 1 - i / tail
    return out


def mix(parts: list[tuple[float, list[float]]], dur: float) -> list[float]:
    buf = [0.0] * int(dur * RATE)
    for start, samples in parts:
        o = int(start * RATE)
        for i, v in enumerate(samples):
            if o + i < len(buf):
                buf[o + i] += v
    return buf


def lowpass(x: list[float], cutoff: float) -> list[float]:
    """Paso bajo de un polo, dos pasadas (12 dB/oct): redondea el timbre."""
    k = 1 - math.exp(-2 * math.pi * cutoff / RATE)
    for _ in range(2):
        y, acc = [], 0.0
        for v in x:
            acc += k * (v - acc)
            y.append(acc)
        x = y
    return x


def write(name: str, x: list[float], peak: float) -> None:
    x = lowpass(x, 3200)
    m = max(abs(v) for v in x) or 1.0
    frames = b''.join(struct.pack('<h', int(max(-1, min(1, v / m * peak)) * 32767)) for v in x)
    with wave.open(str(OUT / name), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(frames)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    # Mensaje enviado: un toque corto y discreto.
    write('send.wav', mix([(0, note(G5, 0.16, 0.045))], 0.18), peak=0.22)
    # Recomendar: una nota suave, algo más redonda.
    write('like.wav', mix([(0, note(E5, 0.20, 0.06))], 0.22), peak=0.22)
    # Acción confirmada: quinta ascendente (Do → Sol).
    write('success.wav', mix([(0, note(C5, 0.30, 0.09)), (0.09, note(G5, 0.36, 0.11))], 0.46), peak=0.28)
    # Aviso recibido: cuarta descendente, como un timbre lejano (La → Mi).
    write('notify.wav', mix([(0, note(A5, 0.30, 0.10)), (0.13, note(E5, 0.40, 0.13))], 0.54), peak=0.28)
    # Pasatiempo resuelto: arpegio mayor (Do–Mi–Sol–Do) que se deja sonar.
    write('win.wav', mix([(0, note(C5, 0.5, 0.14)), (0.10, note(E5, 0.5, 0.14)),
                          (0.20, note(G5, 0.55, 0.16)), (0.30, note(C6, 0.6, 0.20))], 0.92), peak=0.30)
    # Pasatiempo terminado sin resolver: dos notas que bajan, sin dramatismo (Re → Sol).
    write('finish.wav', mix([(0, note(D5, 0.32, 0.10)), (0.14, note(G4, 0.42, 0.14))], 0.58), peak=0.26)


if __name__ == '__main__':
    main()
