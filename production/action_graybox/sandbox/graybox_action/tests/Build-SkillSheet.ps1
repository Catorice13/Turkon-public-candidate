param(
    [Parameter(Mandatory)][string]$Evidence,
    [Parameter(Mandatory)][string]$Case,
    [Parameter(Mandatory)][int[]]$Ticks,
    [string]$ReplayFolder = 'lab',
    [int[]]$Crop = @(590,165,653,446)
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = (Resolve-Path -LiteralPath $Evidence).Path
$width = 294; $height = 230
$sheet = [Drawing.Bitmap]::new(($width * $Ticks.Count), ($height * 2))
$g = [Drawing.Graphics]::FromImage($sheet)
$font = [Drawing.Font]::new('Segoe UI', 12)
try {
    $g.Clear([Drawing.Color]::FromArgb(30,42,45))
    $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $styles = 'silhouette','overlay'
    for ($row=0; $row -lt 2; $row++) {
        $dir = Join-Path $root "$ReplayFolder/$Case/$($styles[$row])"
        for ($col=0; $col -lt $Ticks.Count; $col++) {
            $tag = '{0:000}_*.png' -f $Ticks[$col]
            $file = Get-ChildItem -LiteralPath $dir -Filter $tag | Select-Object -First 1
            if (!$file) { throw "No frame $tag in $dir" }
            $img = [Drawing.Image]::FromFile($file.FullName)
            try {
                $x=$width*$col; $y=$height*$row
                $g.DrawString("$($styles[$row])  t$($Ticks[$col])", $font, [Drawing.Brushes]::WhiteSmoke, $x+6, $y+3)
                $source = [Drawing.Rectangle]::new($Crop[0],$Crop[1],$Crop[2],$Crop[3])
                $dest = [Drawing.Rectangle]::new($x+4,$y+25,$width-8,$height-29)
                $g.DrawImage($img,$dest,$source,[Drawing.GraphicsUnit]::Pixel)
            } finally { $img.Dispose() }
        }
    }
    $sheet.Save((Join-Path $root "$Case.png"),[Drawing.Imaging.ImageFormat]::Png)
} finally { $font.Dispose(); $g.Dispose(); $sheet.Dispose() }
