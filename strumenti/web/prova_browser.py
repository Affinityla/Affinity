"""Verifica il primo Solo usando tastiera fisica, percentuali e salvataggio del browser."""
import argparse
import json
from time import monotonic
from pathlib import Path
from playwright.sync_api import sync_playwright

parser = argparse.ArgumentParser()
parser.add_argument("url")
parser.add_argument("--chromium")
args = parser.parse_args()
catalogo = json.loads((Path(__file__).resolve().parents[2] / "apps/gioco/assets/dati/enigmi.json").read_text())
primo = catalogo["percorsi"]["solo"][0]
soluzione = next(e["parola"] for e in catalogo["enigmi"] if e["id"] == primo)

def accessibilita(pagina):
    pagina.locator("flt-semantics-placeholder").first.dispatch_event("click", timeout=60000)

def attendi_testo(page, testo):
    fine = monotonic() + 25
    while monotonic() < fine:
        albero = page.locator("body").aria_snapshot()
        if testo.casefold() in albero.casefold():
            return
        page.wait_for_timeout(180)
    raise AssertionError(f"Testo assente: {testo}\n{albero[:1000]}")

with sync_playwright() as pw:
    browser = pw.chromium.launch(executable_path=args.chromium, args=["--enable-unsafe-swiftshader", "--use-angle=swiftshader"])
    for width, height in [(390, 844), (1280, 800)]:
        context = browser.new_context(viewport={"width": width, "height": height})
        page = context.new_page()
        page.set_default_timeout(30000)
        page.goto(args.url, wait_until="domcontentloaded")
        accessibilita(page)
        page.get_by_role("button", name="Altro indizio").wait_for()
        page.keyboard.type("mare")
        attendi_testo(page, "mare")
        page.keyboard.press("Enter")
        attendi_testo(page, "% AFFINITÀ")
        page.get_by_role("button", name="Altro indizio").click()
        page.get_by_role("img", name="Indizio 2", exact=False).first.wait_for()
        # Dopo il clic l'indizio ha il focus. La tastiera su schermo rimane utilizzabile.
        for lettera in soluzione:
            page.get_by_role("button", name=lettera, exact=True).first.click()
        page.get_by_role("button", name="Invia", exact=True).click()
        page.get_by_role("button", name="Continua", exact=True).click(timeout=40000)
        page.get_by_role("button", name="Entra come ospite").click()
        attendi_testo(page, "Surrexi")
        stato = page.evaluate("() => localStorage.getItem('flutter.affinity-intro')")
        assert stato == "true", stato
        page.reload(wait_until="domcontentloaded")
        accessibilita(page)
        attendi_testo(page, "Entra come ospite")
        print(f"{width}×{height}: tentativo, indizio, soluzione, Home e riapertura superati", flush=True)
        context.close()
    # Un ospite che riapre il vecchio sito ritrova il salvataggio IndexedDB.
    context = browser.new_context()
    page = context.new_page()
    page.goto(args.url.rstrip("/") + "/gioco/manifest.json")
    page.evaluate("""() => new Promise((ok, no) => {
        const r = indexedDB.open('AFFINITY_Persistent_V1', 1);
        r.onupgradeneeded = () => r.result.createObjectStore('kv');
        r.onerror = no;
        r.onsuccess = () => {
          const db = r.result, tx = db.transaction('kv','readwrite');
          tx.objectStore('kv').put(JSON.stringify({coins:83, xp:190, solved:{abc:true}}), 'affinity-mini-v1');
          tx.oncomplete = () => { db.close(); ok(); };
          tx.onerror = no;
        };
    })""")
    page.goto(args.url, wait_until="domcontentloaded")
    page.wait_for_function("() => localStorage.getItem('allusive-web-migrazione-1') === '1'")
    dati = page.evaluate("() => JSON.parse(JSON.parse(localStorage.getItem('flutter.affinity-progressi-v1')))")
    assert dati["punti"] == 190 and dati["monete"] == 83 and dati["risolti"] == ["abc"]
    print("Migrazione dell’ospite da IndexedDB superata", flush=True)
    context.close()
    browser.close()
