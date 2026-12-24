param([string]$Output)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$window = (Resolve-Path (Join-Path $project '../../Godot_v4.7.2-stable_win64.exe')).Path
if (!$Output) { $Output = Join-Path $project 'evidence/round_13/guard' }
$outputPath = [IO.Path]::GetFullPath($Output)
$logs = Join-Path $project 'review/round13-guard'
[void][IO.Directory]::CreateDirectory($logs)
$pins = [ordered]@{
    ab_light = '32,33,34,35'; heavy = '47,48,49'; gap = '25,26,27,28,29'; close = '25,26,27,28'
    double = '27,28,29,33,35'; charge = '67,88,93,97,106,107,108'; wall_sweep = '32,33,34,36,37,38'
    turn_heavy = '47,48,49'
}
$pairs = @()
foreach ($case in $pins.Keys) {
    $reports = @{}
    foreach ($variant in 'off','on') {
        $dir = Join-Path $outputPath "$case/$variant"
        [void][IO.Directory]::CreateDirectory($dir)
        $summary = Join-Path $dir 'summary.json'
        if (Test-Path -LiteralPath $summary) { Remove-Item -LiteralPath $summary }
        $log = Join-Path $logs "$case-$variant.log"
        $game = @('--path',"`"$project`"",'--fixed-fps',60,'--quit-after','500','--log-file',"`"$log`"",
            '--script','res://sandbox/graybox_action/tests/combat_slice_replay.gd','--','--combat-slice','--bread-stage=0','--bread-impact=legacy',
            "--case=$case", "`"--out=$dir`"", '--slice-frames', "--slice-pins=$($pins[$case])")
        if ($variant -eq 'on') { $game += '--experimental-torso-guard' }
        $run = Start-Process -FilePath $window -ArgumentList $game -WindowStyle Hidden -Wait -PassThru
        if ($run.ExitCode -ne 0 -or !(Test-Path -LiteralPath $summary) -or
            (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error|Compilation failed' -Quiet)) {
            throw "No passing diagnostic replay ($case/$variant); see $log"
        }
        $reports[$variant] = Get-Content -LiteralPath $summary -Raw | ConvertFrom-Json
        if ($reports[$variant].sampled_view_steps -ne 230 -or $reports[$variant].experimental_torso_guard -ne ($variant -eq 'on')) {
            throw "$case/$variant did not sample every physics step in the intended mode."
        }
    }
    if ($reports.off.digest -cne $reports.on.digest) { throw "$case changed the authoritative trace." }
    $off = Import-Csv -LiteralPath (Join-Path $outputPath "$case/off/steps.csv")
    $on = Import-Csv -LiteralPath (Join-Path $outputPath "$case/on/steps.csv")
    if ($off | Where-Object { $_.guard_rules -ne '[]' }) { throw "${case}: default mode still used a hard guard rule." }
    $source = @($on | Where-Object { $_.guard_rules -match 'hard_tip_lift|alternate_shaft_axis|replace_tail_chain|outboard_stow' })
    $firstLift = $source | Where-Object { $_.guard_rules -match 'hard_tip_lift' } | Select-Object -First 1
    $pairs += [ordered]@{case=$case; same_authority=$true; sampled_steps=$reports.off.sampled_view_steps;
        penetrations_off=$reports.off.penetration_samples; penetrations_on=$reports.on.penetration_samples;
        first_hard_lift_tick=$(if ($firstLift) {[int]$firstLift.tick} else {$null});
        hits=$reports.off.counts.Hit; hold_steps=$reports.off.hold_steps}
    Write-Host "$case : same authority; $($reports.off.sampled_view_steps) visual samples per variant"
}
[ordered]@{pass=$true;physics_hz=60;view_fps=60;pairs=$pairs} |
    ConvertTo-Json -Depth 7 | Set-Content -LiteralPath (Join-Path $outputPath 'verdict.json') -Encoding utf8
