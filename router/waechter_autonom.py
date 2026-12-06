import os
import json
import glob
import hashlib
from datetime import datetime, timezone

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EINGANG = os.path.join(BASE, "eingang")
ABRECHNUNG = os.path.join(BASE, "abrechnung")
ERLEDIGT = os.path.join(BASE, "erledigt")
KATALOG_PATH = os.path.join(BASE, "katalog", "BESTAND.json")

os.makedirs(EINGANG, exist_ok=True)
os.makedirs(ABRECHNUNG, exist_ok=True)
os.makedirs(ERLEDIGT, exist_ok=True)


def verarbeite_eingang():
    if not os.path.exists(KATALOG_PATH):
        return
    with open(KATALOG_PATH, "r", encoding="utf-8-sig") as f:
        katalog = json.load(f)

    for datei in sorted(glob.glob(os.path.join(EINGANG, "*.txt"))):
        with open(datei, "r", encoding="utf-8-sig") as f:
            text = f.read().strip()
        if not text:
            os.remove(datei)
            continue

        text_lower = text.lower()
        treffer = None
        for slot in katalog.get("partner_slots", []):
            if any(w.lower() in text_lower for w in slot.get("suchbegriffe", [])):
                treffer = slot
                break

        fachgebiet = treffer["fachgebiet"] if treffer else "Allgemeine Vermittlung"
        partner = treffer["partner_name"] if treffer else "Offener Markt-Lead"
        satz = float(treffer["vereinbarte_provision_prozent"]) if treffer else 2.0

        objektwert = 0.0
        provision_eur = round(objektwert * (satz / 100.0), 2)
        now_utc = datetime.now(timezone.utc)
        utc_str = now_utc.strftime("%Y-%m-%dT%H:%M:%SZ")
        vorgang_id = "VRM-" + now_utc.strftime("%Y%m%d%H%M%S%f")[:17]

        beleg = {
            "vorgang_id": vorgang_id,
            "zeitstempel_utc": utc_str,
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

        ziel_erledigt = os.path.join(ERLEDIGT, os.path.basename(datei))
        if os.path.exists(ziel_erledigt):
            os.remove(ziel_erledigt)
        os.replace(datei, ziel_erledigt)


if __name__ == "__main__":
    verarbeite_eingang()