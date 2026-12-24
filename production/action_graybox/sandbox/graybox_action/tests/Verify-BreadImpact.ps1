param([string]$Output)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$window = (Resolve-Path (Join-Path $project '../../Godot_v4.7.2-stable_win64.exe')).Path
$engine = (Resolve-Path (Join-Path $project '../../Godot_v4.7.2-stable_win64_console.exe')).Path
if (!$Output) { $Output = Join-Path $project 'evidence/round_15/impact' }
$root = [IO.Path]::GetFullPath($Output)
$logs = Join-Path $project 'review/round15-impact'
[void][IO.Directory]::CreateDirectory($logs)
$pins = [ordered]@{close='25,26,27,29'; level_light='26,27,28,31'; heavy='34,35,36,37,38,42';
    double='27,28,29,33,35'; charge='67,88,93,94,96,97,104'; multi_same='35,38'; wall_sweep='33,35,38'; combo='27,44,63,67,70,98'}
$checks = [Collections.Generic.List[object]]::new()
$errors = [Collections.Generic.List[string]]::new()

function Replay($case, $mode, $fps) {
    $tag = if ($fps -eq 60) {"$mode/$case"} else {"$mode/$case-$fps"}
    $dir = Join-Path $root $tag
    [void][IO.Directory]::CreateDirectory($dir)
    $log = Join-Path $logs ($tag.Replace('/','-') + '.log')
    $argsForGame = @('--path',"`"$project`"",'--fixed-fps',$fps,'--quit-after','700','--log-file',"`"$log`"",
        '--script','res://sandbox/graybox_action/tests/combat_slice_replay.gd','--','--combat-slice','--bread-stage=3',
        "--case=$case","--bread-impact=$mode","--rate=$fps","`"--out=$dir`"")
    if ($fps -eq 60) { $argsForGame += @('--slice-frames',"--slice-pins=$($pins[$case])") }
    else { $argsForGame = @('--headless') + $argsForGame }
    $bin = if ($fps -eq 60) { $window } else { $engine }
    $process = Start-Process -FilePath $bin -ArgumentList $argsForGame -WindowStyle Hidden -Wait -PassThru
    if ($process.ExitCode -ne 0 -or (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|SHADER ERROR|Parse Error|Compilation failed' -Quiet)) {
        throw "Replay failed for $tag ($($process.ExitCode)), see $log."
    }
    @{ summary=(Get-Content -LiteralPath (Join-Path $dir 'summary.json') -Raw | ConvertFrom-Json)
       rows=@(Import-Csv -LiteralPath (Join-Path $dir 'steps.csv')) }
}

function V3($cell) {
    $v = ConvertFrom-Json $cell -NoEnumerate
    [Numerics.Vector3]::new($v[0], $v[1], $v[2])
}

foreach ($case in $pins.Keys) {
    $baseline = Replay $case 'legacy' 60
    $rigid = Replay $case 'rigid' 60
    $soft = Replay $case 'compression' 60
    $r14 = Get-Content -LiteralPath (Join-Path $project "evidence/round_14/rail/stage-3/$case/summary.json") -Raw | ConvertFrom-Json
    $contacts = @($soft.summary.events | Where-Object { $_.name -eq 'VisualContact' })
    $contactTicks = @($contacts | ForEach-Object { [int]$_.tick })
    $tipDelta = 0.0; $scaleError = 0.0; $radiusError = 0.0; $maxCompression=0.0; $maxBulge=0.0
    $bendLegacy = 0.0; $bendFirm = 0.0; $bendAtHit = 0.0; $cameraKick = 0.0; $lastPulse = 0.0
    $risingEdges = 0; $peakTicks = 0; $peakReached = 0; $lastRadiusPulse = 0.0
    $rigidLengthError = 0.0; $scaleStepCenter = 0.0; $lastMeshResidual = 0.0
    $maxPhaseDifference = 0.0; $curveMismatch = $false; $expectedPeakTicks = 0
    foreach ($result in $baseline,$rigid,$soft) {
        if (!$result.summary.pass -or $result.summary.digest -cne $r14.digest -or $result.summary.sampled_view_steps -ne 230) {
            $errors.Add("$case failed legacy gates, sample coverage or R14 authority equality.")
        }
    }
    for ($i = 0; $i -lt $soft.rows.Count; $i++) {
        $a = $baseline.rows[$i]; $b = $rigid.rows[$i]; $c = $soft.rows[$i]; $tick = [int]$c.tick
        if ($c.bend_deg -eq 'null') { continue }
        $oldBend = [double]$a.bend_deg
        $bendLegacy = [Math]::Max($bendLegacy, $oldBend)
        if ($tick -in $contactTicks) { $bendAtHit = [Math]::Max($bendAtHit, $oldBend) }
        $bendFirm = [Math]::Max($bendFirm, [Math]::Max([double]$b.bend_deg,[double]$c.bend_deg))
        $tipDelta = [Math]::Max($tipDelta, [Numerics.Vector3]::Distance((V3 $a.tip_view), (V3 $c.tip_view)))
        $tipDelta = [Math]::Max($tipDelta, [Numerics.Vector3]::Distance((V3 $b.tip_view), (V3 $c.tip_view)))
        $maxPhaseDifference = [Math]::Max($maxPhaseDifference, [Math]::Abs([double]$a.view_t - [double]$c.view_t))
        $cameraKick = [Math]::Max($cameraKick, [double]$c.camera_kick_m)
        if ($a.held -cne $c.held -or $b.held -cne $c.held -or $a.body_t -cne $c.body_t -or $a.squash -cne $c.squash) {
            $curveMismatch = $true
        }
        $compression = 1.0 - [double]$c.bread_axial_scale
        $bulge = [double]$c.bread_radial_scale - 1.0
        $maxCompression = [Math]::Max($maxCompression, $compression)
        $maxBulge = [Math]::Max($maxBulge, $bulge)
        $rigidLengthError = [Math]::Max($rigidLengthError, [Math]::Abs([double]$b.bread_mesh_length_m - 1.848))
        $scaleError = [Math]::Max($scaleError, [Math]::Abs([double]$c.bread_mesh_length_m / [double]$b.bread_mesh_length_m - [double]$c.bread_axial_scale))
        $radiusError = [Math]::Max($radiusError, [Math]::Abs([double]$c.shaft_radius_m / [double]$b.shaft_radius_m - [double]$c.bread_radial_scale))
        $residual = [double]$b.bread_mesh_length_m - [double]$c.bread_mesh_length_m
        $scaleStepCenter = [Math]::Max($scaleStepCenter, [Math]::Abs($residual - $lastMeshResidual) * (5.0/6.0))
        if ($tick -in $contactTicks) {
            $expectedPeakTicks = if ($c.recipe -in '"heavy"','"charge_slash"') { 2 } else { 1 }
            $peakTicks = 1
            $peakReached = $compression
            if ($compression -lt .01999 -or $bulge -lt .02999) { $curveMismatch = $true }
        } else {
            if ($compression -gt $lastPulse + .00001 -or $bulge -gt $lastRadiusPulse + .00001) { $curveMismatch = $true }
            if ($compression -gt 0 -and [Math]::Abs($compression - $peakReached) -lt .00001) { $peakTicks++ }
            elseif ($peakTicks -ne 0) {
                if ($peakTicks -ne $expectedPeakTicks) { $curveMismatch = $true }
                $peakTicks = 0
            }
        }
        if ($compression -lt -.00001 -or $bulge -lt -.00001) { $curveMismatch = $true }
        if ($compression -gt $lastPulse + .00001) { $risingEdges++ }
        $lastPulse = $compression; $lastRadiusPulse = $bulge; $lastMeshResidual = $residual
    }
    $rail = $soft.summary.rail
    if ($bendLegacy -le 8.0 -or $bendFirm -gt 3.0 -or $tipDelta -gt .002 -or $maxPhaseDifference -gt .000001 -or
        $rigidLengthError -gt .00001 -or $scaleError -gt .00001 -or $radiusError -gt .00001 -or $curveMismatch -or
        $maxCompression -gt .05001 -or $maxBulge -gt .06001 -or $lastPulse -gt .00001 -or $risingEdges -ne $contacts.Count -or
        $cameraKick -gt .008 -or ($contacts.Count -gt 0 -and $cameraKick -lt .001) -or
        $rail.side_fault_steps -ne 0 -or $rail.anchor_switches -ne 0 -or $rail.max_plane_error_m -gt .001 -or
        $rail.severe_torso_steps -gt $r14.rail.severe_torso_steps -or $rail.max_tip_speed_mps -gt 60.0 -or
        $rail.max_section_step_deg -gt 39.0 -or $rail.max_section_step_m -gt .88) {
        $errors.Add("$case failed rigidity/contact/rail gate (bend=$bendFirm, tip=$tipDelta, pulse=$risingEdges/$($contacts.Count), curveMismatch=$curveMismatch).")
    }
    if ($case -in 'heavy','charge') {
        foreach ($fps in 30,120) {
            $atRate = Replay $case 'compression' $fps
            $matched = 0
            foreach ($row in $atRate.rows) {
                if ($row.bread_axial_scale -eq 'null') { continue }
                $sixty = $soft.rows[[int]$row.tick - 1]
                if ($row.bread_axial_scale -cne $sixty.bread_axial_scale -or $row.bread_radial_scale -cne $sixty.bread_radial_scale) {
                    $errors.Add("$case/$fps contact scale changed at physics tick $($row.tick).")
                }
                if ([double]$row.bread_axial_scale -lt 0.9999) { $matched++ }
            }
            if ($atRate.summary.digest -cne $soft.summary.digest -or $matched -eq 0) {
                $errors.Add("$case/$fps changed authority or did not sample contact.")
            }
        }
    }
    $checks.Add([ordered]@{case=$case;authority=$soft.summary.digest;old_bend_deg=$bendLegacy;old_hit_bend_deg=$bendAtHit;
        new_bend_deg=$bendFirm;compression=$maxCompression;bulge=$maxBulge;pulses=$risingEdges;hold_ticks=$soft.summary.hold_steps;
        tip_error_m=$tipDelta;mesh_scale_error=$scaleError;radius_scale_error=$radiusError;rigid_length_error_m=$rigidLengthError;
        max_added_center_step_m=$scaleStepCenter;camera_kick_m=$cameraKick;rail=$rail})
    Write-Host "$case bend=$([Math]::Round($bendLegacy,2)) -> $([Math]::Round($bendFirm,3)) deg pulses=$risingEdges"
}
[ordered]@{pass=$errors.Count -eq 0;errors=@($errors);checks=@($checks);physics_hz=60;capture_fps=60} |
    ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $root 'verdict.json') -Encoding utf8
if ($errors.Count) { throw ($errors -join "`n") }
