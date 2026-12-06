import os, sys, json, time, hashlib
from datetime import datetime, timezone

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EINGANG = os.path.join(BASE, "eingang")
AGENTEN_DIR = os.path.join(BASE, "agenten")
KATALOG_FILE = os.path.join(BASE, "katalog", "BESTAND.json")
ABRECHNUNG = os.path.join(BASE, "abrechnung")
ERLEDIGT = os.path.join(BASE, "erledigt")

for d in [EINGANG, ABRECHNUNG, ERLEDIGT]:
    os.makedirs(d, exist_ok=True)

def load_json(path, default):
    if not os.path.exists(path):
        return default
    with open(path, "r", encoding="utf-8-sig") as f:
        return json.load(f)

def verarbeite_eingang():
    treffer_anzahl = 0
    for fname in os.listdir(EINGANG):
        if not fname.endswith(".txt"):
            continue
        fpath = os.path.join(EINGANG, fname)
        try:
            with open(fpath, "r", encoding="utf-8-sig") as f:
                anfrage = " ".join(f.read().split()).strip()
            if not anfrage:
                continue

            utc = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
            treffer_agent = None

            for af in os.listdir(AGENTEN_DIR):
                if not af.endswith(".json"):
                    continue
                cfg = load_json(os.path.join(AGENTEN_DIR, af), {})
                for key in cfg.get("suchbegriffe", []):
                    if key.lower() in anfrage.lower():
                        treffer_agent = cfg
                        break
                if treffer_agent:
                    break

            if treffer_agent:
                katalog = load_json(KATALOG_FILE, [])
                if isinstance(katalog, dict):
                    katalog = [katalog]
                match = next((x for x in katalog if x.get("agent") == treffer_agent["agent_id"]), None)
                wert = float(match["wert_eur"]) if match else 100000.0
                prov_gesamt = round(wert * (float(treffer_agent["standard_provision_prozent"]) / 100.0), 2)
                rhodium_netto = round(prov_gesamt * 0.70, 2)
                vorgang_id = "VRM-" + datetime.now(timezone.utc).strftime("%Y%m%d%H%M%S%f")[:17]

                beleg = {
                    "vorgang_id": vorgang_id,
                    "zeitstempel_utc": utc,
                    "agent": treffer_agent["agent_id"],
                    "fachgebiet": treffer_agent["bezeichnung"],
                    "anfrage": anfrage,
                    "katalog_treffer": match["titel"] if match else "Externe_Partner_Suche",
                    "ziel_link": match["partner_link"] if match else "https://partner-gate.local/suche",
                    "objektwert_eur": wert,
                    "rhodium_provision_70_prozent_eur": rhodium_netto,
                    "status": "CLOUD_24_7_GEMATCHT_UND_VERSIEGELT"
                }
                raw = json.dumps(beleg, ensure_ascii=False, indent=2)
                beleg["sha256_siegel"] = hashlib.sha256(raw.encode("utf-8")).hexdigest().upper()

                with open(os.path.join(ABRECHNUNG, f"{vorgang_id}.json"), "w", encoding="utf-8") as out:
                    json.dump(beleg, out, ensure_ascii=False, indent=2)

                print(f"[{utc}] MATCH -> {treffer_agent['bezeichnung']} | Provision: {rhodium_netto} EUR", flush=True)
                treffer_anzahl += 1
            else:
                print(f"[{utc}] ABGEWIESEN -> Kein Fachgebiet erkannt ({fname})", flush=True)

            os.replace(fpath, os.path.join(ERLEDIGT, fname))
        except Exception as e:
            print(f"[FAIL-SAFE] Fehler bei {fname}: {e}", flush=True)
    return treffer_anzahl

if __name__ == "__main__":
    if "--once" in sys.argv:
        verarbeite_eingang()
    else:
        print("[RHODIUM TOGETHER] 24/7 Autonomer Container-Waechter gestartet...", flush=True)
        while True:
            verarbeite_eingang()
            time.sleep(2)
