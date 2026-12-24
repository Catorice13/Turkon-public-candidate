param(
    [string]$Output,
    [string[]]$Cases = @('perfect_dodge','perfect_dodge_wall','flourish','orbit_sweep','orbit_sweep_wall',
        'pierce_dash','normal_dash','safe_return_wall','air_slam','pole_vault','pole_vault_wall','pole_vault_late_wall','steps','timeline'),
    [switch]$NoFrames
)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$engine = (Resolve-Path (Join-Path $project '../../Godot_v4.7.2-stable_win64_console.exe')).Path
$window = (Resolve-Path (Join-Path $project '../../Godot_v4.7.2-stable_win64.exe')).Path
if (!$Output) { $Output = Join-Path $project 'evidence/round_16/lab' }
$root = [IO.Path]::GetFullPath($Output)
$logs = Join-Path $project "review/skill-lab/$(Split-Path -Leaf $root)"
[void][IO.Directory]::CreateDirectory($logs)
$results = [Collections.Generic.List[object]]::new()
$errors = [Collections.Generic.List[string]]::new()

function Invoke-Replay($case, $name, $rate, $frames, $clean) {
    $dir = Join-Path $root "$case/$name"
    [void][IO.Directory]::CreateDirectory($dir)
    $log = Join-Path $logs "$case-$name.log"
    $game = @('--path',"`"$project`"",'--log-file',"`"$log`"",'--fixed-fps',$rate,'--quit-after','800',
        '--script','res://sandbox/graybox_action/tests/skill_lab_replay.gd','--',"--case=$case","`"--out=$dir`"")
    if ($frames) { $game += '--frames' } else { $game = @('--headless') + $game }
    if ($clean) { $game += '--skill-clean' }
    $p = Start-Process -FilePath $(if($frames){$window}else{$engine}) -ArgumentList $game -WindowStyle Hidden -Wait -PassThru
    $resultPath = Join-Path $dir 'verdict.json'
    if (!(Test-Path -LiteralPath $resultPath) -or $p.ExitCode -notin 0,3 -or
        (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error|SHADER ERROR|No vertices' -Quiet)) {
        throw "Invalid replay $case/$name; see $log ($($p.ExitCode))."
    }
    $result = Get-Content -LiteralPath $resultPath -Raw | ConvertFrom-Json
    if (!$result.pass) { $errors.Add("$case/$name : $($result.failures -join '; ')") }
    if ($frames -and $result.captures -lt 2) { $errors.Add("$case/$name has no frame evidence") }
    $results.Add([ordered]@{case=$case;view=$name;rate=$rate;pass=$result.pass;digest=$result.digest;captures=$result.captures})
    Write-Host "$case/$name pass = $($result.pass)"
    $result.digest
}
foreach ($case in $Cases) {
    $main = Invoke-Replay $case 'overlay' 60 (!$NoFrames) $false
    foreach ($rate in 30,120) {
        if ((Invoke-Replay $case "$rate" $rate $false $false) -cne $main) { $errors.Add("$case changed authority at $rate FPS") }
    }
    if (!$NoFrames -and ((Invoke-Replay $case 'silhouette' 60 $true $true) -cne $main)) {
        $errors.Add("$case silhouette altered authority")
    }
}
[ordered]@{pass=$errors.Count -eq 0;errors=@($errors);checks=@($results);physics_hz=60} |
    ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $root 'verdict.json') -Encoding utf8
if ($errors.Count) { throw ($errors -join "`n") }
