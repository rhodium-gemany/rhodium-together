$base = "D:\RHODIUM\VERMITTLUNGS-PAKET"
$dashDir = "$base\dashboard"
$belege = Get-ChildItem -Path "$base\abrechnung\*.json" -ErrorAction SilentlyContinue | ForEach-Object {
    Get-Content $_.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
}

$anzahl = ($belege | Measure-Object).Count
$gesamtVolumen = ($belege | Measure-Object -Property objektwert_eur -Sum).Sum
$rhodiumNetto = ($belege | Measure-Object -Property rhodium_provision_eur -Sum).Sum
if (-not $gesamtVolumen) { $gesamtVolumen = 0 }
if (-not $rhodiumNetto) { $rhodiumNetto = 0 }

$steuern = [math]::Round($rhodiumNetto * 0.35, 2)
$betrieb = [math]::Round($rhodiumNetto * 0.15, 2)
$reingewinn = [math]::Round($rhodiumNetto * 0.50, 2)
$utc = (Get-Date).ToUniversalTime().ToString("yyyy-MM-dd HH:mm:ss UTC")

$zeilen = ""
foreach ($b in ($belege | Sort-Object zeitstempel_utc -Descending)) {
    $zeilen += "<tr><td>$($b.vorgang_id)</td><td>$($b.zeitstempel_utc)</td><td>$($b.fachgebiet)</td><td>$($b.partner_name)</td><td>$('{0:N2}' -f [double]$b.objektwert_eur) €</td><td>$($b.provisionssatz_prozent) %</td><td class='gold'>$('{0:N2}' -f [double]$b.rhodium_provision_eur) €</td><td><span class='badge'>$($b.status)</span></td></tr>`n"
}
if (-not $zeilen) {
    $zeilen = "<tr><td colspan='8' style='text-align:center;color:#9ca3af;padding:20px;'>0 Vorgaenge – System bereinigt und bereit fuer echte Partner-Leads.</td></tr>"
}

$html = @"
<!DOCTYPE html>
<html lang="de">
<head>
<meta charset="UTF-8">
<meta http-equiv="refresh" content="10">
<title>Rhodium Germany – Live-Cockpit</title>
<style>
  body { background:#0b0f17; color:#e6edf3; font-family:Segoe UI,Arial,sans-serif; margin:0; padding:24px; }
  .header { display:flex; justify-content:space-between; align-items:center; border-bottom:1px solid #1f2937; padding-bottom:16px; margin-bottom:24px; }
  .title { font-size:24px; font-weight:700; }
  .sub { font-size:12px; color:#9ca3af; margin-left:10px; }
  .status { background:#064e3b; color:#34d399; padding:6px 14px; border-radius:20px; font-size:13px; font-weight:600; }
  .grid { display:grid; grid-template-columns:repeat(4, 1fr); gap:16px; margin-bottom:24px; }
  .card { background:#111827; border:1px solid #1f2937; border-radius:10px; padding:18px; }
  .card h3 { margin:0 0 8px 0; font-size:12px; color:#9ca3af; text-transform:uppercase; }
  .val { font-size:24px; font-weight:700; color:#f9fafb; }
  .gold { color:#fbbf24; font-weight:700; }
  .green { color:#34d399; font-weight:700; }
  .split-box { display:grid; grid-template-columns:repeat(3, 1fr); gap:16px; margin-bottom:24px; }
  table { width:stretch; min-width:98vw; border-collapse:collapse; background:#111827; border-radius:10px; overflow:hidden; }
  th, td { padding:12px 14px; text-align:left; border-bottom:1px solid #1f2937; font-size:13px; }
  th { background:#161e2e; color:#9ca3af; font-size:11px; text-transform:uppercase; }
  .badge { background:#1e3a8a; color:#93c5fd; padding:3px 8px; border-radius:6px; font-size:11px; font-weight:600; }
</style>
</head>
<body>
  <div class="header">
    <div><span class="title">RHODIUM GERMANY</span><span class="sub">Made in Germany • Vermittlungs- & Provisions-Cockpit</span></div>
    <div class="status">● BEREIT ($utc)</div>
  </div>
  <div class="grid">
    <div class="card"><h3>Erfasste Vorgänge</h3><div class="val">$anzahl</div></div>
    <div class="card"><h3>Abschluss-Volumen</h3><div class="val">$('{0:N2}' -f [double]$gesamtVolumen) €</div></div>
    <div class="card"><h3>Verdiente Provision</h3><div class="val gold">$('{0:N2}' -f [double]$rhodiumNetto) €</div></div>
    <div class="card"><h3>Lizenz-Zielmodell (B2B)</h3><div class="val green">70 / 30 Verhandlungsbasis</div></div>
  </div>
  <div class="split-box">
    <div class="card"><h3>Rücklage Steuern (35 %)</h3><div class="val">$('{0:N2}' -f $steuern) €</div></div>
    <div class="card"><h3>Betrieb & Server (15 %)</h3><div class="val">$('{0:N2}' -f $betrieb) €</div></div>
    <div class="card"><h3>Freier Reingewinn (50 %)</h3><div class="val green">$('{0:N2}' -f $reingewinn) €</div></div>
  </div>
  <table>
    <thead>
      <tr><th>Vorgang-ID</th><th>Zeitstempel (UTC)</th><th>Fachbereich</th><th>Partner</th><th>Abschlusswert</th><th>Satz (%)</th><th>Provision (€)</th><th>Status</th></tr>
    </thead>
    <tbody>
      $zeilen
    </tbody>
  </table>
</body>
</html>
"@
Set-Content -Path "$dashDir\cockpit.html" -Value $html -Encoding UTF8
