--!strict
--!optimize 2
--Copyright 2026 Yarik_superpro;SPDX-License-Identifier:Apache-2.0
--Place this example beside the ASCIIEditableImage ModuleScript.
local ASCII=require(script.Parent.ASCIIEditableImage)
local Draw=ASCII[4]::ASCII.Draw
local AssetService=game:GetService("AssetService")
local width:number=768
local height:number=512
--Vector2 is used only at the Roblox image API boundary.
local image=AssetService:CreateEditableImage({Size=Vector2.new(width,height)})::EditableImage
image:DrawRectangle(Vector2.zero,image.Size,Color3.fromRGB(17,20,25),0,Enum.ImageCombineType.Overwrite)
local pixels:buffer=image:ReadPixelsBuffer(Vector2.zero,image.Size)
Draw(pixels,"Hello, ASCII!",width,height,80,255,142,0,124,216)
image:WritePixelsBuffer(Vector2.zero,image.Size,pixels)
--Perform any additional EditableImage operations before freezing.
local _,content=AssetService:CreateDataModelContentAsync(Content.fromObject(image),nil)
image:Destroy()
--Assign this Content to Decal.ColorMapContent or ImageLabel.ImageContent.
return content
