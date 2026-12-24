param([string]$Output)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$engine = (Resolve-Path (Join-Path $project '../../Godot_v4.7.2-stable_win64_console.exe')).Path
if (!$Output) { $Output = Join-Path $project 'evidence/round_16/space' }
$outputPath = [IO.Path]::GetFullPath($Output)
$logs = Join-Path $project 'review/round16-space'
[void][IO.Directory]::CreateDirectory($logs)
$digests = @{}
foreach ($rate in 30,60,120) {
    $dir = Join-Path $outputPath $rate
    [void][IO.Directory]::CreateDirectory($dir)
    $log = Join-Path $logs "$rate.log"
    $argsForGame = @('--headless','--path',"`"$project`"",'--log-file',"`"$log`"",'--fixed-fps',$rate,
        '--quit-after','1900','--script','res://sandbox/graybox_action/tests/skill_space_replay.gd','--',"`"--out=$dir`"")
    $process = Start-Process -FilePath $engine -ArgumentList $argsForGame -WindowStyle Hidden -Wait -PassThru
    $report = Get-Content -LiteralPath (Join-Path $dir 'verdict.json') -Raw | ConvertFrom-Json
    if ($process.ExitCode -ne 0 -or !$report.pass -or !$report.checks.Count -or
        (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error|Compilation failed' -Quiet)) {
        throw "Failed space ability checks at $rate FPS. See $log."
    }
    $digests[$rate] = $report.digest
    Write-Host ("{0} FPS: {1} space cases passed; digest {2}" -f $rate,$report.checks.Count,$report.digest)
}
if ($digests[30] -cne $digests[60] -or $digests[60] -cne $digests[120]) {
    throw 'Space authority changed between 30/60/120 FPS.'
}
