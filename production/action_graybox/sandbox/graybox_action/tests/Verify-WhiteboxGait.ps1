param([string]$Output, [switch]$CombatSlice)

$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$console = (Resolve-Path (Join-Path $project '../../Godot_v4.7.2-stable_win64_console.exe')).Path
$window = (Resolve-Path (Join-Path $project '../../Godot_v4.7.2-stable_win64.exe')).Path
if (!$Output) {
    $Output = if ($CombatSlice) { Join-Path $project 'evidence/round_12/regression/slice-gait' } else { Join-Path $project 'evidence/round_11/regression/whitebox' }
}
$Output = [IO.Path]::GetFullPath($Output)
$logFolder = Join-Path $project 'review/round11-whitebox-gait'
[void][IO.Directory]::CreateDirectory($logFolder)
$checks = [Collections.Generic.List[object]]::new()
$errors = [Collections.Generic.List[string]]::new()
$variants = @('classic', 'power_thrust', 'flourish', 'charge_wave', 'flatbread')
if ($CombatSlice) { $variants = @('classic', 'power_thrust', 'double_thrust', 'charge_slash', 'heavy') }
$standard = @('tap', 'double', 'fidget', 'short_stop', 'long_walk', 'resume', 'wall', 'fold', 'left', 'right', 'back', 'attack', 'long_run')

function Invoke-WhiteboxGait([int]$Variant, [string]$Case, [int]$Rate, [string]$Frames = '') {
    $name = $variants[$Variant]
    $base = Join-Path $Output "after/$name"
    $out = if ($Rate -eq 60) { $base } else { Join-Path $base "rates/$Rate" }
    [void][IO.Directory]::CreateDirectory($out)
    $json = Join-Path $out "$Case.json"
    if (Test-Path -LiteralPath $json) { Remove-Item -LiteralPath $json }
    $log = Join-Path $logFolder "$name-$Case-$Rate.log"
    $argsForGame = @('--path', "`"$project`"", '--fixed-fps', "$Rate", '--quit-after', '900',
        '--log-file', "`"$log`"", '--script', 'res://sandbox/graybox_action/tests/gait_contract_replay.gd', '--',
        '--whitebox', "--variant=$Variant", '--gait=candidate', "--loc-replay=$Case", "`"--loc-out=$out`"", '--loc-assert')
    if ($CombatSlice) { $argsForGame += '--combat-slice' }
    if ($Case -ne 'long_run') { $argsForGame += '--gait-walk-only' }
    if ($Frames) { $argsForGame += "--loc-frames=$Frames" } else { $argsForGame = @('--headless') + $argsForGame }
    if ($Rate -ne 60) { $argsForGame += '--loc-physics-only' }
    $run = Start-Process -FilePath $(if ($Frames) { $window } else { $console }) -ArgumentList $argsForGame -WindowStyle Hidden -PassThru -Wait
    if ($run.ExitCode -notin 0,3 -or !(Test-Path -LiteralPath $json) -or
        (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error|Compilation failed' -Quiet)) {
        throw "No trustworthy replay at $name/$Case/$Rate; see $log"
    }
    $result = Get-Content -LiteralPath $json -Raw | ConvertFrom-Json
    if (($run.ExitCode -eq 0) -ne $result.pass) { throw "Exit status differs from replay result at $name/$Case/$Rate" }
    if ($Frames) {
        foreach ($tick in $Frames.Split(',')) {
            if (!(Test-Path -LiteralPath (Join-Path $out ("{0}_t{1:D3}.png" -f $Case, [int]$tick)))) {
                throw "Missing captured frame $name/$Case/$tick"
            }
        }
    }
    $checks.Add([ordered]@{entry="$name/$Case/$Rate";pass=$result.pass;summary=$result})
    if (!$result.pass) { $errors.Add("$name/$Case/${Rate}: $($result.errors -join '; ')") }
    Write-Host "$name/$Case/$Rate pass=$($result.pass)"
    return $result
}

foreach ($case in $standard) { $null = Invoke-WhiteboxGait 0 $case 60 }
foreach ($id in 1..4) {
    $frames = if (!$CombatSlice) { switch ($id) { 2 { '145,150,153,154,156' } 3 { '139,144,147,148,150' } default { '' } } } else { '' }
    $base = Invoke-WhiteboxGait $id 'attack' 60 $frames
    if ($base.attack_phase_steps -eq 0 -or $base.attack_advanced_phase_steps -ne 0) { $errors.Add("$($variants[$id]) did not prove attack suspension.") }
    if ($id -in 2,3) {
        foreach ($rate in 30,120) {
            $other = Invoke-WhiteboxGait $id 'attack' $rate
            foreach ($key in 'logic_sha256','root_authority_sha256','ground_contacts_sha256') {
                if ($base.$key -cne $other.$key) { $errors.Add("$($variants[$id])/attack/$rate differs in $key.") }
            }
        }
    }
}
[ordered]@{pass=$errors.Count -eq 0;errors=@($errors);checks=@($checks);physics_hz=60} |
    ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $Output 'verdict.json') -Encoding utf8
if ($errors.Count) { throw ($errors -join "`n") }
