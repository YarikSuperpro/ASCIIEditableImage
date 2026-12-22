# ASCIIEditableImage font compiler

Copyright 2026 Yarik_superpro. Code license:Apache-2.0;see LICENSE.

This standalone package supports Windows PowerShell and Linux Python. Both compilation commands produce the complete library in one new output folder. Keep the bundled scripts,`Renderer.luau`,and `LICENSE` together. No JavaScript or Node is used.

Choose a TTF/OTF whose license permits the intended bitmap conversion/distribution. Supply its original license and a separate copyright/attribution/source notice. The compiler preserves those terms;it cannot grant new font rights.

## Windows

Use Windows PowerShell 5.1 or PowerShell 7 on Windows with System.Drawing/WPF. Open PowerShell in the extracted compiler folder:

```powershell
.\CompileFont.ps1 `
    -FontPath .\MyFont.ttf `
    -LicensePath .\MyFont-LICENSE.txt `
    -NoticePath .\MyFont-NOTICE.txt `
    -OutputDirectory .\MyFontOutput `
    -FontSize 48 `
    -Style Regular
```

All six arguments are required. The script loads the font privately and invokes the bundled PowerShell builder automatically. No font installation,downloads,administrator access,or execution-policy changes are performed by the compiler.

## Linux

Use Python 3.10+ with venv support. If needed,on Debian/Ubuntu install `python3` and `python3-venv` with your package manager. Open a terminal in the extracted compiler folder:

```bash
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
.venv/bin/python CompileFont.py compile \
    --font ./MyFont.ttf \
    --license ./MyFont-LICENSE.txt \
    --notice ./MyFont-NOTICE.txt \
    --output ./MyFontOutput \
    --font-size 48 \
    --style Regular
```

Pillow/FreeType rasterizes the glyphs;fontTools checks the character map. Dependencies stay in the local virtual environment. PowerShell is not needed. Linux uses the exact face in the supplied file;the style argument must match it.

In the full library ZIP,these scripts and requirements are under `tools`. Its root README.md contains complete commands with those paths for both platforms.

## Arguments

| Windows / Linux | Meaning |
| --- | --- |
| FontPath / --font | A single-face TTF/OTF file |
| LicensePath / --license | The font's original license text |
| NoticePath / --notice | Font copyright,attribution,and source information |
| OutputDirectory / --output | A new folder;existing paths are refused |
| FontSize / --font-size | Integer source rasterization size,1..96 pixels |
| Style / --style | Regular,Bold,Italic,or BoldItalic |

## Output and installation

1. Inspect `MyFontOutput/Glyphs.png` for all 95 printable ASCII cells.
2. Copy **`MyFontOutput/ASCIIEditableImage.luau`** into a ModuleScript. It is the complete library;no second build command is required.
3. Preserve the accompanying `LICENSE`,`NOTICE`,`FONT-LICENSE.txt`,and `FONT-NOTICE.txt` when distributing your build. Renderer licensing does not relicense embedded font data.
4. Use a fresh ModuleScript or test session if an older version was already required;Studio caches module return values.

The folder also contains `Font.generated.luau` and `Font.metadata.json`. The font fragment is not a complete library module. It embeds a final 262144-byte A8 buffer with one buffer.fromstring call and no runtime decoding loop. Metadata records layout,source size,and hashes. The Python backend additionally records Pillow,FreeType,and fontTools versions.

## Rebuild existing font data

Windows:

```powershell
.\Build.ps1 -FontDirectory .\MyFontOutput -OutputDirectory .\MyFontOutput
```

Linux,using only Python's standard library:

```bash
python3 CompileFont.py build --font-directory ./MyFontOutput --output ./MyFontOutput
```

These explicit rebuild commands replace generated module/license/notice files in their output folder. The compile commands always require a new folder.

## Format and checks

The renderer uses fixed 32x64 cells with a transparent border. Reduce source size if a glyph does not fit. The font must contain ASCII 32..126 and a blank space glyph. Proportional fonts still use fixed cell spacing;Unicode and variable-width layout are not added. Antialiasing is grayscale.

Missing glyphs,clipping,and existing output folders are rejected before writing. Notices cannot escape their generated Luau comment. No font is installed,source files stay unchanged,and exported metadata contains no absolute input path. A later build/disk-write failure can leave a partial new output folder.

Windows GDI+ and Linux FreeType can produce different rasterized pixels;both use the same buffer layout and API. The standalone compiler package contains no font data.
