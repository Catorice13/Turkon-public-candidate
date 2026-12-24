param([string]$Output)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$godot = (Resolve-Path (Join-Path $project '../../Godot_v4.7.2-stable_win64.exe')).Path
if (!$Output) { $Output = Join-Path $project 'evidence/round_14/rail' }
$root = [IO.Path]::GetFullPath($Output)
$logs = Join-Path $project 'review/round14-rail'
[void][IO.Directory]::CreateDirectory($logs)
$cases = [ordered]@{
    wall_sweep = '32,33,35,37,38,39'
    close = '24,26,27,29,32'
    level_light = '23,27,30,34,37'
    heavy = '35,38,42,45,48'
    double = '28,32,33,35,37'
    charge = '67,88,93,97,104,110'
    multi_same = '35,38,45'
    combo = '27,44,63,67,70,98'
}
$rows = [Collections.Generic.List[object]]::new()
$errors = [Collections.Generic.List[string]]::new()

function Read-Vectors($file) {
    @(Import-Csv -LiteralPath $file | ForEach-Object {
        $sections = ConvertFrom-Json -InputObject $_.section_transforms -NoEnumerate
        $tip = ConvertFrom-Json -InputObject $_.tip_view -NoEnumerate
        $transforms = @($sections | ForEach-Object {
            @{
                point = [Numerics.Vector3]::new($_.center[0], $_.center[1], $_.center[2])
                rotation = [Numerics.Quaternion]::new($_.rotation[0], $_.rotation[1], $_.rotation[2], $_.rotation[3])
            }
        })
        @{ tip = [Numerics.Vector3]::new($tip[0], $tip[1], $tip[2]); sections = $transforms }
    })
}

function Compare-AddedMotion($base, $changed) {
    $whole = 0.0; $step = 0.0; $turn = 0.0; $tip = 0.0; $last = $null
    for ($i = 0; $i -lt $base.Count; $i++) {
        $a = $base[$i]; $b = $changed[$i]
        if ($a.sections.Count -ne 3 -or $b.sections.Count -ne 3) { $last = $null; continue }
        $r = @(foreach ($part in 0..2) {
            @{
                point = [Numerics.Vector3]::Subtract($b.sections[$part].point, $a.sections[$part].point)
                rotation = [Numerics.Quaternion]::Normalize([Numerics.Quaternion]::Multiply(
                    $b.sections[$part].rotation, [Numerics.Quaternion]::Inverse($a.sections[$part].rotation)))
            }
        })
        $tipDelta = [Numerics.Vector3]::Subtract($b.tip, $a.tip)
        foreach ($part in 0..2) {
            $whole = [Math]::Max($whole, $r[$part].point.Length())
            if ($null -ne $last) {
                $step = [Math]::Max($step, [Numerics.Vector3]::Distance($r[$part].point, $last.sections[$part].point))
                $dot = [Math]::Min(1.0, [Math]::Abs([Numerics.Quaternion]::Dot($r[$part].rotation, $last.sections[$part].rotation)))
                $turn = [Math]::Max($turn, [Math]::Acos($dot) * 360.0 / [Math]::PI)
                $tip = [Math]::Max($tip, [Numerics.Vector3]::Distance($tipDelta, $last.tip) * 60.0)
            }
        }
        $last = @{sections=$r;tip=$tipDelta}
    }
    [ordered]@{max_offset_m=$whole;max_step_residual_m=$step;max_step_residual_deg=$turn;max_tip_residual_mps=$tip}
}

foreach ($case in $cases.Keys) {
    $reference = $null
    $former = $null
    foreach ($stage in 0..3) {
        $dir = Join-Path $root "stage-$stage/$case"
        [void][IO.Directory]::CreateDirectory($dir)
        $summary = Join-Path $dir 'summary.json'
        if (Test-Path -LiteralPath $summary) { Remove-Item -LiteralPath $summary }
        $log = Join-Path $logs "$case-$stage.log"
        $argsForGame = @('--path',"`"$project`"",'--fixed-fps','60','--quit-after','520','--log-file',"`"$log`"",
            '--script','res://sandbox/graybox_action/tests/combat_slice_replay.gd','--','--combat-slice',
            "--case=$case","--bread-stage=$stage",'--bread-impact=legacy',"`"--out=$dir`"",'--slice-frames',"--slice-pins=$($cases[$case])")
        $run = Start-Process -FilePath $godot -ArgumentList $argsForGame -WindowStyle Hidden -Wait -PassThru
        if ($run.ExitCode -notin 0,3 -or !(Test-Path -LiteralPath $summary) -or
            (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error|Compilation failed' -Quiet)) {
            throw "No trustworthy rail replay at $case/$stage ($($run.ExitCode)); see $log"
        }
        $result = Get-Content -LiteralPath $summary -Raw | ConvertFrom-Json
        $m = $result.rail
        if ($stage -eq 0) { $reference = $result }
        $id = "$case/stage-$stage"
        if (!$result.pass -or $result.sampled_view_steps -ne 230 -or $result.bread_stage -ne $stage -or $reference.digest -cne $result.digest) {
            $errors.Add("$id failed old gates, missed samples, or changed authority: $($result.checks -join '; ')")
        }
        if ($stage -gt 0) {
            if ($m.active_samples -lt 1 -or $m.max_plane_error_m -gt .001 -or $m.side_fault_steps -ne 0 -or
                $m.anchor_switches -ne 0 -or $m.max_guide_step_m -gt .030 -or $m.max_active_tip_error_m -gt .002 -or
                $m.max_anchor_shift_m -gt .0351 -or $m.max_tail_shift_m -gt .0531) {
                $errors.Add("$id violated plane, side, guide, or active-tip limits.")
            }
            # Includes authored active swing and approach, measured relative to
            # root. Actual wall clipping steps are counted separately.
            if ($m.max_section_step_m -gt 0.88 -or $m.max_section_step_deg -gt 39.0 -or $m.max_tip_speed_mps -gt 60.0) {
                $errors.Add("$id exceeded sampled motion limits: $($m.max_section_step_m) m, $($m.max_section_step_deg) deg, $($m.max_tip_speed_mps) m/s.")
            }
            if ($case -eq 'wall_sweep' -and ($m.cropped_steps -lt 2 -or $result.counts.Hit)) {
                $errors.Add("$id did not prove wall crop without a target hit.")
            }
            if ($case -eq 'charge' -and ($null -eq $m.min_load_leg_gap_m -or $m.min_load_leg_gap_m -lt 0 -or $m.max_sustained_run_steps -ge 3)) {
                $errors.Add("$id charge load intersects legs or has sustained severe chest overlap.")
            }
            if ($stage -eq 3 -and $m.severe_torso_steps -gt [Math]::Floor($reference.rail.severe_torso_steps * 0.5)) {
                $errors.Add("$id did not cut severe chest samples by at least half.")
            }
        }
        $residual = $null
        if ($stage -ge 1) {
            $vectors = Read-Vectors (Join-Path $dir 'steps.csv')
            if ($stage -gt 1) {
                $residual = Compare-AddedMotion $former $vectors
                if ($residual.max_step_residual_m -gt .025 -or $residual.max_step_residual_deg -gt 4.0 -or
                    $residual.max_tip_residual_mps -gt 1.5) {
                    $errors.Add("$id added an abrupt local correction: $($residual | ConvertTo-Json -Compress)")
                }
            }
            $former = $vectors
        }
        $rows.Add([ordered]@{case=$case;stage=$stage;digest=$result.digest;pass=$result.pass;hits=$result.counts.Hit;
            hold_steps=$result.hold_steps;intersections=$result.penetration_samples;min_margin_m=$result.min_margin_m;rail=$m;added_motion=$residual})
        Write-Host "$id authority=$($reference.digest -ceq $result.digest) severe=$($m.severe_torso_steps) motion=$([Math]::Round($m.max_section_step_deg,1)) deg"
    }
}
[ordered]@{pass=$errors.Count -eq 0;errors=@($errors);checks=@($rows);physics_hz=60;capture_fps=60} |
    ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $root 'verdict.json') -Encoding utf8
if ($errors.Count) { throw ($errors -join "`n") }
