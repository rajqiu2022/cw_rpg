param([Parameter(Mandatory=$true)][string]$OutputDirectory,[string]$ScenePlan)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Media.SpeechSynthesis.SpeechSynthesizer,Windows.Media.SpeechSynthesis,ContentType=WindowsRuntime]
$streamType = [Windows.Media.SpeechSynthesis.SpeechSynthesisStream,Windows.Media.SpeechSynthesis,ContentType=WindowsRuntime]
$asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetGenericArguments().Length -eq 1 -and
    $_.GetParameters().Length -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
} | Select-Object -First 1
$voice = [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::AllVoices | Where-Object {
    $_.Gender -eq 'Male' -and $_.Language -eq 'zh-CN' -and $_.DisplayName -match 'Kangkang'
} | Select-Object -First 1
if (!$voice) { throw 'Windows Mandarin male voice (Kangkang) is required.' }
$null = New-Item -ItemType Directory -Path $OutputDirectory -Force
$synth = [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::new()
try {
    $synth.Voice = $voice
    Write-Output "$($synth.Voice.DisplayName) / $($synth.Voice.Gender) / $($synth.Voice.Language)"
    # Construct the Chinese literals in UTF-8 for Windows PowerShell 5 compatibility.
    $lead = -join ([char[]]@(0x6321,0x6211,0x8005,0x6B7B,0xFF01))
    $group = -join ([char[]]@(0x76DF,0x4E3B,0x5A01,0x6B66,0xFF01))
    $takes = @(@('leader-winrt',$lead,0.86,0.78), @('group-01',$group,1.03,1.01), @('group-02',$group,0.98,0.91), @('group-03',$group,1.08,1.09))
    if ($ScenePlan) {
        $takes = @((Get-Content -LiteralPath $ScenePlan -Encoding UTF8 -Raw | ConvertFrom-Json).lines | ForEach-Object {
            ,@($_.id, $_.text, $_.rate, $_.pitch)
        })
    }
    foreach ($take in $takes) {
        $synth.Options.SpeakingRate = [double]$take[2]
        $synth.Options.AudioPitch = [double]$take[3]
        $op = $synth.SynthesizeTextToStreamAsync([string]$take[1])
        $task = $asTask.MakeGenericMethod($streamType).Invoke($null,@($op))
        $task.Wait()
        $result = $task.Result
        $source = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($result)
        $dest = [IO.File]::Create((Join-Path $OutputDirectory "$($take[0]).wav"))
        try { $source.CopyTo($dest) } finally { $dest.Dispose(); $source.Dispose(); $result.Dispose() }
    }
} finally { $synth.Dispose() }
