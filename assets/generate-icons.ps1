# Icon Generator Script
# Creates simple green and red ICO files for SSH Tunnel Monitor
# Run this script once to generate the icon assets

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms

# Use script directory directly (we are already in assets folder)
$assetsPath = $PSScriptRoot

# -----------------------------------------------------------------------------
# Create Green Icon (Connected)
# -----------------------------------------------------------------------------
$size = New-Object System.Drawing.Size(32, 32)
$bitmapGreen = New-Object System.Drawing.Bitmap($size.Width, $size.Height)
$graphicsGreen = [System.Drawing.Graphics]::FromImage($bitmapGreen)

# Clear background
$graphicsGreen.Clear([System.Drawing.Color]::Transparent)

# Draw green circle
$brushGreen = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::LimeGreen)
$penGreen = New-Object System.Drawing.Pen([System.Drawing.Color]::DarkGreen, 2)
$rectGreen = New-Object System.Drawing.Rectangle(4, 4, 24, 24)
$graphicsGreen.FillEllipse($brushGreen, $rectGreen)
$graphicsGreen.DrawEllipse($penGreen, $rectGreen)

# Draw checkmark
$penCheck = New-Object System.Drawing.Pen([System.Drawing.Color]::White, 3)
$point1 = New-Object System.Drawing.Point(10, 16)
$point2 = New-Object System.Drawing.Point(14, 20)
$point3 = New-Object System.Drawing.Point(22, 12)
$graphicsGreen.DrawLine($penCheck, $point1, $point2)
$graphicsGreen.DrawLine($penCheck, $point2, $point3)

# Save as ICO
$iconGreen = [System.Drawing.Icon]::FromHandle($bitmapGreen.GetHicon())
$iconGreenPath = Join-Path $assetsPath "icon_green.ico"
$streamGreen = New-Object System.IO.FileStream($iconGreenPath, [System.IO.FileMode]::Create)
$iconGreen.Save($streamGreen)
$streamGreen.Close()
$iconGreen.Dispose()
$bitmapGreen.Dispose()
$graphicsGreen.Dispose()

Write-Host "Created: $iconGreenPath" -ForegroundColor Green

# -----------------------------------------------------------------------------
# Create Red Icon (Disconnected/Error)
# -----------------------------------------------------------------------------
$bitmapRed = New-Object System.Drawing.Bitmap($size.Width, $size.Height)
$graphicsRed = [System.Drawing.Graphics]::FromImage($bitmapRed)

# Clear background
$graphicsRed.Clear([System.Drawing.Color]::Transparent)

# Draw red circle
$brushRed = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::Red)
$penRed = New-Object System.Drawing.Pen([System.Drawing.Color]::DarkRed, 2)
$rectRed = New-Object System.Drawing.Rectangle(4, 4, 24, 24)
$graphicsRed.FillEllipse($brushRed, $rectRed)
$graphicsRed.DrawEllipse($penRed, $rectRed)

# Draw X mark
$penX = New-Object System.Drawing.Pen([System.Drawing.Color]::White, 3)
$graphicsRed.DrawLine($penX, 10, 10, 22, 22)
$graphicsRed.DrawLine($penX, 22, 10, 10, 22)

# Save as ICO
$iconRed = [System.Drawing.Icon]::FromHandle($bitmapRed.GetHicon())
$iconRedPath = Join-Path $assetsPath "icon_red.ico"
$streamRed = New-Object System.IO.FileStream($iconRedPath, [System.IO.FileMode]::Create)
$iconRed.Save($streamRed)
$streamRed.Close()
$iconRed.Dispose()
$bitmapRed.Dispose()
$graphicsRed.Dispose()

Write-Host "Created: $iconRedPath" -ForegroundColor Red

Write-Host "`nIcons generated successfully!" -ForegroundColor Green
