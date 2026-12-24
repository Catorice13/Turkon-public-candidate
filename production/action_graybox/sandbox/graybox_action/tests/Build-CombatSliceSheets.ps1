param([string]$Evidence = (Join-Path $PSScriptRoot '../../../evidence/round_12'))
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = (Resolve-Path -LiteralPath $Evidence).Path
$font = [Drawing.Font]::new('Segoe UI', 13)

function Write-Sheet($file, $title, $frames) {
    $sheet = [Drawing.Bitmap]::new(960, 524)
    $graphics = [Drawing.Graphics]::FromImage($sheet)
    try {
        $graphics.Clear([Drawing.Color]::FromArgb(25, 36, 37))
        $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.DrawString($title, $font, [Drawing.Brushes]::WhiteSmoke, 12, 10)
        for ($i = 0; $i -lt $frames.Count; $i++) {
            $x = ($i % 3) * 320
            $y = 40 + [Math]::Floor($i / 3) * 242
            $graphics.DrawString($frames[$i][0], $font, [Drawing.Brushes]::WhiteSmoke, ($x + 9), ($y + 2))
            $image = [Drawing.Image]::FromFile((Join-Path $root ('slice/' + $frames[$i][1])))
            try {
                $graphics.DrawImage($image, [Drawing.Rectangle]::new($x + 4, $y + 27, 312, 209),
                    [Drawing.Rectangle]::new(610, 210, 530, 355), [Drawing.GraphicsUnit]::Pixel)
            } finally { $image.Dispose() }
        }
        $sheet.Save((Join-Path $root $file), [Drawing.Imaging.ImageFormat]::Png)
    } finally { $graphics.Dispose(); $sheet.Dispose() }
}

$c = 'candidate/charge/clean-60-g1-ab0'
$d = 'candidate/double/clean-60-g1-ab0'
$b = 'before/gap/overlay-60-g1-ab0'
$a = 'candidate/gap/overlay-60-g1-ab0'
try {
    Write-Sheet 'charge-phases.png' 'Whitebox: charge slash, no effects, fixed camera' @(
        @('Full charge  t067', "$c/067_ChargeFull.png"), @('Release  t088', "$c/088_Release.png"),
        @('Contact  t093', "$c/093_Hit.png"), @('Hold exit  t097', "$c/097_HoldExit.png"),
        @('Follow through  t100', "$c/100_FollowThrough.png"), @('Control restored  t110', "$c/110_RecoverControl.png"))
    Write-Sheet 'gap-and-double.png' 'Same input: reach gap / two punctures in one action' @(
        @('R11: peak, miss  t028', "$b/028_ContactPeak.png"), @('R12: peak  t028', "$a/028_ContactPeak.png"),
        @('R12: hit  t029', "$a/029_Hit.png"), @('First puncture  t028', "$d/028_Hit.png"),
        @('Withdraw  t033', "$d/033_Withdraw.png"), @('Second puncture  t035', "$d/035_Hit.png"))
} finally { $font.Dispose() }
