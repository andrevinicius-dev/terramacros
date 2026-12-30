Add-Type -AssemblyName System.Drawing

function New-TerraIcon([int]$Size, [string]$OutPath) {
    $bmp = New-Object System.Drawing.Bitmap($Size, $Size)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic

    # Warm cacao brown background with subtle radial feel
    $bgBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        (New-Object System.Drawing.Point(0, 0)),
        (New-Object System.Drawing.Point($Size, $Size)),
        [System.Drawing.Color]::FromArgb(255, 76, 52, 35),
        [System.Drawing.Color]::FromArgb(255, 48, 32, 21)
    )
    $pad = [int]($Size * 0.04)
    $r = [int]($Size * 0.22)
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $r * 2
    $rect = New-Object System.Drawing.Rectangle($pad, $pad, ($Size - $pad * 2), ($Size - $pad * 2))
    $path.AddArc($rect.X, $rect.Y, $d, $d, 180, 90)
    $path.AddArc($rect.Right - $d, $rect.Y, $d, $d, 270, 90)
    $path.AddArc($rect.Right - $d, $rect.Bottom - $d, $d, $d, 0, 90)
    $path.AddArc($rect.X, $rect.Bottom - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    $g.FillPath($bgBrush, $path)

    # Cream inner ring
    $ringPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(140, 232, 217, 193), [float]($Size * 0.028))
    $ringPad = [int]($Size * 0.14)
    $g.DrawEllipse($ringPen, $ringPad, $ringPad, ($Size - $ringPad * 2), ($Size - $ringPad * 2))

    # Left olive leaf
    $leaf1 = New-Object System.Drawing.Drawing2D.GraphicsPath
    $leaf1.AddBezier(
        [float]($Size * 0.50), [float]($Size * 0.68),
        [float]($Size * 0.24), [float]($Size * 0.62),
        [float]($Size * 0.24), [float]($Size * 0.34),
        [float]($Size * 0.48), [float]($Size * 0.26)
    )
    $leaf1.AddBezier(
        [float]($Size * 0.48), [float]($Size * 0.26),
        [float]($Size * 0.56), [float]($Size * 0.42),
        [float]($Size * 0.55), [float]($Size * 0.56),
        [float]($Size * 0.50), [float]($Size * 0.68)
    )
    $leafBrush1 = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 118, 154, 88))
    $g.FillPath($leafBrush1, $leaf1)

    # Right sage/moss leaf
    $leaf2 = New-Object System.Drawing.Drawing2D.GraphicsPath
    $leaf2.AddBezier(
        [float]($Size * 0.50), [float]($Size * 0.70),
        [float]($Size * 0.74), [float]($Size * 0.68),
        [float]($Size * 0.76), [float]($Size * 0.46),
        [float]($Size * 0.68), [float]($Size * 0.36)
    )
    $leaf2.AddBezier(
        [float]($Size * 0.68), [float]($Size * 0.36),
        [float]($Size * 0.56), [float]($Size * 0.42),
        [float]($Size * 0.50), [float]($Size * 0.54),
        [float]($Size * 0.50), [float]($Size * 0.70)
    )
    $leafBrush2 = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 168, 198, 134))
    $g.FillPath($leafBrush2, $leaf2)

    # Stem & wheat seed curve
    $stemPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 246, 241, 231), [float]($Size * 0.032))
    $stemPen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $stemPen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $g.DrawLine($stemPen, [float]($Size * 0.50), [float]($Size * 0.76), [float]($Size * 0.49), [float]($Size * 0.38))

    # Soil mound arc at bottom
    $soilBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 196, 123, 43))
    $g.FillPie($soilBrush, [float]($Size * 0.30), [float]($Size * 0.69), [float]($Size * 0.40), [float]($Size * 0.20), 180, 180)

    $dir = Split-Path -Parent $OutPath
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $bmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose()
    $bmp.Dispose()
}

$base = "C:\Users\chipam\.gemini\antigravity\scratch\terra-macros\icons"
New-TerraIcon 192 "$base\icon-192.png"
New-TerraIcon 512 "$base\icon-512.png"
Write-Output "Generated icon-192.png and icon-512.png"
