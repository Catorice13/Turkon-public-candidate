param([string]$Evidence = (Join-Path $PSScriptRoot '../../../evidence/round_14'))
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = (Resolve-Path -LiteralPath $Evidence).Path
$font = [Drawing.Font]::new('Segoe UI', 12)

function Write-ContactSheet($name, $cases, $stages) {
    $sheet = [Drawing.Bitmap]::new(($cases.Count * 315), ($stages.Count * 245))
    $g = [Drawing.Graphics]::FromImage($sheet)
    try {
        $g.Clear([Drawing.Color]::FromArgb(30,42,45))
        $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        for ($j = 0; $j -lt $stages.Count; $j++) {
            for ($i = 0; $i -lt $cases.Count; $i++) {
                $sample = $cases[$i]; $stage = $stages[$j]
                $dir = Join-Path $root "rail/stage-$stage/$($sample[0])"
                $source = Get-ChildItem -LiteralPath $dir -Filter ('{0:000}_*.png' -f $sample[1]) | Select-Object -First 1
                if (!$source) { throw "Missing $dir / $($sample[1])" }
                $img = [Drawing.Image]::FromFile($source.FullName)
                try {
                    $x = $i * 315; $y = $j * 245
                    $g.DrawString("S$stage | $($sample[0]) t$($sample[1])", $font, [Drawing.Brushes]::WhiteSmoke, $x + 8, $y + 4)
                    $crop = if ($sample[0] -eq 'wall_sweep') { [Drawing.Rectangle]::new(755,175,480,340) } else {
                        [Drawing.Rectangle]::new(665,225,480,340)
                    }
                    $g.DrawImage($img, [Drawing.Rectangle]::new($x + 5,$y + 26,305,214), $crop, [Drawing.GraphicsUnit]::Pixel)
                } finally { $img.Dispose() }
            }
        }
        $sheet.Save((Join-Path $root $name), [Drawing.Imaging.ImageFormat]::Png)
    } finally { $g.Dispose(); $sheet.Dispose() }
}

try {
    Write-ContactSheet 'stages.png' @(@('close',27),@('double',33),@('heavy',45),@('charge',67)) @(0,1,2,3)
    Write-ContactSheet 'hold-and-wall.png' @(@('wall_sweep',35),@('charge',88),@('charge',93),@('charge',97),@('charge',104)) @(0,3)
} finally { $font.Dispose() }
