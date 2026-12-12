param([string]$Edit, [string]$Work)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Speech
$s = [System.Speech.Synthesis.SpeechSynthesizer]::new()
try {
  $s.SelectVoice('Microsoft Kangkang')
  $s.Rate = 0
  $rows = Get-Content -Raw -Encoding utf8 -LiteralPath $Edit | ConvertFrom-Json
  foreach ($row in $rows) {
    $s.SetOutputToWaveFile((Join-Path $Work ($row[0]+'.wav')))
    $s.Speak($row[2])
    $s.SetOutputToNull()
  }
} finally { $s.Dispose() }
