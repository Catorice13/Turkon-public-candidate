param(
    [string]$Evidence = (Join-Path $PSScriptRoot '../../../evidence/round_11/matrix'),
    [string[]]$Recipes = @('light','thrust','heavy','power_thrust','flourish','charge_wave','flatbread')
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$Evidence = (Resolve-Path -LiteralPath $Evidence).Path
$destination = Join-Path $Evidence 'sheets'
[void][IO.Directory]::CreateDirectory($destination)
$marks = @('Prepare','Release','ContactPeak','FollowThrough','RecoverControl','Hit')
$views = @('clean','overlay')
$crop = [Drawing.Rectangle]::new(650, 105, 560, 430)
$width = 360
$height = 276
$gap = 8
$labelHeight = 26
$header = 64
$font = [Drawing.Font]::new('Segoe UI', 12)
$title = [Drawing.Font]::new('Segoe UI', 19, [Drawing.FontStyle]::Bold)
$white = [Drawing.SolidBrush]::new([Drawing.Color]::WhiteSmoke)
$background = [Drawing.Color]::FromArgb(23, 31, 36)

try {
    foreach ($recipe in $Recipes) {
        $sheet = [Drawing.Bitmap]::new(($marks.Count * ($width + $gap) + $gap), ($header + $views.Count * ($height + $labelHeight + $gap)))
        $graphics = [Drawing.Graphics]::FromImage($sheet)
        try {
            $graphics.Clear($background)
            $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $graphics.DrawString(("$recipe   |   4.2-head whitebox"), $title, $white, 8, 4)
            $graphics.DrawString('One replay at 60 physics Hz. Top: clean silhouette. Bottom: fixed-camera effects and authority overlay.', $font, $white, 8, 34)
            for ($row = 0; $row -lt $views.Count; $row++) {
                $path = Join-Path $Evidence "$recipe/showcase/$($views[$row])-60"
                $summary = Get-Content -LiteralPath (Join-Path $path 'summary.json') -Raw | ConvertFrom-Json
                if (!$summary.pass) { throw "Capture failed for $recipe/$($views[$row])." }
                for ($col = 0; $col -lt $marks.Count; $col++) {
                    $mark = $marks[$col]
                    $tick = $summary.captured_frames.$mark
                    if (!$tick) { throw "Capture missing: $recipe/$($views[$row])/$mark" }
                    $frame = '{0}_t{1:D3}.png' -f $mark, [int]$tick
                    $x = $gap + $col * ($width + $gap)
                    $y = $header + $row * ($height + $labelHeight + $gap)
                    $graphics.DrawString(($frame -replace '\.png$', ''), $font, $white, $x, $y)
                    $image = [Drawing.Image]::FromFile((Join-Path $path $frame))
                    try {
                        if ($image.Width -lt $crop.Right -or $image.Height -lt $crop.Bottom) { throw "Frame does not cover the fixed review crop: $frame" }
                        $graphics.DrawImage($image, [Drawing.Rectangle]::new($x, ($y + $labelHeight), $width, $height), $crop, [Drawing.GraphicsUnit]::Pixel)
                    } finally { $image.Dispose() }
                }
            }
            $sheet.Save((Join-Path $destination "$recipe.png"), [Drawing.Imaging.ImageFormat]::Png)
        } finally { $graphics.Dispose(); $sheet.Dispose() }
    }
} finally { $font.Dispose(); $title.Dispose(); $white.Dispose() }
