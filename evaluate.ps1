# Compares a run with the approved solutions. Runs locally, without AI.
# Usage: powershell -ExecutionPolicy Bypass -File evaluate.ps1 -Run results\run-1.csv
param([string]$Run = "$PSScriptRoot\results\ergebnisse.csv")
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$solutions = @(Import-Csv "$PSScriptRoot\data\solutions.csv" -Encoding UTF8)
$results = @{}
Import-Csv $Run -Delimiter ';' -Encoding UTF8 | ForEach-Object { $results[[int]$_.mail_id] = $_ }
$mails = @{}
Import-Csv "$PSScriptRoot\data\mails.csv" -Encoding UTF8 | ForEach-Object { $mails[[int]$_.mail_id] = $_ }

# Upper/lower case and repeated spaces do not count as errors
function Get-Norm($value) { ("$value" -replace '\s+', ' ').Trim().ToLowerInvariant() }

# Column names in the CSV files are German, see the table in the README
$fields = 'kategorie', 'kunde', 'produkt', 'menge', 'dringlichkeit', 'unsicher'
$correct = @{}; $fields | ForEach-Object { $correct[$_] = 0 }
$errors = @()
foreach ($s in $solutions) {
  $id = [int]$s.mail_id; $r = $results[$id]
  foreach ($f in $fields) {
    if ($r -and $r.status -eq 'ok' -and (Get-Norm $r.$f) -eq (Get-Norm $s.$f)) { $correct[$f]++ }
    else { $errors += [pscustomobject]@{ mail_id = $id; field = $f; result = $r.$f; solution = $s.$f } }
  }
}

$n = $solutions.Count
"Run: $Run"
foreach ($f in $fields) { "{0,-14} {1} of {2}" -f $f, $correct[$f], $n }
"All six fields correct: $($n - @($errors | Select-Object -ExpandProperty mail_id -Unique).Count) of $n"

# "unsicher" (uncertain) is left out here: this is about errors in the actual details
$content = @($errors | Where-Object field -ne 'unsicher')
$withError = @($content | Select-Object -ExpandProperty mail_id -Unique)
$flagged = @($withError | Where-Object { $results[$_].unsicher -eq 'ja' -or $results[$_].status -ne 'ok' })
"Emails without errors in the details: $($n - $withError.Count) of $n"
"Emails with errors: $($withError.Count), of which flagged for review: $($flagged.Count)"
"Marked as uncertain by the AI in total: $(@($results.Values | Where-Object unsicher -eq 'ja').Count) of $n"

foreach ($g in ($errors | Group-Object mail_id)) {
  $id = [int]$g.Name
  "`n===== Email ${id}: $($mails[$id].betreff)"
  $mails[$id].text
  "--- Reason given by the AI: $($results[$id].begruendung)"
  foreach ($x in $g.Group) { "--- {0}: AI = '{1}' | solution = '{2}'" -f $x.field, $x.result, $x.solution }
}
