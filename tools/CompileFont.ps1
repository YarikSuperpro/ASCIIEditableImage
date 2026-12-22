#Requires -Version 5.1
<#
Copyright 2026 Yarik_superpro

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.

.SYNOPSIS
Bakes a local TTF/OTF and builds the complete ASCIIEditableImage module.
.DESCRIPTION
Windows only. All six parameters are required. The output directory must
not exist. Inputs remain unchanged; no downloads, font installation,
administrator access, or execution-policy changes are performed.
The supplied font license must permit the intended conversion/distribution.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$FontPath,
    [Parameter(Mandatory=$true)][string]$LicensePath,
    [Parameter(Mandatory=$true)][string]$NoticePath,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [Parameter(Mandatory=$true)][ValidateRange(1,96)][int]$FontSize,
    [Parameter(Mandatory=$true)][ValidateSet('Regular','Bold','Italic','BoldItalic')][string]$Style
)

Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$buildScript=Join-Path $PSScriptRoot 'Build.ps1'
if (-not [IO.File]::Exists($buildScript)) { throw 'Keep CompileFont.ps1,Build.ps1,and Renderer.luau from the compiler package together.' }
if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) {
    throw 'CompileFont.ps1 requires Windows with System.Drawing and WPF.'
}
$fontFile=(Get-Item -LiteralPath $FontPath).FullName
$licenseFile=(Get-Item -LiteralPath $LicensePath).FullName
$noticeFile=(Get-Item -LiteralPath $NoticePath).FullName
if ([IO.Path]::GetExtension($fontFile).ToLowerInvariant() -notin @('.ttf','.otf')) {
    throw 'Supply a single-face .ttf or .otf file,not a font collection or archive.'
}
$destination=$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)
if (Test-Path -LiteralPath $destination) { throw 'OutputDirectory already exists. Choose a new directory;existing files are never overwritten.' }
$license=[IO.File]::ReadAllText($licenseFile)
$notice=[IO.File]::ReadAllText($noticeFile)
if ([string]::IsNullOrWhiteSpace($license) -or [string]::IsNullOrWhiteSpace($notice)) {
    throw 'Supply nonempty license and copyright/attribution files for this font.'
}
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName PresentationCore

#Read the actual font CMAP;do not silently substitute another font.
$typeface=[System.Windows.Media.GlyphTypeface]::new([Uri]::new($fontFile))
for ($code=32; $code -le 126; $code++) {
    if (-not $typeface.CharacterToGlyphMap.ContainsKey($code) -or $typeface.CharacterToGlyphMap[$code] -eq 0) {
        throw ('The font is missing ASCII {0} (U+{0:X4}).' -f $code)
    }
}

$collection=$null
$family=$null
$font=$null
$format=$null
$probe=$null
$graphics=$null
$sheet=$null
try {
    $collection=[System.Drawing.Text.PrivateFontCollection]::new()
    $collection.AddFontFile($fontFile)
    if ($collection.Families.Count -ne 1) { throw 'The font file must contain one family.' }
    $family=$collection.Families[0]
    $fontStyle=[System.Drawing.FontStyle][Enum]::Parse([System.Drawing.FontStyle],$Style)
    if (-not $family.IsStyleAvailable($fontStyle)) { throw "Style $Style is not present in the supplied font file." }
    $font=[System.Drawing.Font]::new($family,$FontSize,$fontStyle,[System.Drawing.GraphicsUnit]::Pixel)
    $format=[System.Drawing.StringFormat]::GenericTypographic.Clone()
    $format.FormatFlags=$format.FormatFlags -bor [System.Drawing.StringFormatFlags]::NoClip -bor [System.Drawing.StringFormatFlags]::NoFontFallback
    $probe=[System.Drawing.Bitmap]::new(256,256,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $graphics=[System.Drawing.Graphics]::FromImage($probe)
    $graphics.TextRenderingHint=[System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $alpha=[byte[]]::new(95*32*64)
    $scan=[byte[]]::new(256*256*4)
    $rectangle=[System.Drawing.Rectangle]::new(0,0,256,256)

    for ($code=32; $code -le 126; $code++) {
        $graphics.Clear([System.Drawing.Color]::Transparent)
        $graphics.DrawString([string][char]$code,$font,[System.Drawing.Brushes]::White,[System.Drawing.PointF]::new(65,64),$format)
        $locked=$probe.LockBits($rectangle,[System.Drawing.Imaging.ImageLockMode]::ReadOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        try {
            for ($row=0; $row -lt 256; $row++) {
                [Runtime.InteropServices.Marshal]::Copy([IntPtr]::Add($locked.Scan0,$row*$locked.Stride),$scan,$row*256*4,256*4)
            }
        } finally { $probe.UnlockBits($locked) }
        $ink=0
        $glyphOffset=($code-32)*32*64
        for ($y=0; $y -lt 256; $y++) {
            for ($x=0; $x -lt 256; $x++) {
                $coverage=$scan[($y*256+$x)*4+3]
                if ($coverage -eq 0) { continue }
                $ink++
                $cellX=$x-64
                $cellY=$y-64
                if ($cellX -lt 1 -or $cellX -gt 30 -or $cellY -lt 1 -or $cellY -gt 62) {
                    throw "ASCII $code would touch or exceed its 32x64 cell. Reduce FontSize;glyphs are never silently cropped."
                }
                if ($code -eq 32) { throw 'This renderer requires a blank ASCII space glyph.' }
                $alpha[$glyphOffset+$cellY*32+$cellX]=$coverage
            }
        }
        if ($code -ne 32 -and $ink -eq 0) { throw "ASCII $code produced no visible glyph." }
    }

    $fontBytes=[byte[]]::new(128*32*64)
    [Array]::Copy($alpha,0,$fontBytes,32*32*64,$alpha.Length)
    $sourceHash=(Get-FileHash -LiteralPath $fontFile -Algorithm SHA256).Hash
    $hasher=[Security.Cryptography.SHA256]::Create()
    try {
        $pixelHash=[BitConverter]::ToString($hasher.ComputeHash($alpha)).Replace('-','')
        $fontHash=[BitConverter]::ToString($hasher.ComputeHash($fontBytes)).Replace('-','')
    }
    finally { $hasher.Dispose() }
    $metadata=[ordered]@{
        Family=$family.Name
        Style=$Style
        SourceFontSize=$FontSize
        CellWidth=32
        CellHeight=64
        FirstCodepoint=32
        LastCodepoint=126
        SourceFile=[IO.Path]::GetFileName($fontFile)
        SourceSHA256=$sourceHash
        AlphaSHA256=$pixelHash
        AlphaBytes=$alpha.Length
        FontBytes=$fontBytes.Length
        FontSHA256=$fontHash
        Encoding='A8-direct'
    }
    $attribution="Font: $($family.Name)`nStyle: $Style;source size: $FontSize px;32x64 grayscale cells;ASCII 32..126.`nSource file: $($metadata.SourceFile)`nSource SHA256: $sourceHash`nModified: glyphs rasterized into a direct A8 buffer by CompileFont.ps1.`n`nFONT ATTRIBUTION`n$notice"
    $embeddedNotice="$attribution`n`nFONT LICENSE`n$license"
    #Choose a delimiter absent from all supplied text,so notices cannot escape the comment.
    $equals='='
    while ($embeddedNotice.Contains(']'+$equals+']')) { $equals+='=' }
    $builder=[Text.StringBuilder]::new()
    [void]$builder.AppendLine('--!strict')
    [void]$builder.AppendLine('--!optimize 2')
    [void]$builder.AppendLine('--Generated font data;its original license is preserved below.')
    [void]$builder.AppendLine('--['+$equals+'[')
    [void]$builder.AppendLine($embeddedNotice)
    [void]$builder.AppendLine(']'+$equals+']')
    [void]$builder.AppendLine('local Font=buffer.fromstring("\z')
    for ($i=0; $i -lt $fontBytes.Length; $i+=128) {
        for ($j=$i; $j -lt [Math]::Min($i+128,$fontBytes.Length); $j++) {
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

    #Nothing is written until validation/rasterization has succeeded.
    [void](New-Item -ItemType Directory -Path $destination -ErrorAction Stop)
    $utf8=[Text.UTF8Encoding]::new($false)
    [IO.File]::WriteAllText((Join-Path $destination 'Font.generated.luau'),$builder.ToString(),$utf8)
    [IO.File]::WriteAllText((Join-Path $destination 'Font.metadata.json'),($metadata | ConvertTo-Json),$utf8)
    [IO.File]::WriteAllText((Join-Path $destination 'FONT-NOTICE.txt'),$attribution,$utf8)
    [IO.File]::Copy($licenseFile,(Join-Path $destination 'FONT-LICENSE.txt'))

    $sheet=[System.Drawing.Bitmap]::new(512,384,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($slot=0; $slot -lt 95; $slot++) {
        $left=($slot%16)*32
        $top=[Math]::Floor($slot/16)*64
        for ($y=0; $y -lt 64; $y++) {
            for ($x=0; $x -lt 32; $x++) {
                $coverage=$alpha[$slot*2048+$y*32+$x]
                $sheet.SetPixel($left+$x,$top+$y,[System.Drawing.Color]::FromArgb($coverage,255,255,255))
            }
        }
    }
    $sheet.Save((Join-Path $destination 'Glyphs.png'),[System.Drawing.Imaging.ImageFormat]::Png)
    & $buildScript -FontDirectory $destination -OutputDirectory $destination
    Write-Output "Compiled $($family.Name): $($alpha.Length) glyph alpha bytes,$($fontBytes.Length) direct buffer bytes."
    Write-Output "Output: $destination"
} finally {
    if ($null -ne $sheet) { $sheet.Dispose() }
    if ($null -ne $graphics) { $graphics.Dispose() }
    if ($null -ne $probe) { $probe.Dispose() }
    if ($null -ne $format) { $format.Dispose() }
    if ($null -ne $font) { $font.Dispose() }
    if ($null -ne $family) { $family.Dispose() }
    if ($null -ne $collection) { $collection.Dispose() }
}
