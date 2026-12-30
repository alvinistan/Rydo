"""Makes the logo and icon files of all apps from the files in this folder."""
from pathlib import Path

from PIL import Image

here = Path(__file__).parent
root = here.parent
icon = Image.open(here / "app-icon.png").convert("RGB")
background = "#%02x%02x%02x" % icon.getpixel((4, 4))

logo = Image.open(here / "logo-light.png").convert("RGBA")
logo = logo.crop(logo.getbbox())
logo.thumbnail((480, 200), Image.Resampling.LANCZOS)

for app in ("passenger", "owner", "admin"):
    public = root / f"apps/{app}-web/public"
    public.mkdir(exist_ok=True)
    logo.save(public / "logo.png", optimize=True)
    icon.resize((192, 192), Image.Resampling.LANCZOS).save(public / "icon.png", optimize=True)

assets = root / "packages/mobile-core/assets"
assets.mkdir(exist_ok=True)
logo.save(assets / "logo.png", optimize=True)

ADAPTIVE = f"""<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
"""
COLOUR = f"""<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">{background}</color>
</resources>
"""
for app in ("passenger", "driver"):
    res = root / f"apps/{app}-mobile/android/app/src/main/res"
    for density, scale in {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}.items():
        folder = res / f"mipmap-{density}"
        size = round(48 * scale)
        icon.resize((size, size), Image.Resampling.LANCZOS).save(folder / "ic_launcher.png", optimize=True)
        # Launchers cut the edges off, so the picture gets a margin.
        canvas, inner = round(108 * scale), round(108 * scale * 0.8)
        front = Image.new("RGB", (canvas, canvas), background)
        front.paste(icon.resize((inner, inner), Image.Resampling.LANCZOS), ((canvas - inner) // 2,) * 2)
        front.save(folder / "ic_launcher_foreground.png", optimize=True)
    (res / "mipmap-anydpi-v26").mkdir(exist_ok=True)
    (res / "mipmap-anydpi-v26/ic_launcher.xml").write_text(ADAPTIVE)
    (res / "values/ic_launcher_background.xml").write_text(COLOUR)
