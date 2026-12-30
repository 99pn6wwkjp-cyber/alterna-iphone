#!/usr/bin/env python3
"""Genera l'icona dell'app (1024x1024, senza trasparenza) e i due suoni della sveglia.

Solo libreria standard di Python, più afconvert (macOS) o ffmpeg (per il formato .caf).
Uso, dalla cartella principale del progetto:
    python3 strumenti/genera_risorse.py
"""
import math
import os
import shutil
import struct
import subprocess
import zlib

QUI = os.path.dirname(os.path.abspath(__file__))
APP = os.path.join(QUI, "..", "Alterna", "Alterna")


def scrivi_png_rgb(percorso, larghezza, altezza, righe):
    def chunk(tipo, dati):
        return struct.pack(">I", len(dati)) + tipo + dati + struct.pack(">I", zlib.crc32(tipo + dati) & 0xFFFFFFFF)

    raw = b"".join(b"\x00" + bytes(r) for r in righe)
    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", larghezza, altezza, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    with open(percorso, "wb") as f:
        f.write(png)


def icona(percorso, lato=1024, scala=4):
    """Cerchio diviso a metà: sinistra gialla (primo turno), destra verde (secondo turno),
    barra scura al centro, sfondo scuro. Stesso disegno dell'icona della versione web."""
    S = lato * scala
    k = S / 32.0
    sfondo = (0x0E, 0x11, 0x16)
    giallo = (0xE6, 0xB3, 0x25)
    verde = (0x2F, 0x9E, 0x68)
    r = 9.25 * k
    cx = cy = 16 * k
    x0, x1 = 15.35 * k, 16.65 * k
    y0, y1 = 6.6 * k, 25.4 * k
    grande = []
    for y in range(S):
        riga = []
        py = y + 0.5
        for x in range(S):
            px = x + 0.5
            dx, dy = px - cx, py - cy
            c = sfondo
            if dx * dx + dy * dy <= r * r:
                c = giallo if px < cx else verde
                if x0 <= px <= x1 and y0 <= py <= y1:
                    c = sfondo
            riga.append(c)
        grande.append(riga)
    righe = []
    n = scala * scala
    for y in range(lato):
        out = bytearray()
        for x in range(lato):
            sr = sg = sb = 0
            for j in range(scala):
                gr = grande[y * scala + j]
                for i in range(scala):
                    c = gr[x * scala + i]
                    sr += c[0]; sg += c[1]; sb += c[2]
            out += bytes((sr // n, sg // n, sb // n))
        righe.append(out)
    scrivi_png_rgb(percorso, lato, lato, righe)


def suono_wav(percorso, f1, f2, secondi=20, sr=44100):
    """Due note in onda quadra ogni 1,4 s, come il suono della versione web, per 20 s."""
    dati = bytearray()
    for i in range(int(sr * secondi)):
        t = i / sr
        ciclo = t % 1.4
        v = 0.0
        for inizio, f in ((0.0, f1), (0.22, f2)):
            lt = ciclo - inizio
            if 0 <= lt < 0.18:
                s = 1.0 if math.sin(2 * math.pi * f * lt) >= 0 else -1.0
                env = max(0.0, min(1.0, lt / 0.01, (0.18 - lt) / 0.02))
                v += 0.8 * s * env
        v = max(-1.0, min(1.0, v))
        dati += struct.pack("<h", int(v * 32000))
    import wave
    with wave.open(percorso, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(bytes(dati))


def main():
    icona(os.path.join(APP, "Assets.xcassets", "AppIcon.appiconset", "AppIcon-1024.png"))
    ffmpeg = shutil.which("ffmpeg")
    afconvert = shutil.which("afconvert")  # presente su macOS
    for nome, f1, f2 in (("alterna_primo", 880, 1174), ("alterna_secondo", 698, 880)):
        wav = os.path.join(APP, nome + ".wav")
        caf = os.path.join(APP, nome + ".caf")
        suono_wav(wav, f1, f2)
        if afconvert:
            subprocess.run([afconvert, "-f", "caff", "-d", "LEI16", wav, caf], check=True)
        elif ffmpeg:
            subprocess.run([ffmpeg, "-hide_banner", "-loglevel", "error", "-y", "-i", wav,
                            "-c:a", "pcm_s16le", "-f", "caf", caf], check=True)
        else:
            raise SystemExit("Serve afconvert (macOS) oppure ffmpeg per creare i file .caf")
        os.remove(wav)
    print("Risorse generate.")


if __name__ == "__main__":
    main()
