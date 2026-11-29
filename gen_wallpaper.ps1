# PowerShell script to generate wallpaper.png using .NET
# Run: powershell -ExecutionPolicy Bypass -File gen_wallpaper.ps1

$width = 1080
$height = 2400
$outPath = Join-Path $PSScriptRoot "assets\wallpaper.png"

# Create a dark gradient bitmap
Add-Type -AssemblyName System.Drawing
$bmp = New-Object System.Drawing.Bitmap $width, $height

for ($y = 0; $y -lt $height; $y++) {
    $t = $y / $height
    $r = [int](10 + 15 * $t)
    $g = [int](10 + 10 * $t)
    $b = [int](20 + 25 * $t)

    # Subtle horizontal bands
    $band = [int](5 * (1 + ($y / 80 - [int]($y / 80)) * 2))
    $r = [Math]::Min(255, $r + $band)
    $g = [Math]::Min(255, $g + $band)
    $b = [Math]::Min(255, $b + $band)

    $color = [System.Drawing.Color]::FromArgb($r, $g, $b)

    for ($x = 0; $x -lt $width; $x++) {
        $bmp.SetPixel($x, $y, $color)
    }

    if ($y % 400 -eq 0) {
        Write-Host "Progress: $y / $height"
    }
}

$bmp.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

Write-Host "Generated: $outPath"
Write-Host "Size: $([System.IO.FileInfo]$outPath).Length bytes"