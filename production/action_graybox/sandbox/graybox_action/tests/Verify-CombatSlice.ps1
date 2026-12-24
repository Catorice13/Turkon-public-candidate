param([string]$Output, [ValidateRange(-1,3)][int]$BreadStage = -1)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$engine = (Resolve-Path (Join-Path $project '../../Godot_v4.7.2-stable_win64_console.exe')).Path
$window = (Resolve-Path (Join-Path $project '../../Godot_v4.7.2-stable_win64.exe')).Path
if (!$Output) { $Output = Join-Path $project $(if ($BreadStage -ge 0) {"review/round14-full-$BreadStage"} else {'review/combat-slice-current'}) }
$root = [IO.Path]::GetFullPath($Output)
$logs = Join-Path $project "review/combat-slice-stage-$BreadStage"
[void][IO.Directory]::CreateDirectory($logs)
$issues = [Collections.Generic.List[string]]::new()
$results = [Collections.Generic.List[object]]::new()
$standard = @{}

function Invoke-Slice([string]$Case, [int]$Rate, [string]$View, [int]$Grade, [int]$AB = 0, [bool]$Before = $false) {
    $key = "$(if ($Before) {'before'} else {'candidate'})/$Case/$View-$Rate-g$Grade-ab$AB"
    $dir = Join-Path $root $key
    [void][IO.Directory]::CreateDirectory($dir)
    $summary = Join-Path $dir 'summary.json'
    if (Test-Path -LiteralPath $summary) { Remove-Item -LiteralPath $summary }
    $log = Join-Path $logs ($key.Replace('/','-') + '.log')
    $arguments = @('--path',"`"$project`"",'--fixed-fps',$Rate,'--quit-after','750','--log-file',"`"$log`"",
        '--script','res://sandbox/graybox_action/tests/combat_slice_replay.gd','--',
        "--case=$Case","--rate=$Rate","--ab=$AB", "--hold-grade=$Grade", "`"--out=$dir`"")
    $arguments += $(if ($Before) {'--whitebox'} else {'--combat-slice'})
    if ($BreadStage -ge 0) { $arguments += "--bread-stage=$BreadStage" }
    if ($View -ne 'logic') { $arguments += '--slice-frames' }
    if ($View -eq 'clean') { $arguments += '--slice-clean' }
    if ($View -eq 'logic') { $arguments = @('--headless') + $arguments }
    $run = Start-Process -FilePath $(if ($View -eq 'logic') { $engine } else { $window }) -ArgumentList $arguments -WindowStyle Hidden -Wait -PassThru
    if ($run.ExitCode -notin 0,3 -or !(Test-Path -LiteralPath $summary) -or
        (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error|Compilation failed' -Quiet)) {
        throw "No trustworthy result for $key; see $log"
    }
    $report = Get-Content -LiteralPath $summary -Raw | ConvertFrom-Json
    if ($report.rows -ne 230 -or (($run.ExitCode -eq 0) -ne $report.pass)) { throw "Incomplete $key" }
    $results.Add([ordered]@{entry=$key;pass=$report.pass;digest=$report.digest;checks=@($report.checks);
        hold_steps=$report.hold_steps;guard_m=$report.min_margin_m;exit_step_m=$report.exit_max_step_m})
    if (!$report.pass) { $issues.Add("${key}: $($report.checks -join '; ')") }
    Write-Host "$key pass=$($report.pass)"
    return $report
}

foreach ($case in 'gap','assist','heavy','charge','double') {
    $base = Invoke-Slice $case 60 'overlay' 1 0 $true
    if ($case -eq 'gap' -and $base.counts.Hit) { $issues.Add('Unassisted baseline did not reproduce the miss.') }
}
foreach ($case in 'gap','assist','cone','wall','close','combo','double','double_cancel','charge','charge_cancel','charge_move','charge_tap','heavy','heavy_buffer','multi','multi_same') {
    $base = Invoke-Slice $case 60 'overlay' 1
    $standard[$case] = $base
    if ($case -in 'gap','combo','double_cancel','charge','charge_cancel','multi_same','wall') {
        foreach ($rate in 30,120) {
            $other = Invoke-Slice $case $rate 'logic' 1
            if ($base.digest -cne $other.digest) { $issues.Add("$case authority changed at $rate FPS.") }
        }
    }
}
foreach ($case in 'combo','double','heavy','charge') { $null = Invoke-Slice $case 60 'clean' 1 }
foreach ($case in 'heavy','charge') {
    foreach ($grade in 0,2) {
        $other = Invoke-Slice $case 60 'overlay' $grade
        if ($standard[$case].digest -cne $other.digest) { $issues.Add("$case grade $grade altered the authority timeline.") }
    }
}
foreach ($case in 'ab_light','ab_heavy') {
    $a = Invoke-Slice $case 60 'overlay' 1 0
    $b = Invoke-Slice $case 60 'overlay' 1 1
    if ($a.digest -ceq $b.digest) { $issues.Add("$case did not exercise A/B separation.") }
}
[ordered]@{pass=$issues.Count -eq 0;errors=@($issues);checks=@($results);physics_hz=60} |
    ConvertTo-Json -Depth 7 | Set-Content -LiteralPath (Join-Path $root 'verdict.json') -Encoding utf8
if ($issues.Count) { throw ($issues -join "`n") }
