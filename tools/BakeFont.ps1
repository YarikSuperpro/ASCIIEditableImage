Add-Type -AssemblyName System.Drawing
$fontPath=Join-Path $PSScriptRoot 'RobotoMono-Regular.ttf'
$expectedHash='C7AB2D73CF7D538FACE08BCDDE95B928CE609A970237C8811CA3C76059C8BB2F'
if ((Get-FileHash -LiteralPath $fontPath -Algorithm SHA256).Hash -ne $expectedHash) { throw 'Unexpected font file; use the pinned Apache-2.0 Roboto Mono source in FONT-NOTICE.txt.' }
$collection=[System.Drawing.Text.PrivateFontCollection]::new()
$collection.AddFontFile($fontPath)
$font = [System.Drawing.Font]::new($collection.Families[0],48,[System.Drawing.FontStyle]::Regular,[System.Drawing.GraphicsUnit]::Pixel)
$format = [System.Drawing.StringFormat]::GenericTypographic.Clone()
$format.FormatFlags = $format.FormatFlags -bor [System.Drawing.StringFormatFlags]::NoClip
$bytes = [System.Collections.Generic.List[byte]]::new()
$sheet = [System.Drawing.Bitmap]::new(32*16,64*6)
$sheetGraphics = [System.Drawing.Graphics]::FromImage($sheet)
for ($code=32; $code -le 126; $code++) {
    $glyph = [System.Drawing.Bitmap]::new(32,64)
    $graphics = [System.Drawing.Graphics]::FromImage($glyph)
    $graphics.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $graphics.DrawString([string][char]$code,$font,[System.Drawing.Brushes]::White,[System.Drawing.PointF]::new(1,0),$format)
    for ($y=0; $y -lt 64; $y++) {
        for ($x=0; $x -lt 32; $x++) { $bytes.Add($glyph.GetPixel($x,$y).A) }
    }
    $slot=$code-32
    $sheetGraphics.DrawImageUnscaled($glyph,($slot%16)*32,[math]::Floor($slot/16)*64)
    $graphics.Dispose()
    $glyph.Dispose()
}
$fontBytes=[byte[]]::new(128*32*64)
$bytes.CopyTo($fontBytes,32*32*64)
$builder=[System.Text.StringBuilder]::new()
[void]$builder.AppendLine('--!strict')
[void]$builder.AppendLine('--!optimize 2')
[void]$builder.AppendLine('--Roboto Mono bitmap derivative:48px source,32x64 grayscale cells,ASCII 32..126.')
[void]$builder.AppendLine('--Copyright 2015 Google Inc. All Rights Reserved.')
[void]$builder.AppendLine('--Apache-2.0;see FONT-LICENSE.txt and FONT-NOTICE.txt.Baked by BakeFont.ps1.')
[void]$builder.AppendLine('--[=====[')
[void]$builder.AppendLine([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'FONT-LICENSE.txt')))
[void]$builder.AppendLine(']=====]')
[void]$builder.AppendLine('local Font=buffer.fromstring("\z')
for ($i=0; $i -lt $fontBytes.Length; $i+=128) {
    for ($j=$i; $j -lt [math]::Min($i+128,$fontBytes.Length); $j++) {
        $value=$fontBytes[$j]
        switch ($value) {
            0 { if ($j+1 -lt $fontBytes.Length -and $fontBytes[$j+1] -ge 48 -and $fontBytes[$j+1] -le 57) { [void]$builder.Append('\x00') } else { [void]$builder.Append('\0') } }
            7 { [void]$builder.Append('\a') }
            8 { [void]$builder.Append('\b') }
            9 { [void]$builder.Append('\t') }
            10 { [void]$builder.Append('\n') }
            11 { [void]$builder.Append('\v') }
            12 { [void]$builder.Append('\f') }
            13 { [void]$builder.Append('\r') }
            34 { [void]$builder.Append('\"') }
            92 { [void]$builder.Append('\\') }
            default { if ($value -ge 32 -and $value -le 126) { [void]$builder.Append([char]$value) } else { [void]$builder.Append(('\x{0:X2}' -f $value)) } }
        }
    }
    [void]$builder.AppendLine('\z')
}
[void]$builder.AppendLine('")')
[System.IO.File]::WriteAllText((Join-Path $PSScriptRoot 'Font.generated.luau'),$builder.ToString(),[System.Text.UTF8Encoding]::new($false))
$sheet.Save((Join-Path $PSScriptRoot 'Glyphs.png'),[System.Drawing.Imaging.ImageFormat]::Png)
$sheetGraphics.Dispose()
$sheet.Dispose()
$format.Dispose()
$font.Dispose()
$collection.Dispose()
Write-Output "Font: $($bytes.Count) glyph alpha bytes;$($fontBytes.Length) direct buffer bytes."
