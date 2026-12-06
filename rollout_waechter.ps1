$ErrorActionPreference = "Stop"
$verboten = @("Mama-Box", "Mutterbox", "Forschungsbox", "Forscher-Box", "Arbeiter-Box", "innerer Kern", "p gleich null", "100 % Ausfall", "100% Ausfall")
$repos = @("D:\RHODIUM\ENTERPRISE-REPO", "D:\RHODIUM\VERMITTLUNGS-PAKET")
$fehler = 0

foreach ($repo in $repos) {
    Get-ChildItem -Path $repo -Recurse -File | Where-Object { $_.Extension -in ".md", ".html", ".json", ".py", ".ps1" -and $_.Name -ne "rollout_waechter.ps1" } | ForEach-Object {
        $inhalt = Get-Content $_.FullName -Raw -Encoding UTF8
        foreach ($wort in $verboten) {
            if ($inhalt -match [regex]::Escape($wort)) {
                Write-Host "[ALARM] Verbotener Begriff '$wort' in $($_.FullName)" -ForegroundColor Red
                $fehler++
            }
        }
    }
}

if ($fehler -eq 0) {
    Write-Host "[OK] RUECKWAERTS-AUDIT BESTANDEN: 0 Wording-Verstoesse, alle Systeme bereit fuer naechste Rollout-Stufe." -ForegroundColor Green
} else {
    throw "Rollout gestoppt: $fehler Verstoesse gefunden!"
}