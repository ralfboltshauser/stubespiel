"""usage: uv run -q --with pillow python pack.py <render dir>  -> faces/*.png, controller webp, contact.png"""
import sys, io, pathlib
from PIL import Image
src = pathlib.Path(sys.argv[1]); here = pathlib.Path(__file__).resolve().parent; repo = here.parents[3]; web = repo / "controller/public/faces"
IDS = "kuh fondue raclette steinbock schoggi gipfeli samichlaus wichtel skifahrer bergfuehrer grosi koch punk pirat taucher geschmolzen verkehrt eule koenigin kaminfeger r_lachen r_klatschen r_schock r_feuer r_herz r_chaes".split()
for i in IDS:
    f = src / f"{i}.png"
    if not f.exists(): continue
    im = Image.open(f).convert("RGBA"); b = im.getchannel("A").point(lambda a: 255 * (a > 8)).getbbox(); im = im.crop(b); n = round(max(im.size) / .92); sq = Image.new("RGBA", (n, n)); sq.paste(im, ((n - im.width) // 2, (n - im.height) // 2))
    sq = sq.convert("RGBa"); sq.resize((384, 384), Image.LANCZOS).convert("RGBA").save(here.parent / f"{i}.png", optimize=True)
    for q in (90, 82, 74, 60):
        o = io.BytesIO(); sq.resize((192, 192), Image.LANCZOS).convert("RGBA").save(o, "WEBP", quality=q, method=6)
        if o.tell() < 24000: break
    (web / f"{i}.webp").write_bytes(o.getvalue())
W, C = 7, 230; rows = 4; sheet = Image.new("RGB", (W * C, 2 * (rows * C + 130)))
for k, bg in enumerate(("#10224a", "#f3ead8")):
    y0 = k * (rows * C + 130); sheet.paste(bg, (0, y0, W * C, y0 + rows * C + 130))
    for n, i in enumerate(IDS):
        f = here.parent / f"{i}.png"
        if not f.exists(): continue
        a = Image.open(f); t = a.resize((C - 10, C - 10), Image.LANCZOS); sheet.paste(t, (n % W * C + 5, y0 + n // W * C + 5), t); t = a.resize((50, 50), Image.LANCZOS); sheet.paste(t, (20 + n % 13 * 62, y0 + rows * C + 5 + n // 13 * 60), t)
sheet.save(here / "contact.png", optimize=True)
