--!strict
--!optimize 2
--[[
Draw antialiased ASCII text over an existing straight-alpha RGBA8 buffer.
pixels: caller-owned buffer containing exactly width*height*4 bytes.
text: ASCII text;control-character layout follows the documented ASCII rules.
width: canvas width in pixels.
height: canvas height in pixels.
fontSize: line height in pixels;character advance is fontSize/2.
red: integer red channel,0..255.
green: integer green channel,0..255.
blue: integer blue channel,0..255.
x: text origin in pixels from the canvas's left edge.
y: text origin in pixels from the canvas's top edge.
Returns nothing;mutates pixels in place using source-over blending.
Pixels outside the text remain unchanged;text clips to the canvas.
]]
local Draw=function(pixels:buffer,text:string,width:number,height:number,fontSize:number,red:number,green:number,blue:number,x:number,y:number):()
	--ASCII_ALLOCATION
	local scale:number=fontSize/64
	local advance:number=fontSize/2
	local column:number=0
	local line:number=0
	for index=1,#text do
		local code:number=string.byte(text,index)
		if code>=33 and code<=126 then
			local left:number=x+column*advance
			local top:number=y+line*fontSize
			local firstX:number=math.max(0,math.floor(left))
			local lastX:number=math.min(width-1,math.ceil(left+advance)-1)
			local firstY:number=math.max(0,math.floor(top))
			local lastY:number=math.min(height-1,math.ceil(top+fontSize)-1)
			local glyph:number=code*2048
			--Baked grayscale coverage plus bilinear sampling keeps edges antialiased.
			for y=firstY,lastY do
				local sourceY:number=math.clamp((y+0.5-top)/scale-0.5,0,63)
				local y0:number=math.floor(sourceY)
				local fy:number=sourceY-y0
				local row0:number=glyph+y0*32
				local row1:number=glyph+math.min(y0+1,63)*32
				for x=firstX,lastX do
					local sourceX:number=math.clamp((x+0.5-left)/scale-0.5,0,31)
					local x0:number=math.floor(sourceX)
					local x1:number=math.min(x0+1,31)
					local fx:number=sourceX-x0
					local upper:number=buffer.readu8(Font,row0+x0)*(1-fx)+buffer.readu8(Font,row0+x1)*fx
					local lower:number=buffer.readu8(Font,row1+x0)*(1-fx)+buffer.readu8(Font,row1+x1)*fx
					local alpha:number=math.round(upper*(1-fy)+lower*fy)
					if alpha>0 then
						--ASCII_BLEND_BEGIN
						local offset:number=(y*width+x)*4
						local oldAlpha:number=buffer.readu8(pixels,offset+3)
						local retained:number=oldAlpha*(1-alpha/255)
						local outputAlpha:number=alpha+retained
						buffer.writeu8(pixels,offset,math.round((red*alpha+buffer.readu8(pixels,offset)*retained)/outputAlpha))
						buffer.writeu8(pixels,offset+1,math.round((green*alpha+buffer.readu8(pixels,offset+1)*retained)/outputAlpha))
						buffer.writeu8(pixels,offset+2,math.round((blue*alpha+buffer.readu8(pixels,offset+2)*retained)/outputAlpha))
						buffer.writeu8(pixels,offset+3,math.round(outputAlpha))
						--ASCII_BLEND_END
					end
				end
			end
			column+=1
		elseif code==32 then
			column+=1
		elseif code==10 or code==11 or code==12 then
			column=0
			line+=1
		elseif code==13 then
			column=0
		elseif code==9 then
			column=(math.floor(column/4)+1)*4
		elseif code==8 then
			column=math.max(0,column-1)
		end
	end
end


--GENERATED_RASTERIZERS

--[[
Measure the logical text layout,including whitespace,without allocating an image.
text: ASCII text with the same control-character layout rules as drawing.
fontSize: line height in pixels;character advance is fontSize/2.
Returns width,height in pixels;these are layout bounds,not tight ink bounds.
Empty text returns 0,0.
]]
local Measure=function(text:string,fontSize:number):(number,number)
	local column:number=0
	local maximum:number=0
	local lines:number=if #text==0 then 0 else 1
	for index=1,#text do
		local code:number=string.byte(text,index)
		if code>=32 and code<=126 then
			column+=1
		elseif code==10 or code==11 or code==12 then
			column=0
			lines+=1
		elseif code==13 then
			column=0
		elseif code==9 then
			column=(math.floor(column/4)+1)*4
		elseif code==8 then
			column=math.max(0,column-1)
		end
		maximum=math.max(maximum,column)
	end
	return maximum*fontSize/2,lines*fontSize
end

export type Rasterize=typeof(Rasterize)
export type RasterizeOpaque=typeof(RasterizeOpaque)
export type Measure=typeof(Measure)
export type Draw=typeof(Draw)

return {
--Fresh transparent RGBA buffer;all arguments are required.
[1]=Rasterize;
--Fresh opaque RGBA buffer;requires explicit background RGB bytes.
[2]=RasterizeOpaque;
--Text and line height -> numeric width,height.
[3]=Measure;
--Existing RGBA buffer,text,width,height,line height,RGB bytes,x,y;source-over blend.
[4]=Draw;
}
