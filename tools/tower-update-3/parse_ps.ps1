# Parses every script in .\ps-check with Windows PowerShell's own parser. Nothing is run.
param([string]$Dir)
$bad = 0; $n = 0
foreach ($f in (Get-ChildItem -LiteralPath $Dir -Filter *.ps1)) {
    $n++
    $tokens = $null; $errs = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errs)
    if ($errs -and $errs.Count) {
        $bad++
        $first = @($errs | Select-Object -First 3 | ForEach-Object { 'line ' + $_.Extent.StartLineNumber + ': ' + $_.Message }) -join ' | '
        Write-Output ("FAIL  " + $f.Name + ": " + $first)
    }
}
Write-Output ("PowerShell " + $PSVersionTable.PSVersion + ": " + ($n - $bad) + " of " + $n + " scripts parse cleanly")
if ($bad) { exit 1 } else { exit 0 }
