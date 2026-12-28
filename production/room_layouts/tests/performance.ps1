param([ValidateSet('Regression','Baseline','SelfTest','WarmCompare')][string]$Mode = 'Regression')
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$repo = (Resolve-Path -LiteralPath "$PSScriptRoot\..\..\..").Path
$cases = [ordered]@{ cove='morning seed=55'; mill='morning seed=21 mill'; cinema='mall seed=43' }
$limits = [ordered]@{ p95=0.15; p99=0.20; update95=0.15; step95=0.15; gpu=0.15; calls=0.15 }

function Get-Summary($rows) {
    if ($rows.Count -ne 3) { throw 'Incomplete set of three runs' }
    $first = $rows[0]
    foreach ($row in $rows) {
        foreach ($field in 'profile','combat') {
            if (($row.$field | ConvertTo-Json -Compress) -cne ($first.$field | ConvertTo-Json -Compress)) {
                throw "Inconsistent $field within $($first.profile.case); samples are incomparable."
            }
        }
    }
    $result = [ordered]@{ profile=$first.profile; combat=$first.combat }
    foreach ($key in @($limits.Keys) + @('fps','over144','worst')) {
        $values = @($rows | ForEach-Object { [double]$_.$key } | Sort-Object)
        if ($values[0] -lt 0 -or ($key -ne 'over144' -and $values[0] -eq 0)) { throw "Invalid $key" }
        $result[$key] = [Math]::Round($values[1],3)
    }
    return [pscustomobject]$result
}

function Compare-Summary($old, $new) {
    foreach ($key in 'profile','combat') {
        if (($old.$key | ConvertTo-Json -Compress) -cne ($new.$key | ConvertTo-Json -Compress)) {
            throw "$($old.profile.case): $key changed, not comparable. Inspect before re-baselining."
        }
    }
    foreach ($key in $limits.Keys) {
        if ($new.$key -gt $old.$key * (1+$limits[$key])) {
            "$($new.profile.case) $key $($old.$key) -> $($new.$key)"
        }
    }
    if ($new.fps -lt 0.85*$old.fps) { "$($new.profile.case) fps $($old.fps) -> $($new.fps)" }
    if ($new.over144 -gt $old.over144+10) { "$($new.profile.case) over144 +10 percentage points" }
    if ($new.worst -gt 25) { "$($new.profile.case) repeated hitch: median worst frame $($new.worst) ms" }
}

function Invoke-Sample($caseName, $round, $late = $false) {
    $log = Join-Path $folder "$caseName-$round.log"
    $proc = New-Object System.Diagnostics.Process
    $info = $proc.StartInfo
    $info.FileName = $env:GODOT
    $info.WorkingDirectory = $repo
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = [Text.Encoding]::UTF8
    $info.StandardErrorEncoding = [Text.Encoding]::UTF8
    $info.Arguments = '--path turkon --resolution 1920x1080 --disable-vsync --max-fps 0 --quit-after 18000 --script ../production/room_layouts/tests/perf_run.gd -- ' + $cases[$caseName]
    $expected = $caseName
    if ($late) {
        $info.Arguments += ' late_items'
        $expected += '_late'
    }
    try {
        [void]$proc.Start()
        $out = $proc.StandardOutput.ReadToEndAsync()
        $err = $proc.StandardError.ReadToEndAsync()
        if (-not $proc.WaitForExit(120000)) {
            $proc.Kill()
            $proc.WaitForExit()
            throw "Timeout in $caseName"
        }
        $text = $out.Result + "`n" + $err.Result
        [IO.File]::WriteAllText($log,$text)
        $records = @($text -split "`n" | Where-Object { $_.StartsWith('PERF_JSON ') })
        if ($proc.ExitCode -ne 0 -or $records.Count -ne 1 -or $text -match '(?m)^(SCRIPT ERROR|ERROR|FATAL):') {
            throw "Invalid sample, see $log"
        }
        if ($err.Result -match 'WARNING:') { Write-Warning "Godot warnings in $log" }
        $row = $records[0].Substring(10) | ConvertFrom-Json
        if ($row.profile.case -ne $expected -or $row.profile.steps -ne 480 -or $row.frames -lt 2) {
            throw "Wrong workload in $log"
        }
        Write-Host ("Run {0} {1}: {2:F1} fps  p95 {3:F2}  p99 {4:F2}  GPU {5:F2} ms  spikes {6}" -f $round,$expected,$row.fps,$row.p95,$row.p99,$row.gpu,$row.spikes.Count)
        return $row
    } finally {
        $proc.Dispose()
    }
}

if ($Mode -eq 'SelfTest') {
    # Synthetic rows only; this branch never creates a process or touches the baseline.
    $row = [pscustomobject]@{profile=@{case='test'};combat=@{hits=1};fps=300;p95=6;p99=8;step95=3;update95=7;gpu=2;calls=100;over144=3;worst=10}
    $high = $row.psobject.Copy()
    $high.p95 = 10
    $ref = Get-Summary @($row,$high,$row)
    if ($ref.p95 -ne 6 -or @(Compare-Summary $ref $row).Count -ne 0 -or @(Compare-Summary $ref $high).Count -ne 1) {
        throw 'Median or threshold failure'
    }
    $spike = $row.psobject.Copy()
    $spike.worst = 36
    if (@(Compare-Summary $ref $spike).Count -ne 1) { throw 'Missed a repeated hitch' }
    foreach ($key in 'profile','combat') {
        $bad = $row.psobject.Copy()
        $bad.$key = @{ changed=1 }
        $rejected = $false
        try { Compare-Summary $ref $bad } catch { $rejected = $_.Exception.Message.Contains('not comparable') }
        if (-not $rejected) { throw "Accepted mismatched $key" }
    }
    $rejected = $false
    try { Get-Summary @($row,$bad,$row) } catch { $rejected = $_.Exception.Message.Contains('Inconsistent combat') }
    if (-not $rejected) { throw 'Accepted different combat in the same set' }
    $rejected = $false
    try { Get-Summary @($row,$row) } catch { $rejected = $_.Exception.Message.Contains('Incomplete set') }
    if (-not $rejected) { throw 'Accepted missing sample' }
    Write-Host 'PASS: median, identical, regression, repeated hitch, incompatible scene and combat, changed workload, missing sample'
    exit 0
}

$marker = Join-Path $repo 'production\.tools\pressure-host.local'
if (-not $env:COMPUTERNAME -or -not (Test-Path -LiteralPath $marker) -or
    [IO.File]::ReadAllText($marker).Trim() -cne $env:COMPUTERNAME) {
    Write-Host "HOST ONLY. No pressure tests on Claude's VM."
    exit 2
}
$root = Join-Path (Split-Path $repo) 'production\reviews\performance'
$baseline = Join-Path $root 'baseline.json'
$record = $Mode -eq 'Baseline'
if ($record -eq (Test-Path -LiteralPath $baseline)) {
    Write-Host "Baseline must exist for regression, and must not exist for recording: $baseline"
    exit 2
}
if (-not $env:GODOT) { $env:GODOT = Join-Path (Split-Path $repo) 'Godot_v4.7.2-stable_win64_console.exe' }
$lock = New-Object Threading.Mutex($false,'Local\TurkonPerformance')
if (-not $lock.WaitOne(0)) { Write-Host 'Already running'; exit 2 }
$status = 0
try {
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $folder = (New-Item -ItemType Directory -Path "$root\$stamp-$Mode" -Force).FullName
    Write-Host "Only on the designer's PC. Leave the window in front. Logs: $folder"
    $samples = @{}
    foreach ($caseName in $cases.Keys) { $samples[$caseName] = @() }
    $summary = [ordered]@{}
    if (-not $record) { $before = Get-Content -Raw -LiteralPath $baseline | ConvertFrom-Json }
    if ($Mode -eq 'WarmCompare') {
        $pairs = foreach ($caseName in 'mill','cinema') {
            foreach ($round in 1..4) {
                $late = $round -in 1,4
                $row = Invoke-Sample $caseName $round $late
                if (($before.summary.$caseName.combat | ConvertTo-Json -Compress) -cne ($row.combat | ConvertTo-Json -Compress)) {
                    throw 'Combat mismatch in warm-up control'
                }
                [pscustomobject]@{room=$caseName;late=$late;tick=$row.conversion.tick;step=$row.conversion.step_ms;
                    frame=$row.conversion.frame_ms;fps=[Math]::Round($row.fps,1);gpu=[Math]::Round($row.gpu,3);p95=$row.p95}
            }
        }
        $pairs | Format-Table
        $pairs | ConvertTo-Json | Set-Content -Encoding UTF8 -LiteralPath "$folder\control.json"
        exit 0
    }
    foreach ($round in 1..3) {
        foreach ($caseName in $cases.Keys) {
            $row = Invoke-Sample $caseName $round
            $samples[$caseName] += $row
        }
    }
    foreach ($caseName in $cases.Keys) {
        $summary[$caseName] = Get-Summary $samples[$caseName]
    }
    $summary.Values | Format-Table @{Label='Room';Expression={$_.profile.case}},fps,p95,p99,update95,step95,gpu,calls,over144,worst
    $file = Join-Path $folder 'summary.json'
    [pscustomobject]@{stamp=$stamp;summary=$summary} | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 -LiteralPath $file
    if ($record) {
        [IO.File]::Copy($file,$baseline,$false)
        Write-Host "Recorded host baseline: $baseline"
    } else {
        $issues = @(foreach ($caseName in $cases.Keys) {
            Compare-Summary $before.summary.$caseName $summary[$caseName]
        })
        if ($issues.Count) {
            $status = 1
            $issues | ForEach-Object { Write-Warning "REVIEW: $_" }
        } else {
            Write-Host "PASS vs $($before.stamp). Relative check, not a 144 fps guarantee."
        }
        @("Baseline $($before.stamp) result=$status") + $issues | Set-Content -Encoding UTF8 -LiteralPath "$folder\comparison.txt"
    }
} catch {
    Write-Host "INVALID: $($_.Exception.Message) at line $($_.InvocationInfo.ScriptLineNumber)"
    $status = 2
} finally {
    $lock.ReleaseMutex()
    $lock.Dispose()
}
exit $status
