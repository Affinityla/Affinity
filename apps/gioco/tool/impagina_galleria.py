"""Impagina le catture Flutter di galleria_restyling_test.dart. Richiede Pillow."""
from pathlib import Path
import re
from PIL import Image, ImageDraw, ImageFont

TOOL = Path(__file__).resolve().parent
GALLERY = TOOL / "galleria"
FONTS = TOOL.parent / "assets" / "caratteri"
SANS = ImageFont.truetype(str(FONTS / "DMSans.ttf"), 26)
SMALL = ImageFont.truetype(str(FONTS / "DMSans.ttf"), 20)
TITLE = ImageFont.truetype(str(FONTS / "CormorantGaramond.ttf"), 52)
NAMES = {
    "SchermataHome": "Home · Classificata",
    "SchermataRuota": "Ruota delle stelle", "ParoleInPartita": "Partita con tentativi", "SchermataNegozio": "Shop",
    "SchermataAltreModalita": "Altre modalità", "SchermataModalita": "Solo Mode",
    "SchermataPartyHub": "Modalità Party", "SchermataParty": "Preparazione Party",
    "SchermataParlaAethra": "Surrexi", "Esito": "Risultato della partita",
    "SchermataDuello": "Arena del duello", "SchermataProfilo": "Profilo",
    "SchermataClub": "Club", "SchermataAdmin": "Pannello amministratore",
    "SchermataCompetizioni": "Competizioni", "SchermataPartita": "Inizio partita",
}
def label(path):
    name = path.stem.removeprefix("Schermata")
    return NAMES.get(path.stem, re.sub(r"(?<=[a-z])(?=[A-Z])", " ", name))

def page(paths, number, total):
    sheet = Image.new("RGB", (1700, 1070), "#101328")
    ink = ImageDraw.Draw(sheet)
    ink.text((34, 15), "Allusive", font=TITLE, fill="#ffe2a1")
    ink.text((34, 78), "Interfaccia di gioco  ·  Render Flutter 390 × 844", font=SMALL, fill="#cecae6")
    ink.text((1665, 65), f"{number} / {total}", anchor="ra", font=SMALL, fill="#cecae6")
    for col, path in enumerate(paths):
        x = 35 + 414 * col
        ink.text((x, 135), label(path), font=SANS, fill="#fff1d2")
        with Image.open(path) as capture:
            sheet.paste(capture.convert("RGB"), (x, 177))
    return sheet

def main():
    captures = {p.stem: p for p in (GALLERY / "390").glob("*.png")}
    if not captures:
        raise SystemExit("Prima genera le catture Flutter a 390 px.")
    order = [captures.pop(name) for name in NAMES if name in captures]
    order.extend(sorted(captures.values()))
    total = (len(order) + 3) // 4
    pages = [page(order[i:i + 4], i // 4 + 1, total) for i in range(0, len(order), 4)]
    pages[0].save(GALLERY / "Allusive-schermate.pdf", save_all=True, append_images=pages[1:],
                  title="Allusive · Schermate di gioco", resolution=145, quality=91)
    for sheet in pages:
        sheet.close()

if __name__ == "__main__":
    main()
