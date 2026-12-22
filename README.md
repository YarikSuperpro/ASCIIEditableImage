# ASCIIEditableImage

A standalone Luau library for drawing antialiased ASCII text into RGBA8 pixel buffers for Roblox EditableImage operations. No plugins,connections,or runtime font assets are required. The module does not create images,Content,or UI.

Copy `ASCIIEditableImage.luau` into a ModuleScript named `ASCIIEditableImage`. Public operations use explicit numeric dimensions and coordinates;all arguments are required.

```luau
--!strict
--!optimize 2
local ASCII=require(script.Parent.ASCIIEditableImage)
local Draw=ASCII[4]::ASCII.Draw

local pixels:buffer=buffer.create(512*128*4)
Draw(pixels,"Hello, ASCII!",512,128,64,255,255,255,16,16)
--Pass pixels to EditableImage:WritePixelsBuffer when ready.
```

The complete `examples/EditableImage.luau` creates an image,draws text,freezes the result to static Content,and destroys the temporary image. Place the example beside the ModuleScript when running it.

## API

| Index | Exported type | Arguments | Result |
| --- | --- | --- | --- |
| 1 | `ASCII.Rasterize` | `text:string,width:number,height:number,fontSize:number,red:number,green:number,blue:number,x:number,y:number` | Fresh transparent RGBA8 `buffer` |
| 2 | `ASCII.RasterizeOpaque` | Same arguments,then `backgroundRed:number,backgroundGreen:number,backgroundBlue:number` | Fresh opaque RGBA8 `buffer` |
| 3 | `ASCII.Measure` | `text:string,fontSize:number` | Logical `width:number,height:number` |
| 4 | `ASCII.Draw` | `pixels:buffer`,then the index 1 arguments | Blends into the existing buffer;returns nothing |

Cast indexed operations using their exported type,for example `local RasterizeOpaque=ASCII[2]::ASCII.RasterizeOpaque`.

- Width and height are integers from 1 through 1024. Draw requires exactly `width*height*4` buffer bytes.
- `fontSize` is a positive finite line height in pixels. Each monospace advance is half that height. X/Y are pixel coordinates from the canvas's upper-left corner.
- Text clips to the canvas without automatic wrapping. Measure includes whitespace;empty text measures `0,0`.
- Buffers use straight-alpha RGBA8. Draw applies source-over blending and preserves pixels outside the glyphs. All operations are synchronous.
- ASCII 32..126 is printable. LF/VT/FF start another line;CR resets the column;TAB advances to a four-column stop;BS retreats one column without erasing. Other ASCII controls and DEL are nonprinting. Supply ASCII input only.
- The hardcoded font uses 32x64 grayscale cells baked from Roboto Mono at 48px. Grayscale coverage and bilinear sampling antialias the edges. Large sizes magnify these baked cells;this is not an outline font renderer.

The library accepts numeric RGB bytes directly;it performs no Color3 construction or channel conversion.Vector2 appears only where Roblox's image APIs require it. Enable Roblox's Mesh / Image APIs before using EditableImage in an experience. The caller owns every EditableImage and must destroy it when finished;freeze unchanged results with `AssetService:CreateDataModelContentAsync` when appropriate.

The Luau API performs no input validation or defensive error handling. Callers supply valid dimensions,buffer lengths,finite coordinates,and integer RGB color channels in 0..255.

## Rebuilding

The tooling has no JavaScript or Node dependency. You normally do not need a separate build step:the font compilers below produce the complete library automatically.

To rebuild the module with the bundled font data without rasterizing again:

Windows PowerShell:

```powershell
.\tools\Build.ps1 -FontDirectory .\tools -OutputDirectory .
```

Linux,using only Python's standard library:

```bash
python3 tools/CompileFont.py build --font-directory ./tools --output .
```

These commands replace the root `ASCIIEditableImage.luau`,`NOTICE`,and `LICENSE`. Transparent and opaque variants are generated before runtime. The final font bytes are embedded as one `buffer.fromstring` literal,with no font-decoding loop at module initialization. Normal Roblox use needs only the generated Luau module.

### Compile your own font:prepare the files

Extract the release ZIP and open a terminal in the folder containing `ASCIIEditableImage.luau` and `tools`.

Choose a `.ttf` or `.otf` whose license permits bitmap conversion and your intended distribution. Create a `my-font` folder containing:

- `MyFont.ttf`: your font file;substitute its real filename in the commands.
- `MyFont-LICENSE.txt`: that font's actual license text,not this library's license unless they are the same.
- `MyFont-NOTICE.txt`: the font's copyright,attribution,and source information.

Both compilers require a **new output folder**. The examples use `MyFontOutput`;if it already exists,choose a different name. They do not install fonts or alter their source files.

### Windows:PowerShell

Use Windows PowerShell 5.1 or PowerShell 7 on Windows with System.Drawing and WPF available. Keep `CompileFont.ps1`,`Build.ps1`,and `Renderer.luau` together under `tools`. No Python installation is needed for this path.

Run this from the extracted release folder. All six arguments are required:

```powershell
.\tools\CompileFont.ps1 `
    -FontPath ".\my-font\MyFont.ttf" `
    -LicensePath ".\my-font\MyFont-LICENSE.txt" `
    -NoticePath ".\my-font\MyFont-NOTICE.txt" `
    -OutputDirectory ".\MyFontOutput" `
    -FontSize 48 `
    -Style Regular
```

For rebaking the bundled Roboto font specifically,`tools/BakeFont.ps1` remains available on Windows;run the Windows rebuild command afterward.

### Linux:Python

Use Python 3.10 or newer with virtual-environment support. The compiler uses Pillow/FreeType for rasterization and fontTools to check the font's character map. It does not require PowerShell.

If Python/venv are missing,on Debian or Ubuntu install them with your package manager:

```bash
sudo apt update
sudo apt install python3 python3-venv
```

Other distributions have different package-manager commands. Once Python and venv are available,create a local environment and install the two compiler dependencies:

```bash
python3 -m venv .venv
.venv/bin/python -m pip install -r tools/requirements.txt
```

Then compile your font and build the complete module in one command:

```bash
.venv/bin/python tools/CompileFont.py compile \
    --font "./my-font/MyFont.ttf" \
    --license "./my-font/MyFont-LICENSE.txt" \
    --notice "./my-font/MyFont-NOTICE.txt" \
    --output "./MyFontOutput" \
    --font-size 48 \
    --style Regular
```

The virtual environment stays in the extracted folder;no system-wide pip installation is needed. Keep `CompileFont.py`,`Renderer.luau`,and the bundled license together in the package layout.

### Font size and style

- `FontSize`/`--font-size` controls source rasterization size,1..96 pixels. It is different from the library's drawing line height.
- Each glyph must fit a 32x64 cell with a transparent border. If a glyph is rejected,reduce the source size,for example from 48 to 32,and choose a new output folder.
- `Style`/`--style` is `Regular`,`Bold`,`Italic`,or `BoldItalic`. On Linux it must match the face in the supplied font file;select the corresponding TTF/OTF rather than expecting synthesized styling.
- The font must contain printable ASCII 32..126. Proportional fonts still use fixed cell spacing. Unicode and variable-width layout are not added by this compiler.
- Windows uses GDI+ and Linux uses FreeType,so rasterized pixels can differ across backends. Both produce the same buffer layout and library API. Version/hash information is included in metadata.

### Use the compiled result

After either compile command:

1. Inspect `MyFontOutput/Glyphs.png` to check the characters visually.
2. Open **`MyFontOutput/ASCIIEditableImage.luau`**. This is the complete,ready-to-use module;no second build command is required.
3. Copy that file into your Roblox ModuleScript. Do not use `Font.generated.luau` as the complete module:it is only the font-data fragment.
4. Keep `LICENSE`,`NOTICE`,and the font's own license/attribution when distributing your build. The renderer's Apache license does not relicense the font.
5. Test with a fresh ModuleScript or new play session if an older version was already required;Studio caches module return values.

The output also includes `Font.generated.luau`,`FONT-LICENSE.txt`,`FONT-NOTICE.txt`,and `Font.metadata.json`. The library API is unchanged when swapping fonts.

### Rebuild an existing custom font

If you edit the renderer template or only need to reassemble previously compiled font data:

Windows:

```powershell
.\tools\Build.ps1 -FontDirectory .\MyFontOutput -OutputDirectory .\MyFontOutput
```

Linux,without rerunning rasterization or needing Pillow/fontTools:

```bash
python3 tools/CompileFont.py build --font-directory ./MyFontOutput --output ./MyFontOutput
```

These explicit rebuild commands replace generated files in the specified output folder. See `tools/FontCompiler.md` for the standalone compiler package's equivalent paths.

## Credits and license

Copyright 2026 Yarik_superpro. Licensed under Apache-2.0;see LICENSE.

Roboto Mono Regular bitmap data derives from version 2.000985,Copyright 2015 Google Inc. All Rights Reserved.,distributed under Apache-2.0. ASCII glyphs were rasterized into grayscale cells and embedded as a direct A8 buffer. The exact font source,hash,and conversion notice are in NOTICE. This package uses that specific Apache-2.0 release;it makes no licensing claim about later font releases.
