param(
    [string]$Output,
    [switch]$CaptureFrames,
    [switch]$CheckRenderRates,
    [string[]]$Recipes = @('light','thrust','heavy','power_thrust','flourish','charge_wave','flatbread')
)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$console = (Resolve-Path (Join-Path $project '../../Godot_v4.7.2-stable_win64_console.exe')).Path
$window = (Resolve-Path (Join-Path $project '../../Godot_v4.7.2-stable_win64.exe')).Path
if (!$Output) { $Output = Join-Path $project 'evidence/round_11/matrix' }
$Output = [IO.Path]::GetFullPath($Output)
$logs = Join-Path $project 'review/round11-matrix'
[void][IO.Directory]::CreateDirectory($logs)
$verdicts = [Collections.Generic.List[object]]::new()
$failures = [Collections.Generic.List[string]]::new()

function Invoke-MatrixReplay([string]$Recipe, [string]$Case, [string]$View, [int]$Rate, [bool]$SummaryOnly) {
    $entry = "$Recipe/$Case/$View-$Rate"
    $folder = Join-Path $Output $entry
    [void][IO.Directory]::CreateDirectory($folder)
    $summaryPath = Join-Path $folder 'summary.json'
    if (Test-Path -LiteralPath $summaryPath) { Remove-Item -LiteralPath $summaryPath }
    $log = Join-Path $logs "$Recipe-$Case-$View-$Rate.log"
    $gameArgs = @('--path', "`"$project`"", '--fixed-fps', "$Rate", '--quit-after', '600',
        '--log-file', "`"$log`"", '--script', 'res://sandbox/graybox_action/tests/whitebox_matrix_replay.gd',
        '--', '--whitebox', "--matrix-recipe=$Recipe", "--matrix-case=$Case", "--matrix-view=$View",
        "--matrix-rate=$Rate", "`"--matrix-out=$folder`"")
    if ($View -eq 'logic') { $gameArgs = @('--headless') + $gameArgs }
    if ($SummaryOnly) { $gameArgs += '--matrix-summary-only' }
    $binary = if ($View -eq 'logic') { $console } else { $window }
    $result = Start-Process -FilePath $binary -ArgumentList $gameArgs -WindowStyle Hidden -Wait -PassThru
    if ($result.ExitCode -notin 0,3 -or !(Test-Path -LiteralPath $summaryPath) -or
        (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error|Compilation failed' -Quiet)) {
        throw "No trustworthy evidence at $entry ($($result.ExitCode)); see $log"
    }
    $summary = Get-Content -LiteralPath $summaryPath -Raw | ConvertFrom-Json
    if (($result.ExitCode -eq 0) -ne $summary.pass -or $summary.rows -ne 210) {
        throw "Exit status or step-count mismatch at $entry"
    }
    if (!$summary.pass) { $failures.Add("${entry}: $($summary.errors -join '; ')") }
    $verdicts.Add([ordered]@{entry=$entry;pass=$summary.pass;hits=$summary.hit_count;hitstop=$summary.hitstop_count;
        digest=$summary.authority_sha256;charge=$summary.peak_charge_ratio;tip_gap_m=$summary.max_effective_tip_gap_m;
        projectile_gap_m=$summary.max_projectile_gap_xz_m;foot_gap_m=$summary.max_foot_gap_m;
        root_error_m=$summary.root_authority_error_m;marks=$summary.markers;frames=$summary.captured_frames})
    Write-Host "$entry pass=$($summary.pass) hits=$($summary.hit_count) freeze=$($summary.hitstop_count)"
    return $summary
}

foreach ($recipe in $Recipes) {
    $base = Invoke-MatrixReplay $recipe 'showcase' 'logic' 60 $false
    if ($CaptureFrames) {
        foreach ($view in 'clean','overlay') {
            $captured = Invoke-MatrixReplay $recipe 'showcase' $view 60 $false
            if ($captured.authority_sha256 -cne $base.authority_sha256) {
                $failures.Add("$recipe / $view altered movement or battle compared with headless 60 FPS.")
            }
        }
    }
    if ($CheckRenderRates) {
        foreach ($rate in 30,120) {
            $same = Invoke-MatrixReplay $recipe 'showcase' 'logic' $rate $true
            if ($same.authority_sha256 -cne $base.authority_sha256) {
                $failures.Add("$recipe differed at $rate FPS.")
            }
        }
    }
    $scenarios = switch ($recipe) {
        'power_thrust' { 'wall'; 'cancel' }
        'flourish' { 'multi'; 'miss' }
        'charge_wave' { 'wall'; 'wall_late'; 'multi'; 'cancel'; 'miss'; 'charge_short' }
        'flatbread' { 'wall'; 'wall_late'; 'multi'; 'cancel'; 'miss'; 'charge_short'; 'buffer_early' }
    }
    foreach ($case in $scenarios) {
        $baseCase = Invoke-MatrixReplay $recipe $case 'logic' 60 $false
        if ($CheckRenderRates -and $recipe -in 'charge_wave','flatbread' -and $case -in 'wall','wall_late','multi','cancel') {
            foreach ($rate in 30,120) {
                $same = Invoke-MatrixReplay $recipe $case 'logic' $rate $true
                if ($same.authority_sha256 -cne $baseCase.authority_sha256) {
                    $failures.Add("$recipe / $case differed at $rate FPS.")
                }
            }
        }
    }
}

[ordered]@{pass=$failures.Count -eq 0;errors=@($failures);checks=@($verdicts);physics_hz=60} |
    ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $Output 'verdict.json') -Encoding utf8
if ($failures.Count -gt 0) { throw ($failures -join "`n") }
