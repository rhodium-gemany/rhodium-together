$base = "D:\RHODIUM\VERMITTLUNGS-PAKET"
Write-Host "AUTONOMER WAECHTER AKTIV - Ueberwache $base\eingang (Abbruch mit Strg+C)..." -ForegroundColor Cyan

while ($true) {
    $dateien = Get-ChildItem -Path "$base\eingang\*.txt" -ErrorAction SilentlyContinue
    foreach ($f in $dateien) {
        $anfrage = (Get-Content $f.FullName -Raw -Encoding UTF8 -ErrorAction SilentlyContinue)
        if ([string]::IsNullOrWhiteSpace($anfrage)) { continue }
        $bereinigt = ($anfrage -replace '\s+', ' ').Trim()
        $utc = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")

        # Passenden Fach-Agenten wecken
        $trefferAgent = $null
        foreach ($af in Get-ChildItem "$base\agenten\*.json") {
            $cfg = Get-Content $af.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($k in $cfg.suchbegriffe) {
                if ($bereinigt -match [regex]::Escape($k)) { $trefferAgent = $cfg; break }
            }
            if ($trefferAgent) { break }
        }

        if ($trefferAgent) {
            # Abgleich mit bereits aufgenommenem Bestandskatalog
            $katalog = Get-Content "$base\katalog\BESTAND.json" -Raw -Encoding UTF8 | ConvertFrom-Json
            $objektMatch = $katalog | Where-Object { $_.agent -eq $trefferAgent.agent_id } | Select-Object -First 1

            $wert = if ($objektMatch) { [double]$objektMatch.wert_eur } else { 100000 }
            $provGesamt = [math]::Round($wert * ($trefferAgent.standard_provision_prozent / 100), 2)
            $rhodiumNetto = [math]::Round($provGesamt * 0.70, 2)
            $vorgangId = "VRM-" + (Get-Date).ToUniversalTime().ToString("yyyyMMddHHmmssfff")

            $beleg = [PSCustomObject]@{
                vorgang_id = $vorgangId
                zeitstempel_utc = $utc
                agent = $trefferAgent.agent_id
                anfrage = $bereinigt
                katalog_treffer = if ($objektMatch) { $objektMatch.titel } else { "Externe_Partner_Suche" }
                ziel_link = if ($objektMatch) { $objektMatch.partner_link } else { "https://partner-gate.local/suche" }
                objektwert_eur = $wert
                rhodium_provision_70_prozent_eur = $rhodiumNetto
                status = "AUTONOM_GEMATCHT_UND_VERSIEGELT"
            }
            $jsonRaw = $beleg | ConvertTo-Json -Depth 3
            $sha = [System.BitConverter]::ToString((New-Object Security.Cryptography.SHA256Managed).ComputeHash([Text.Encoding]::UTF8.GetBytes($jsonRaw))).Replace("-", "")
            $beleg | Add-Member -NotePropertyName "sha256_siegel" -NotePropertyValue $sha
            $beleg | ConvertTo-Json -Depth 3 | Set-Content -Path "$base\abrechnung\$vorgangId.json" -Encoding UTF8

            Write-Host "[$utc] MATCH: $($trefferAgent.bezeichnung) -> $($beleg.katalog_treffer) | Provision: $rhodiumNetto EUR" -ForegroundColor Green
        } else {
            Write-Host "[$utc] ABGEWIESEN: Kein Fachgebiet erkannt ($($f.Name))" -ForegroundColor Yellow
        }

        Move-Item -Path $f.FullName -Destination "$base\erledigt\$($f.Name)" -Force
    }
    Start-Sleep -Seconds 2
}
