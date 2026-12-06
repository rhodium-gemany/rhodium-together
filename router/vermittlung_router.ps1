param([Parameter(Mandatory=$true)][string]$Suchanfrage, [double]$GeschaetzterObjektwert = 100000)
$base = "D:\RHODIUM\VERMITTLUNGS-PAKET"
$bereinigt = ($Suchanfrage -replace '\s+', ' ').Trim()
$utc = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
$trefferAgent = $null

foreach ($file in Get-ChildItem "$base\agenten\*.json") {
    $cfg = Get-Content $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($k in $cfg.suchbegriffe) {
        if ($bereinigt -match [regex]::Escape($k)) { $trefferAgent = $cfg; break }
    }
    if ($trefferAgent) { break }
}

if (-not $trefferAgent) {
    Write-Host "ABGEWIESEN AN DER SCHNITTSTELLE - Kein passender Fach-Agent zustaendig." -ForegroundColor Yellow
    exit
}

$provGesamt = [math]::Round($GeschaetzterObjektwert * ($trefferAgent.standard_provision_prozent / 100), 2)
$rhodiumNetto = [math]::Round($provGesamt * 0.70, 2)
$partnerAnteil = [math]::Round($provGesamt * 0.30, 2)
$vorgangId = "VRM-" + (Get-Date).ToUniversalTime().ToString("yyyyMMddHHmmss")

$beleg = [PSCustomObject]@{
    vorgang_id = $vorgangId
    zeitstempel_utc = $utc
    zustaendiger_agent = $trefferAgent.agent_id
    fachgebiet = $trefferAgent.bezeichnung
    bereinigte_anfrage = $bereinigt
    objektwert_eur = $GeschaetzterObjektwert
    provision_gesamt_eur = $provGesamt
    rhodium_anteil_70_prozent_eur = $rhodiumNetto
    partner_anteil_30_prozent_eur = $partnerAnteil
    status = "VERSIEGELT_UND_WEITERGELEITET"
}

$jsonBeleg = $beleg | ConvertTo-Json -Depth 3
$sha = [System.BitConverter]::ToString((New-Object Security.Cryptography.SHA256Managed).ComputeHash([Text.Encoding]::UTF8.GetBytes($jsonBeleg))).Replace("-", "")
$beleg | Add-Member -NotePropertyName "sha256_siegel" -NotePropertyValue $sha
$beleg | ConvertTo-Json -Depth 3 | Set-Content -Path "$base\abrechnung\$vorgangId.json" -Encoding UTF8
Write-Host "MATCH & SIEGEL ERZEUGT: $vorgangId -> $($trefferAgent.bezeichnung) | Rhodium-Anteil: $rhodiumNetto EUR | SHA256: $sha" -ForegroundColor Green
