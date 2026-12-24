$ErrorActionPreference = 'Stop'
$market = Split-Path -Parent $PSScriptRoot
$production = Split-Path -Parent (Split-Path -Parent $market)
$source = Join-Path $market 'lab'
$destination = Join-Path $production 'enemies/jiao_pilot/lab/market/scenery'
$files = @(
    'quay.gd', 'EN_DawnQuay.glb',
    'layout.json', 'cargo.json', 'outline.json', 'crowns.json', 'trees.json',
    'brush.gdshader', 'distance.gdshader', 'stone.gdshader', 'paper.gdshader',
    'ink.gdshaderinc', 'paint.gdshaderinc', 'film.gdshader', 'wash.gdshader',
    'ao.png', 'quay.png', 'wet.png', 'hanging_rock.png',
    'pass_sky.png', 'pass_range_0.png', 'pass_range_1.png',
    'harbour.png', 'vapour.png', 'sail.png', 'steam.png',
    'leaves0.png', 'leaves1.png', 'leaves2.png', 'willow.png', 'vine.png'
)
New-Item -ItemType Directory -Path $destination -Force | Out-Null
foreach ($name in $files) {
    $from = Get-Item -LiteralPath (Join-Path $source $name)
    $to = Join-Path $destination $name
    $existing = Get-Item -LiteralPath $to -ErrorAction SilentlyContinue
    if ($null -eq $existing -or $existing.LastWriteTimeUtc -ne $from.LastWriteTimeUtc -or $existing.Length -ne $from.Length) {
        Copy-Item -LiteralPath $from.FullName -Destination $to -Force
    }
}
$title = Get-Item -LiteralPath (Join-Path $market 'review/battle_bridge.jpg')
$titleDestination = Join-Path $destination 'market_title.jpg'
$existingTitle = Get-Item -LiteralPath $titleDestination -ErrorAction SilentlyContinue
if ($null -eq $existingTitle -or $existingTitle.LastWriteTimeUtc -ne $title.LastWriteTimeUtc -or $existingTitle.Length -ne $title.Length) {
    Copy-Item -LiteralPath $title.FullName -Destination $titleDestination -Force
}
