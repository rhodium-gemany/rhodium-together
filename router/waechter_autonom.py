import os, json, glob, hashlib
from datetime import datetime, timezone

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EINGANG = os.path.join(BASE, "eingang")
ABRECHNUNG = os.path.join(BASE, "abrechnung")
KATALOG_PATH = os.path.join(BASE, "katalog", "BESTAND.json")

os.makedirs(EINGANG, exist_ok=True)
os.makedirs(ABRECHNUNG, exist_ok=True)

with open(KATALOG_PATH, "r", encoding="utf-8") as f:
    katalog = json.load(f)

for datei in glob.glob(os.path.join(EINGANG, "*.txt")):
    with open(datei, "r", encoding="utf-8") as f:
        text = f.read().strip()
    if not text:
        continue

    text_lower = text.lower()
    treffer = None
    for slot in katalog.get("partner_slots", []):
        if any(w in text_lower for w in slot.get("suchbegriffe", [])):
            treffer = slot
            break

    fachgebiet = treffer["fachgebiet"] if treffer else "Allgemeine Vermittlung"
    partner = treffer["partner_name"] if treffer else "Offener Markt-Lead"
    satz = float(treffer["vereinbarte_provision_prozent"]) if treffer else 2.0

    # Geschaetzter Referenzwert nur aus expliziter Angabe oder 0, solange kein Abschluss vorliegt
    objektwert = 0.0
    provision_eur = round(objektwert * (satz / 100.0), 2)
    utc_now = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    vorgang_id = "VRM-" + datetime.now(timezone.utc).strftime("%Y%m%d%H%M%S")

    beleg = {
        "vorgang_id": vorgang_id,
        "zeitstempel_utc": utc_now,
        "fachgebiet": fachgebiet,
        "partner_name": partner,
        "anfrage_kurz": text[:80],
        "objektwert_eur": objektwert,
        "provisionssatz_prozent": satz,
        "rhodium_provision_eur": provision_eur,
        "status": "LEAD_ERFASST_OFFEN"
    }
    raw = json.dumps(beleg, sort_keys=True, ensure_ascii=False).encode("utf-8")
    beleg["sha256_siegel"] = hashlib.sha256(raw).hexdigest()

    out_path = os.path.join(ABRECHNUNG, f"{vorgang_id}.json")
    with open(out_path, "w", encoding="utf-8") as out:
        json.dump(beleg, out, indent=2, ensure_ascii=False)

    os.remove(datei)
