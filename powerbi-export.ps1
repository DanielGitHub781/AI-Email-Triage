# Builds the CSV files for Power BI from the saved runs. Runs locally, without AI.
# results\runs.csv lists the runs to include. New run = new line there.
# Usage: powershell -ExecutionPolicy Bypass -File powerbi-export.ps1
$ErrorActionPreference = 'Stop'
$fields = 'kategorie', 'kunde', 'produkt', 'menge', 'dringlichkeit', 'unsicher'

# Same rule as in evaluate.ps1: upper/lower case and repeated spaces do not count
function Get-Norm($value) { ("$value" -replace '\s+', ' ').Trim().ToLowerInvariant() }

$mailRows = @(); $fieldRows = @()
foreach ($r in Import-Csv "$PSScriptRoot\results\runs.csv" -Encoding UTF8) {
  $solutions = @{}
  Import-Csv (Join-Path $PSScriptRoot $r.loesungen) -Encoding UTF8 | ForEach-Object { $solutions[[int]$_.mail_id] = $_ }
  $results = @(Import-Csv (Join-Path $PSScriptRoot $r.ergebnisse) -Delimiter ';' -Encoding UTF8)
  if ($results.Count -ne $solutions.Count) { throw "$($r.lauf): $($results.Count) results but $($solutions.Count) solutions" }

  foreach ($e in $results) {
    $id = [int]$e.mail_id; $l = $solutions[$id]
    if (-not $l) { throw "$($r.lauf): no solution for email $id" }
    $allCorrect = 1
    foreach ($f in $fields) {
      $ok = [int]($e.status -eq 'ok' -and (Get-Norm $e.$f) -eq (Get-Norm $l.$f))
      if (-not $ok) { $allCorrect = 0 }
      $fieldRows += [pscustomobject][ordered]@{ lauf = $r.lauf; testsatz = $r.testsatz; mail_id = $id; feld = $f; erwartet = $l.$f; erkannt = $e.$f; richtig = $ok }
    }
    $mailRows += [pscustomobject][ordered]@{
      lauf = $r.lauf; testsatz = $r.testsatz; mail_id = $id; betreff = $e.betreff
      kategorie = $e.kategorie; kunde = $e.kunde; produkt = $e.produkt; menge = $e.menge
      dringlichkeit = $e.dringlichkeit; unsicher = $e.unsicher; begruendung = $e.begruendung
      status = $e.status; fehler = $e.fehler; komplett_richtig = $allCorrect
    }
  }
}

$target = "$PSScriptRoot\powerbi"
New-Item -ItemType Directory -Force $target | Out-Null
$mailRows | Export-Csv "$target\mails_ergebnisse.csv" -NoTypeInformation -Encoding UTF8
$fieldRows | Export-Csv "$target\feld_auswertung.csv" -NoTypeInformation -Encoding UTF8

# For the dashboard: latest n8n results together with the email text. Without solutions.
$current = @{}
Import-Csv "$PSScriptRoot\results\ergebnisse.csv" -Delimiter ';' -Encoding UTF8 | ForEach-Object { $current[[int]$_.mail_id] = $_ }
$inbox = foreach ($m in Import-Csv "$PSScriptRoot\data\mails.csv" -Encoding UTF8) {
  $e = $current[[int]$m.mail_id]
  if (-not $e -or $e.betreff -cne $m.betreff) { throw "Email $($m.mail_id): result does not match mails.csv, please run the n8n workflow again" }
  [pscustomobject][ordered]@{
    mail_id = [int]$m.mail_id; absender = $m.absender; betreff = $m.betreff; text = $m.text
    kategorie = $e.kategorie; kunde = $e.kunde; produkt = $e.produkt; menge = $e.menge
    dringlichkeit = $e.dringlichkeit; unsicher = $e.unsicher; begruendung = $e.begruendung; status = $e.status
  }
}
$inbox | Export-Csv "$target\posteingang.csv" -NoTypeInformation -Encoding UTF8
"Inbox: $(@($inbox).Count) emails"

foreach ($g in ($mailRows | Group-Object lauf, testsatz)) {
  "{0}: {1} of {2} emails fully correct" -f $g.Name, ($g.Group | Measure-Object komplett_richtig -Sum).Sum, $g.Count
}
