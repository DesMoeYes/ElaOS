# Erzeugt die ElaOS-Grafiken: Wallpaper, Boot-Splash (ISO), Plymouth-Dateien.
# Windows PowerShell 5.1 reicht (System.Drawing). Aufruf:
#   powershell -NoProfile -ExecutionPolicy Bypass -File make-art.ps1
# Der Mond ist eine dicke Sichel mit weichem Terminator; Maria, Krater und feine Koernung sind nur
# als Hauch angedeutet (auf den ersten Blick nicht zu erkennen).
param([string]$OutDir = $PSScriptRoot)
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

function Get-Color([string]$hex, [int]$alpha = 255) {
  $c = [System.Drawing.ColorTranslator]::FromHtml($hex)
  return [System.Drawing.Color]::FromArgb($alpha, $c.R, $c.G, $c.B)
}

function New-Canvas([int]$w, [int]$h) {
  $bmp = [System.Drawing.Bitmap]::new($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
  return [pscustomobject]@{ Bmp = $bmp; G = $g }
}

function Save-Png($canvas, [string]$path) {
  $dir = Split-Path $path -Parent
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
  $canvas.G.Dispose()
  $canvas.Bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $canvas.Bmp.Dispose()
  Write-Host "geschrieben: $path"
}

# ---------------------------------------------------------------- Himmel
function Fill-Sky($g, [int]$w, [int]$h) {
  $rect = [System.Drawing.Rectangle]::new(0, 0, $w, $h)
  $br = [System.Drawing.Drawing2D.LinearGradientBrush]::new($rect, (Get-Color '#05021A'), (Get-Color '#4A2380'), 90.0)
  $cb = [System.Drawing.Drawing2D.ColorBlend]::new(5)
  $cb.Colors = [System.Drawing.Color[]]@(
    (Get-Color '#04011A'), (Get-Color '#0E0636'), (Get-Color '#1E0E4E'), (Get-Color '#34186E'), (Get-Color '#4C2584'))
  $cb.Positions = [single[]]@(0.0, 0.28, 0.55, 0.8, 1.0)
  $br.InterpolationColors = $cb
  $g.FillRectangle($br, $rect)
  $br.Dispose()
}

# weicher Farbnebel (Ellipse, Mitte -> transparent)
function Draw-Nebula($g, [double]$cx, [double]$cy, [double]$rx, [double]$ry, [string]$hex, [int]$alpha) {
  $path = [System.Drawing.Drawing2D.GraphicsPath]::new()
  $path.AddEllipse([single]($cx - $rx), [single]($cy - $ry), [single](2 * $rx), [single](2 * $ry))
  $pgb = [System.Drawing.Drawing2D.PathGradientBrush]::new($path)
  $pgb.CenterColor = (Get-Color $hex $alpha)
  $pgb.SurroundColors = [System.Drawing.Color[]]@((Get-Color $hex 0))
  $g.FillPath($pgb, $path)
  $pgb.Dispose(); $path.Dispose()
}

# ---------------------------------------------------------------- Sterne
$script:StarTints = @('#FFFFFF', '#E9DEFF', '#FFF2D6', '#D4E2FF', '#F6D9FF')

function Draw-Stars($g, [int]$w, [int]$h, [int]$count, [int]$seed, [double]$minS, [double]$maxS, [int]$minA, [int]$maxA) {
  $rnd = [System.Random]::new($seed)
  for ($i = 0; $i -lt $count; $i++) {
    $x = $rnd.NextDouble() * $w
    $y = $rnd.NextDouble() * $h * 0.9
    # nach unten (Horizont) werden es weniger/dunkler
    $fade = 1.0 - ($y / ($h * 0.9)) * 0.6
    $s = $minS + $rnd.NextDouble() * ($maxS - $minS)
    $a = [int](($minA + $rnd.NextDouble() * ($maxA - $minA)) * $fade)
    $tint = $script:StarTints[$rnd.Next(0, $script:StarTints.Count)]
    $br = [System.Drawing.SolidBrush]::new((Get-Color $tint $a))
    $g.FillEllipse($br, [single]($x - $s / 2), [single]($y - $s / 2), [single]$s, [single]$s)
    $br.Dispose()
  }
}

function Draw-Flare($g, [double]$x, [double]$y, [double]$len, [int]$alpha, [string]$hex) {
  Draw-Nebula $g $x $y ($len * 0.55) ($len * 0.55) $hex ([int]($alpha * 0.45))
  foreach ($k in 1, 2, 3) {
    $l = $len * $k / 3.0
    $a = [int]($alpha / $k)
    $pen = [System.Drawing.Pen]::new((Get-Color $hex $a), 1.0)
    $g.DrawLine($pen, [single]($x - $l), [single]$y, [single]($x + $l), [single]$y)
    $g.DrawLine($pen, [single]$x, [single]($y - $l), [single]$x, [single]($y + $l))
    $pen.Dispose()
  }
  $core = [System.Drawing.SolidBrush]::new((Get-Color '#FFFFFF' 255))
  $g.FillEllipse($core, [single]($x - 1.6), [single]($y - 1.6), 3.2, 3.2)
  $core.Dispose()
}

function Draw-ShootingStar($g, [double]$x1, [double]$y1, [double]$x2, [double]$y2) {
  $p1 = [System.Drawing.PointF]::new([single]$x1, [single]$y1)
  $p2 = [System.Drawing.PointF]::new([single]$x2, [single]$y2)
  $br = [System.Drawing.Drawing2D.LinearGradientBrush]::new($p1, $p2, (Get-Color '#FFFFFF' 0), (Get-Color '#F1E8FF' 230))
  $pen = [System.Drawing.Pen]::new($br, 2.2)
  $g.DrawLine($pen, $p1, $p2)
  $pen.Dispose(); $br.Dispose()
  Draw-Nebula $g $x2 $y2 7 7 '#FFFFFF' 160
}

# ---------------------------------------------------------------- Mond
# cx, cy, r: Mittelpunkt/Radius der vollen Scheibe; glowFactor: Schimmer-Radius als Vielfaches von r
function Draw-Moon($g, [double]$cx, [double]$cy, [double]$r, [double]$glowFactor, [int]$seed) {
  $rnd = [System.Random]::new($seed)

  if ($glowFactor -gt 0) {
    Draw-Nebula $g $cx $cy ($r * $glowFactor) ($r * $glowFactor) '#9B6BFF' 95    # violetter Schimmer
    Draw-Nebula $g $cx $cy ($r * $glowFactor * 0.55) ($r * $glowFactor * 0.55) '#FFF1C8' 42   # cremefarbener Kern
    foreach ($ring in @(@(1.28, 26), @(1.62, 12))) {                                # Dunstringe
      $pen = [System.Drawing.Pen]::new((Get-Color '#D9C8FF' $ring[1]), [single]([Math]::Max(1.0, $r * 0.012)))
      $rr = $r * $ring[0]
      $g.DrawEllipse($pen, [single]($cx - $rr), [single]($cy - $rr), [single](2 * $rr), [single](2 * $rr))
      $pen.Dispose()
    }
  }

  # dunkle Mondseite (Erdlicht), leicht violett
  $dark = [System.Drawing.SolidBrush]::new((Get-Color '#C9A8FF' 13))
  $g.FillEllipse($dark, [single]($cx - $r), [single]($cy - $r), [single](2 * $r), [single](2 * $r))
  $dark.Dispose()

  # beleuchtete Region = Scheibe minus versetzter Kreis (dicke Sichel)
  $disc = [System.Drawing.Drawing2D.GraphicsPath]::new()
  $disc.AddEllipse([single]($cx - $r), [single]($cy - $r), [single](2 * $r), [single](2 * $r))
  $cutR = $r * 0.92
  $cutX = $cx + $r * 0.60
  $cutY = $cy - $r * 0.20
  $cut = [System.Drawing.Drawing2D.GraphicsPath]::new()
  $cut.AddEllipse([single]($cutX - $cutR), [single]($cutY - $cutR), [single](2 * $cutR), [single](2 * $cutR))
  $reg = [System.Drawing.Region]::new($disc)
  $reg.Exclude($cut)

  # Farbverlauf: links hell-creme, zum Terminator hin dunkler
  $rect = [System.Drawing.RectangleF]::new([single]($cx - $r), [single]($cy - $r), [single](2 * $r), [single](2 * $r))
  $mb = [System.Drawing.Drawing2D.LinearGradientBrush]::new($rect, (Get-Color '#FFF9E3'), (Get-Color '#D6CAA5'), 0.0)
  $cb = [System.Drawing.Drawing2D.ColorBlend]::new(3)
  $cb.Colors = [System.Drawing.Color[]]@((Get-Color '#FFF9E3'), (Get-Color '#F1E6C2'), (Get-Color '#D6CAA5'))
  $cb.Positions = [single[]]@(0.0, 0.5, 1.0)
  $mb.InterpolationColors = $cb
  $g.FillRegion($mb, $reg)

  $g.Clip = $reg

  # Maria: grosse, sehr weiche Flecken (kaum sichtbar)
  foreach ($m in @(@(-0.55, -0.15, 0.34), @(-0.30, 0.28, 0.30), @(-0.72, 0.38, 0.24), @(-0.18, -0.48, 0.22), @(-0.62, -0.66, 0.18), @(-0.40, 0.70, 0.18))) {
    Draw-Nebula $g ($cx + $m[0] * $r) ($cy + $m[1] * $r) ($m[2] * $r) ($m[2] * $r) '#9F9470' 17
  }

  # Krater: nur angedeutet (sehr feine Ringe, minimaler Kontrast)
  $craters = @(
    @(-0.80, -0.05, 0.10), @(-0.68, 0.42, 0.13), @(-0.60, -0.46, 0.08), @(-0.88, 0.30, 0.06),
    @(-0.52, 0.74, 0.07), @(-0.74, -0.70, 0.05), @(-0.38, 0.12, 0.09), @(-0.30, -0.28, 0.05),
    @(-0.46, 0.52, 0.06), @(-0.20, 0.50, 0.04), @(-0.55, 0.05, 0.04), @(-0.82, 0.62, 0.05)
  )
  foreach ($c in $craters) {
    $rr = $c[2] * $r
    $px = $cx + $c[0] * $r
    $py = $cy + $c[1] * $r
    $fillb = [System.Drawing.SolidBrush]::new((Get-Color '#8F8466' 6))
    $g.FillEllipse($fillb, [single]($px - $rr), [single]($py - $rr), [single](2 * $rr), [single](2 * $rr))
    $fillb.Dispose()
    $pen = [System.Drawing.Pen]::new((Get-Color '#8F8466' 11), [single]([Math]::Max(0.8, $r * 0.005)))
    $g.DrawEllipse($pen, [single]($px - $rr), [single]($py - $rr), [single](2 * $rr), [single](2 * $rr))
    $pen.Dispose()
    $hp = [System.Drawing.Pen]::new((Get-Color '#FFFFFF' 14), [single]([Math]::Max(0.8, $r * 0.004)))
    $g.DrawArc($hp, [single]($px - $rr), [single]($py - $rr), [single](2 * $rr), [single](2 * $rr), 200.0, 80.0)
    $hp.Dispose()
  }

  # feine Koernung (Mikro-Struktur)
  for ($i = 0; $i -lt [int]($r * 5); $i++) {
    $px = $cx + ($rnd.NextDouble() * 2 - 1) * $r
    $py = $cy + ($rnd.NextDouble() * 2 - 1) * $r
    $s = 0.7 + $rnd.NextDouble() * 2.2
    $a = 3 + $rnd.Next(0, 5)
    if ($rnd.NextDouble() -lt 0.5) { $col = Get-Color '#8F8466' $a } else { $col = Get-Color '#FFFFFF' $a }
    $b = [System.Drawing.SolidBrush]::new($col)
    $g.FillEllipse($b, [single]($px - $s / 2), [single]($py - $s / 2), [single]$s, [single]$s)
    $b.Dispose()
  }

  # weicher Terminator: zur Schattenkante hin dunkler
  $n = [int][Math]::Max(6, $r * 0.18)
  $stepA = [int][Math]::Max(2, 4)
  for ($k = 1; $k -le $n; $k++) {
    $tp = [System.Drawing.Pen]::new((Get-Color '#3A2470' $stepA), [single](2 * $k))
    $g.DrawEllipse($tp, [single]($cutX - $cutR), [single]($cutY - $cutR), [single](2 * $cutR), [single](2 * $cutR))
    $tp.Dispose()
  }

  # heller Rand an der Aussenkante
  $limb = [System.Drawing.Pen]::new((Get-Color '#FFF6D8' 70), [single]([Math]::Max(1.5, $r * 0.012)))
  $g.DrawEllipse($limb, [single]($cx - $r), [single]($cy - $r), [single](2 * $r), [single](2 * $r))
  $limb.Dispose()

  $g.ResetClip()
  $mb.Dispose(); $reg.Dispose(); $disc.Dispose(); $cut.Dispose()
}

# ---------------------------------------------------------------- Landschaft
function Get-RidgeY([double]$x, [double]$base, [double]$amp, [double]$p1, [double]$p2, [double]$p3) {
  return $base - $amp * (0.55 * [Math]::Sin($x / 310.0 + $p1) + 0.28 * [Math]::Sin($x / 130.0 + $p2) + 0.17 * [Math]::Sin($x / 47.0 + $p3))
}

function Draw-Ridge($g, [int]$w, [int]$h, [double]$base, [double]$amp, [int]$seed, [string]$topHex, [int]$topA, [string]$botHex, [int]$botA) {
  $rnd = [System.Random]::new($seed)
  $p1 = $rnd.NextDouble() * 6.28; $p2 = $rnd.NextDouble() * 6.28; $p3 = $rnd.NextDouble() * 6.28
  $pts = New-Object 'System.Collections.Generic.List[System.Drawing.PointF]'
  for ($x = 0; $x -le $w + 6; $x += 6) {
    $y = Get-RidgeY $x $base $amp $p1 $p2 $p3
    $pts.Add([System.Drawing.PointF]::new([single]$x, [single]$y))
  }
  $pts.Add([System.Drawing.PointF]::new([single]($w + 6), [single]$h))
  $pts.Add([System.Drawing.PointF]::new(0, [single]$h))
  $top = [Math]::Max(0, $base - $amp - 2)
  $rect = [System.Drawing.RectangleF]::new(0, [single]$top, [single]$w, [single]($h - $top))
  $br = [System.Drawing.Drawing2D.LinearGradientBrush]::new($rect, (Get-Color $topHex $topA), (Get-Color $botHex $botA), 90.0)
  $g.FillPolygon($br, $pts.ToArray())
  $br.Dispose()
  return @($p1, $p2, $p3)
}

# kleine Tannen-Silhouetten auf einem Hoehenzug
function Draw-Pines($g, [int]$w, [double]$base, [double]$amp, [double[]]$ph, [int]$seed, [int]$count, [double]$scale, [string]$hex) {
  $rnd = [System.Random]::new($seed)
  $br = [System.Drawing.SolidBrush]::new((Get-Color $hex 255))
  for ($i = 0; $i -lt $count; $i++) {
    $x = $rnd.NextDouble() * $w
    $y = Get-RidgeY $x $base $amp $ph[0] $ph[1] $ph[2]
    $th = (26 + $rnd.NextDouble() * 38) * $scale
    $tw = $th * 0.34
    $tiers = 3
    for ($t = 0; $t -lt $tiers; $t++) {
      $ty = $y - $th * ($t / ($tiers + 0.3)) * 0.78
      $tierH = $th * 0.5
      $tierW = $tw * (1.0 - $t * 0.28)
      $tri = @(
        [System.Drawing.PointF]::new([single]$x, [single]($ty - $tierH)),
        [System.Drawing.PointF]::new([single]($x - $tierW), [single]$ty),
        [System.Drawing.PointF]::new([single]($x + $tierW), [single]$ty)
      )
      $g.FillPolygon($br, $tri)
    }
    $g.FillRectangle($br, [single]($x - $tw * 0.07), [single]($y - $th * 0.05), [single]($tw * 0.14), [single]($th * 0.12))
  }
  $br.Dispose()
}

# waagerechter Dunstschleier
function Draw-Fog($g, [int]$w, [double]$y0, [double]$y1, [string]$hex, [int]$alpha) {
  $rect = [System.Drawing.RectangleF]::new(0, [single]$y0, [single]$w, [single]($y1 - $y0))
  $br = [System.Drawing.Drawing2D.LinearGradientBrush]::new($rect, (Get-Color $hex 0), (Get-Color $hex 0), 90.0)
  $cb = [System.Drawing.Drawing2D.ColorBlend]::new(3)
  $cb.Colors = [System.Drawing.Color[]]@((Get-Color $hex 0), (Get-Color $hex $alpha), (Get-Color $hex 0))
  $cb.Positions = [single[]]@(0.0, 0.55, 1.0)
  $br.InterpolationColors = $cb
  $g.FillRectangle($br, $rect)
  $br.Dispose()
}

function Draw-Vignette($g, [int]$w, [int]$h, [int]$alpha) {
  $path = [System.Drawing.Drawing2D.GraphicsPath]::new()
  $path.AddRectangle([System.Drawing.RectangleF]::new(0, 0, [single]$w, [single]$h))
  $pgb = [System.Drawing.Drawing2D.PathGradientBrush]::new($path)
  $pgb.CenterColor = (Get-Color '#000000' 0)
  $pgb.SurroundColors = [System.Drawing.Color[]]@((Get-Color '#02000F' $alpha))
  $pgb.FocusScales = [System.Drawing.PointF]::new(0.55, 0.55)
  $g.FillPath($pgb, $path)
  $pgb.Dispose(); $path.Dispose()
}

function Draw-SpacedText($g, [string]$text, [string]$fontName, [double]$px, [double]$x, [double]$y, [double]$spacing, [string]$hex, [int]$alpha) {
  $f = [System.Drawing.Font]::new($fontName, [single]$px, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
  $br = [System.Drawing.SolidBrush]::new((Get-Color $hex $alpha))
  $sf = [System.Drawing.StringFormat]::GenericTypographic
  $cx = $x
  foreach ($ch in $text.ToCharArray()) {
    $s = [string]$ch
    $g.DrawString($s, $f, $br, [single]$cx, [single]$y, $sf)
    $sz = $g.MeasureString($s, $f, [System.Drawing.PointF]::new(0, 0), $sf)
    $cx += $sz.Width + $spacing
  }
  $br.Dispose(); $f.Dispose()
  return $cx
}

# ---------------------------------------------------------------- komplette Szene
function Build-Scene([int]$w, [int]$h, [double]$moonX, [double]$moonY, [double]$moonR, [int]$stars, [int]$seed, [double]$scale, [bool]$withText) {
  $c = New-Canvas $w $h
  $g = $c.G
  Fill-Sky $g $w $h

  # Farbnebel in mehreren Schichten
  Draw-Nebula $g ($w * 0.22) ($h * 0.62) ($w * 0.40) ($h * 0.30) '#7B3FE4' 70
  Draw-Nebula $g ($w * 0.78) ($h * 0.80) ($w * 0.36) ($h * 0.20) '#C04FD8' 44
  Draw-Nebula $g ($w * 0.50) ($h * 0.28) ($w * 0.46) ($h * 0.22) '#4A2BC0' 38
  Draw-Nebula $g ($w * 0.10) ($h * 0.18) ($w * 0.22) ($h * 0.14) '#A770FF' 30

  # Sterne in Schichten: viele winzige, einige mittlere, wenige helle mit Funkeln
  Draw-Stars $g $w $h $stars $seed (0.7 * $scale) (1.5 * $scale) 70 190
  Draw-Stars $g $w $h ([int]($stars / 6)) ($seed + 1) (1.6 * $scale) (2.6 * $scale) 140 235
  $rnd = [System.Random]::new($seed + 2)
  for ($i = 0; $i -lt 7; $i++) {
    $fx = $rnd.NextDouble() * $w
    $fy = $rnd.NextDouble() * $h * 0.55
    Draw-Flare $g $fx $fy ((14 + $rnd.NextDouble() * 16) * $scale) 140 '#EADFFF'
  }
  Draw-ShootingStar $g ($w * 0.20) ($h * 0.13) ($w * 0.30) ($h * 0.20)

  Draw-Moon $g $moonX $moonY $moonR 2.7 ($seed + 5)

  # Dunst am Horizont und gestaffelte Huegelketten (Luftperspektive)
  Draw-Fog $g $w ($h * 0.62) ($h * 0.86) '#B48CFF' 46
  $ph1 = Draw-Ridge $g $w $h ($h * 0.80) ($h * 0.060) ($seed + 11) '#5B34A0' 175 '#2E1766' 255
  Draw-Fog $g $w ($h * 0.78) ($h * 0.92) '#9B6BFF' 40
  $ph2 = Draw-Ridge $g $w $h ($h * 0.89) ($h * 0.055) ($seed + 12) '#34197A' 255 '#1C0C4A' 255
  Draw-Fog $g $w ($h * 0.88) ($h * 0.98) '#7B3FE4' 34
  $ph3 = Draw-Ridge $g $w $h ($h * 0.965) ($h * 0.040) ($seed + 13) '#170938' 255 '#07031A' 255
  Draw-Pines $g $w ($h * 0.89) ($h * 0.055) $ph2 ($seed + 21) ([int]($w / 70)) $scale '#1A0C48'
  Draw-Pines $g $w ($h * 0.965) ($h * 0.040) $ph3 ($seed + 22) ([int]($w / 55)) ($scale * 1.25) '#07031A'

  Draw-Vignette $g $w $h 150

  if ($withText) {
    $x0 = $w * 0.075
    $y0 = $h * 0.30
    $end = Draw-SpacedText $g 'ElaOS' 'Segoe UI Light' (118 * $scale) $x0 $y0 (16 * $scale) '#F6F0FF' 245
    $pen = [System.Drawing.Pen]::new((Get-Color '#B48CFF' 150), [single]([Math]::Max(1.0, 2 * $scale)))
    $ly = $y0 + 150 * $scale
    $g.DrawLine($pen, [single]($x0 + 4 * $scale), [single]$ly, [single]($x0 + 150 * $scale), [single]$ly)
    $pen.Dispose()
    [void](Draw-SpacedText $g 'DEIN MOND FUER STEAM' 'Segoe UI' (26 * $scale) ($x0 + 4 * $scale) ($ly + 18 * $scale) (7 * $scale) '#D2B4FF' 200)
  }
  return $c
}

# 1) Wallpaper 1920x1080
$c = Build-Scene 1920 1080 1390 360 215 1100 7 1.0 $true
Save-Png $c (Join-Path $OutDir 'moon-wallpaper.png')

# 2) Syslinux-Splash 640x480 (BIOS-Bootmenue der ISO); Text unten links auf den Huegeln
$c = Build-Scene 640 480 510 120 58 260 11 0.34 $false
[void](Draw-SpacedText $c.G 'ElaOS' 'Segoe UI Light' 46 28 400 6 '#F6F0FF' 235)
Save-Png $c (Join-Path $OutDir 'splash.png')

# 3) Plymouth: Mond mit Schimmer (transparent), Wortmarke, Stern, Fortschrittsbalken
$c = New-Canvas 512 512
$c.G.Clear([System.Drawing.Color]::Transparent)
Draw-Moon $c.G 256 256 96 2.6 31
Save-Png $c (Join-Path $OutDir 'plymouth\moon.png')

$c = New-Canvas 560 130
$c.G.Clear([System.Drawing.Color]::Transparent)
[void](Draw-SpacedText $c.G 'ElaOS' 'Segoe UI Light' 96 56 8 14 '#F6F0FF' 245)
Save-Png $c (Join-Path $OutDir 'plymouth\logo.png')

$c = New-Canvas 32 32
$c.G.Clear([System.Drawing.Color]::Transparent)
Draw-Flare $c.G 16 16 12 150 '#EADFFF'
Save-Png $c (Join-Path $OutDir 'plymouth\star.png')

$c = New-Canvas 64 4
$rect = [System.Drawing.Rectangle]::new(0, 0, 64, 4)
$br = [System.Drawing.Drawing2D.LinearGradientBrush]::new($rect, (Get-Color '#7B3FE4'), (Get-Color '#D9C8FF'), 0.0)
$c.G.FillRectangle($br, $rect)
$br.Dispose()
Save-Png $c (Join-Path $OutDir 'plymouth\bar.png')
