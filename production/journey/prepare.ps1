$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path "$PSScriptRoot/../..").Path
$studio = Split-Path $repo
$dest = Join-Path $repo 'turkon/_journey_local'
$sources = @(
    "$studio/production/characters/hall_avatar_pilot/contact_take/lab/pearl",
    "$studio/production/characters/hover_pilot/drift/lab/silver"
)
# Copy only the frozen components. Reimport at the new paths, never copy editor caches.
foreach ($source in $sources) {
    $folder = Get-Item -LiteralPath $source
    $target = Join-Path $dest $folder.Name
    foreach ($file in Get-ChildItem -LiteralPath $folder.FullName -File -Recurse) {
        if ($file.Extension -in '.uid','.import') { continue }
        if ($folder.Name -eq 'silver' -and $file.Name -match '^(hot_egg|egg|tomato|food|shared|pantry_loadout)') { continue }
        $path = Join-Path $target $file.FullName.Substring($folder.FullName.Length + 1)
        if (Test-Path -LiteralPath $path) {
            if ((Get-FileHash -LiteralPath $file.FullName).Hash -ne (Get-FileHash -LiteralPath $path).Hash) {
                throw "Local copy differs. Review before replacing: $path"
            }
            continue
        }
        [void][IO.Directory]::CreateDirectory((Split-Path $path))
        Copy-Item -LiteralPath $file.FullName -Destination $path
    }
}
$engine = if ($env:GODOT) { $env:GODOT } else { "$studio/Godot_v4.7.2-stable_win64_console.exe" }
if (-not $env:GODOT -and -not (Test-Path -LiteralPath $engine)) { $engine = 'godot.exe' }
$import = Start-Process -FilePath $engine -ArgumentList '--headless','--path',"`"$repo/turkon`"",'--import' -WindowStyle Hidden -PassThru -Wait
exit $import.ExitCode
