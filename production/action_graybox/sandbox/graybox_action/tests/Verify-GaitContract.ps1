param(
    [Parameter(Mandatory)][ValidateSet('Walk','Run')][string]$Stage,
    [string]$Output,
    [switch]$CaptureFrames,
    [switch]$CheckRenderRates,
    [ValidateSet('legacy','candidate','long')][string[]]$RefreshVariants = @('legacy','candidate','long'),
    [string[]]$RefreshCases
)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$engine = (Resolve-Path (Join-Path $project '../../Godot_v4.7.2-stable_win64_console.exe')).Path
$windowEngine = (Resolve-Path (Join-Path $project '../../Godot_v4.7.2-stable_win64.exe')).Path
if (!$Output) { $Output = Join-Path $project "evidence/round_10/$($Stage.ToLowerInvariant())" }
$Output = [IO.Path]::GetFullPath($Output)
$logs = Join-Path $project "review/round10-$($Stage.ToLowerInvariant())"
[void][IO.Directory]::CreateDirectory($logs)
$caseFrames = [ordered]@{}
if ($Stage -eq 'Walk') {
    $caseFrames.tap = '9,10,15'
    $caseFrames.double = '10,15,20'
    $caseFrames.fidget = ''
    $caseFrames.short_stop = '45,46,49,52,58,70,90,125,135'
    $caseFrames.long_walk = '134,138,150,172'
    $caseFrames.resume = '45,49,51,52,56,61'
    $caseFrames.wall = '35,75,172,175'
    $caseFrames.fold = '72,73,80,90'
    $caseFrames.left = '70,78'
    $caseFrames.right = '70,78'
    $caseFrames.back = '70,78'
    $caseFrames.attack = '32,33,39,47,48,55,111,112,113,114'
} else {
    $caseFrames.long_run = '154,170,183,184,185,187,189,192,193,194,206,217,252,253,260,282,315,343'
}

function Invoke-GaitReplay([string]$Case, [string]$Variant, [int]$Rate, [string]$Folder, [string]$Frames, [bool]$PhysicsOnly) {
    [void][IO.Directory]::CreateDirectory($Folder)
    $summaryPath = Join-Path $Folder "$Case.json"
    if (Test-Path -LiteralPath $summaryPath) { Remove-Item -LiteralPath $summaryPath }
    $oldRateCsv = Join-Path $Folder "$Case.csv"
    if ($PhysicsOnly -and (Test-Path -LiteralPath $oldRateCsv)) { Remove-Item -LiteralPath $oldRateCsv }
    $log = Join-Path $logs "$Case-$Variant-$Rate.log"
    $argsForGodot = @('--path', "`"$project`"", '--fixed-fps', "$Rate", '--quit-after', '900', '--log-file', "`"$log`"", '--script',
        'res://sandbox/graybox_action/tests/gait_contract_replay.gd', '--', "--loc-replay=$Case", "--gait=$Variant", "`"--loc-out=$Folder`"", '--loc-assert')
    if ($Stage -eq 'Walk') { $argsForGodot += '--gait-walk-only' }
    if ($Frames) { $argsForGodot += "--loc-frames=$Frames" } else { $argsForGodot = @('--headless') + $argsForGodot }
    if ($PhysicsOnly) { $argsForGodot += '--loc-physics-only' }
    $exe = if ($Frames) { $windowEngine } else { $engine }
    $run = Start-Process -FilePath $exe -ArgumentList $argsForGodot -WindowStyle Hidden -PassThru -Wait
    if ($run.ExitCode -notin 0,3 -or !(Test-Path -LiteralPath $summaryPath) -or (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error' -Quiet)) {
        throw "Replay could not produce an honest verdict: $Case / $Variant / $Rate; see $log"
    }
    $summary = Get-Content -LiteralPath $summaryPath -Raw | ConvertFrom-Json
    if (($run.ExitCode -eq 0) -ne $summary.pass) { throw "Unexpected verdict exit code: $Case / $Variant / $Rate" }
    if ($Frames) {
        foreach ($tick in $Frames.Split(',')) {
            $name = '{0}_t{1:D3}.png' -f $Case, [int]$tick
            if (!(Test-Path -LiteralPath (Join-Path $Folder $name))) { throw "Missing evidence image: $Case / $Variant / $tick" }
        }
    }
    return $summary
}

$comparisons = @()
$errors = [Collections.Generic.List[string]]::new()
foreach ($case in $caseFrames.Keys) {
    $baseline = $null
    $standard = $null
    foreach ($variant in 'legacy','candidate','long') {
        $frames = if ($CaptureFrames) { $caseFrames[$case] } else { '' }
        $folder = Join-Path $Output $variant
        $result = if (($variant -in $RefreshVariants -and (!$RefreshCases -or $case -in $RefreshCases)) -or !(Test-Path -LiteralPath (Join-Path $folder "$case.json"))) {
            Invoke-GaitReplay $case $variant 60 $folder $frames $false
        } else { Get-Content -LiteralPath (Join-Path $folder "$case.json") -Raw | ConvertFrom-Json }
        if ($variant -eq 'legacy') { $baseline = $result }
        if ($variant -eq 'candidate') { $standard = $result }
        $rootMatch = $baseline.root_authority_sha256 -ceq $result.root_authority_sha256
        $sameGround = if ($variant -eq 'long') { $standard.ground_contacts_sha256 -ceq $result.ground_contacts_sha256 } else { $null }
        if (!$rootMatch) { $errors.Add("$case / $variant changed root or battle authority.") }
        if ($variant -ne 'legacy' -and !$result.pass) { $errors.Add("$case / $variant failed: $($result.errors -join '; ')") }
        if ($variant -eq 'long' -and !$sameGround) { $errors.Add("$case / $variant changed the contact timeline compared with the standard recovery.") }
        if ($variant -eq 'long' -and $case -in 'short_stop','long_walk','long_run' -and $result.max_recovery_s -le $standard.max_recovery_s) {
            $errors.Add("${case}: extended recovery had no measured longer recovery window.")
        }
        $comparisons += [ordered]@{
            case=$case; mode=$variant; root_authority_matches=$rootMatch; same_ground_as_standard=$sameGround; metrics=$result
        }
        Write-Output "$case / $variant : pass=$($result.pass), rootMatches=$rootMatch, rows=$($result.rows)"
    }
}
$rates = @()
if ($CheckRenderRates) {
    $rateCases = if ($Stage -eq 'Run') { @('long_run') } else { @('short_stop','wall','attack') }
    foreach ($case in $rateCases) {
        foreach ($variant in 'candidate','long') {
            $rateReference = $null
            foreach ($rate in 60,30,120) {
                $folder = Join-Path $Output "rates/$variant/$rate"
                $result = if (($variant -in $RefreshVariants -and (!$RefreshCases -or $case -in $RefreshCases)) -or !(Test-Path -LiteralPath (Join-Path $folder "$case.json"))) {
                    Invoke-GaitReplay $case $variant $rate $folder '' $true
                } else { Get-Content -LiteralPath (Join-Path $folder "$case.json") -Raw | ConvertFrom-Json }
                if ($null -eq $rateReference) { $rateReference = $result }
                $same = ($result.logic_sha256 -ceq $rateReference.logic_sha256 -and $result.root_authority_sha256 -ceq $rateReference.root_authority_sha256)
                $rates += [ordered]@{ case=$case; mode=$variant; rate=$rate; match=$same; logic=$result.logic_sha256; root=$result.root_authority_sha256 }
                if (!$same -or !$result.pass) { $errors.Add("$case / $variant / $rate changed or failed a physical step trace.") }
            }
        }
    }
}
[ordered]@{stage=$Stage; pass=($errors.Count -eq 0); errors=@($errors); compare=$comparisons; rates=$rates} |
    ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $Output 'verdict.json') -Encoding utf8
if ($errors.Count) { throw ($errors -join "`n") }
