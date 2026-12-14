#!/usr/bin/env python3
"""Genera el icono de la app: «atlas» en rojo ICEX sobre blanco, con letras geométricas que
siguen el logotipo de ICEX Alumni (a de un piso circular, palo recto).

Tipografías (SIL Open Font License, de github.com/google/fonts): Montserrat Alternates Medium
para «a» y «s», Montserrat 500 para «t» y «l». Solo se usan para dibujar el icono; no se
incluyen en la app. Si la asociación tiene la tipografía oficial del logotipo, basta con
cambiar FONT_A / FONT_B por ese archivo y volver a ejecutar.

Uso:  python3 scripts/brand/generate_app_icon.py   (requiere Pillow)
Escribe los PNG de iOS (AppIcon.appiconset) y Android (mipmap-*, icono adaptativo).
"""
import json
import os
import sys
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / 'app'
CACHE = Path(os.environ.get('XDG_CACHE_HOME', Path.home() / '.cache')) / 'icex-atlas-fonts'
FONTS = {
    'MontserratAlternates-Medium.ttf': 'montserratalternates/MontserratAlternates-Medium.ttf',
    'Montserrat.ttf': 'montserrat/Montserrat%5Bwght%5D.ttf',
}
RED = (235, 28, 10)


def font_path(name):
    CACHE.mkdir(parents=True, exist_ok=True)
    p = CACHE / name
    if not p.exists():
        url = 'https://raw.githubusercontent.com/google/fonts/main/ofl/' + FONTS[name]
        urllib.request.urlretrieve(url, p)
    return str(p)


def alt(size):
    return ImageFont.truetype(font_path('MontserratAlternates-Medium.ttf'), size)


def mont(size):
    f = ImageFont.truetype(font_path('Montserrat.ttf'), size)
    f.set_variation_by_axes([500])
    return f


def render(S, bg, scale=1.0):
    img = Image.new('RGBA', (S, S), bg)
    d = ImageDraw.Draw(img)
    spec = [('a', alt), ('t', mont), ('l', mont), ('a', alt), ('s', alt)]
    size = int(S * 0.30 * scale)
    track = int(size * 0.02)
    glyphs, x = [], 0
    for ch, ff in spec:
        f = ff(size)
        glyphs.append((ch, f, x))
        x += f.getlength(ch) + track
    w = x - track
    x0 = (S - w) // 2
    top, bot = alt(size).getbbox('a')[1::2]
    y = S // 2 - (top + bot) // 2
    for ch, f, gx in glyphs:
        d.text((x0 + gx, y), ch, font=f, fill=RED)
    return img


def icon(S, width_frac, bg):
    clear = (255, 255, 255, 0)
    b = render(1024, clear).getbbox()
    img = render(1024, clear, scale=width_frac * 1024 / (b[2] - b[0]))
    out = Image.new('RGBA', (1024, 1024), bg or clear)
    out.alpha_composite(img)
    return out.resize((S, S), Image.LANCZOS)


def main():
    master = icon(1024, 0.74, 'white').convert('RGB')  # iOS no admite transparencia
    d = APP / 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
    for im in json.loads((d / 'Contents.json').read_text())['images']:
        px = round(float(im['size'].split('x')[0]) * int(im['scale'][0]))
        master.resize((px, px), Image.LANCZOS).save(d / im['filename'])
    res = APP / 'android/app/src/main/res'
    fg = icon(1024, 0.56, None)  # zona segura del icono adaptativo: 66 de 108 dp
    for k, m in {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}.items():
        master.resize((round(48 * m),) * 2, Image.LANCZOS).save(res / f'mipmap-{k}/ic_launcher.png')
        fg.resize((round(108 * m),) * 2, Image.LANCZOS).save(res / f'mipmap-{k}/ic_launcher_foreground.png')
    print('Icono generado.')


if __name__ == '__main__':
    sys.exit(main())
