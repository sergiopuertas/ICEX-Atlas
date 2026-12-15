#!/usr/bin/env python3
"""Genera la imagen de las tarjetas de vista previa de los enlaces compartidos (Open Graph,
1200×630): icono «atlas» y el nombre de la red sobre blanco, con la franja roja de ICEX.

Uso:  python3 scripts/brand/generate_share_image.py   (requiere Pillow)
Escribe supabase/functions/share/og.png (lo sirve la Edge Function `share` en /og.png).
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
ICON = ROOT / 'app/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png'
FONTS = ROOT / 'app/assets/fonts'
OUT = ROOT / 'supabase/functions/share/og.png'
RED = (235, 28, 10)
INK = (26, 26, 26)
MUTED = (110, 110, 110)


def main() -> None:
    img = Image.new('RGB', (1200, 630), 'white')
    d = ImageDraw.Draw(img)
    d.rectangle([0, 600, 1200, 630], fill=RED)
    icon = Image.open(ICON).convert('RGBA').resize((300, 300), Image.LANCZOS)
    mask = Image.new('L', icon.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, 299, 299], radius=66, fill=255)
    img.paste(icon, (110, 150), mask)
    d.rounded_rectangle([110, 150, 409, 449], radius=66, outline=(230, 230, 230), width=2)
    title = ImageFont.truetype(str(FONTS / 'Sora-700.ttf'), 92)
    sub = ImageFont.truetype(str(FONTS / 'DMSans-500.ttf'), 40)
    d.text((470, 215), 'ICEX Atlas', font=title, fill=INK)
    d.text((474, 340), 'La red profesional de', font=sub, fill=MUTED)
    d.text((474, 392), 'ICEX Alumni', font=sub, fill=RED)
    img.save(OUT)


if __name__ == '__main__':
    main()
