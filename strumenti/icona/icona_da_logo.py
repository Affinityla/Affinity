"""Icona di AFFINITY dal logo di Andrei (la «A» a rete su fondo bianco).
Toglie la scritta e mette la A
su un fondo cosmico scuro. Uso: python3 icona_da_logo.py logo.png icona.png"""
import sys
import numpy as np
from PIL import Image, ImageFilter

src, out = sys.argv[1], sys.argv[2]
A = Image.open(src).convert("RGBA")
# solo la A: la scritta bianca sotto si taglia (il fondo del logo è già trasparente)
A = A.crop((0, 0, A.size[0], int(A.size[1] * 0.74)))
A = A.crop(A.getbbox())

S = 1024
yy, xx = np.mgrid[0:S, 0:S] / S
r = np.sqrt((xx - .5) ** 2 + (yy - .45) ** 2)
c1, c2 = np.array([0.16, 0.10, 0.36]), np.array([0.03, 0.02, 0.09])
t = np.clip(r / .72, 0, 1)[..., None]
fondo = c1 * (1 - t) + c2 * t
rng = np.random.default_rng(3)
for _ in range(140):  # stelline
    x, y = rng.integers(0, S, 2); b = rng.uniform(.25, .9)
    fondo[max(0, y - 1):y + 1, max(0, x - 1):x + 1] = np.maximum(fondo[max(0, y - 1):y + 1, max(0, x - 1):x + 1], b)
icona = Image.fromarray((fondo * 255).astype(np.uint8), "RGB").convert("RGBA")
lato = int(S * .80)
k = lato / max(A.size)
A = A.resize((int(A.size[0] * k), int(A.size[1] * k)), Image.LANCZOS)
pos = ((S - A.size[0]) // 2, (S - A.size[1]) // 2 + 10)
alone = Image.new("RGBA", (S, S)); alone.paste(A, pos, A)
alone = alone.filter(ImageFilter.GaussianBlur(28))
icona = Image.alpha_composite(icona, Image.blend(Image.new("RGBA", (S, S)), alone, .8))
icona.alpha_composite(A, pos)
icona.convert("RGB").save(out)
print("ok", A.size)
