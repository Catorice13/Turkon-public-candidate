param([string]$Evidence = (Join-Path $PSScriptRoot '../../../evidence/round_15'))
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$modes = 'legacy','rigid','compression'
$font = [Drawing.Font]::new('Segoe UI', 12)

function Sheet($file, $frames) {
    $sheet = [Drawing.Bitmap]::new(($frames.Count * 305),735)
    $g = [Drawing.Graphics]::FromImage($sheet)
    try {
        $g.Clear([Drawing.Color]::FromArgb(30,42,45))
        $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        for ($i=0; $i -lt $modes.Count; $i++) {
            for ($j=0; $j -lt $frames.Count; $j++) {
                $case,$tick = $frames[$j]
                $mode = $modes[$i]
                $dir = Join-Path $Evidence "impact/$mode/$case"
                $src = Get-ChildItem -LiteralPath $dir -Filter ('{0:000}_*.png' -f $tick) | Select-Object -First 1
                if (!$src) { throw "Missing $case/$mode frame $tick." }
                $img = [Drawing.Image]::FromFile($src.FullName)
                try {
                    $x = $j*305; $y = $i*245
                    $g.DrawString("$mode | $case t$tick", $font, [Drawing.Brushes]::WhiteSmoke, $x+8, $y+4)
                    $crop = [Drawing.Rectangle]::new(725,248,410,292)
                    $g.DrawImage($img, [Drawing.Rectangle]::new($x+4,$y+25,297,212), $crop, [Drawing.GraphicsUnit]::Pixel)
                } finally { $img.Dispose() }
            }
        }
        $sheet.Save((Join-Path $Evidence $file), [Drawing.Imaging.ImageFormat]::Png)
    } finally { $g.Dispose(); $sheet.Dispose() }
}

try {
    Sheet 'contact.png' @(@('close',26),@('double',28),@('double',35),@('heavy',35),@('charge',93))
    Sheet 'release.png' @(@('close',27),@('double',33),@('heavy',38),@('charge',97),@('charge',104))
} finally { $font.Dispose() }
