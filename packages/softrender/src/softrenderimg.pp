{
    This file is part of the Free Component Library.
    Copyright (c) 2027 by the PARMA developers

    Loads textures for softrender from image files and saves its pictures.

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

 **********************************************************************}
{$IFNDEF FPC_DOTTEDUNITS}
unit softrenderimg;
{$ENDIF FPC_DOTTEDUNITS}

{$mode objfpc}{$H+}

interface

{$IFDEF FPC_DOTTEDUNITS}
uses
  FpImage, System.SoftRender;
{$ELSE FPC_DOTTEDUNITS}
uses
  fpimage, softrender;
{$ENDIF FPC_DOTTEDUNITS}

{ The size of the image has to be a power of two in both directions }
function TextureFromImage(Image : TFPCustomImage) : TSoftTexture;
{ The units for the file formats have to be used by the program, such as fpreadpng and fpwritepng }
function LoadTexture(const FileName : String) : TSoftTexture;
procedure SavePicture(Renderer : TSoftRenderer;const FileName : String);

implementation

function TextureFromImage(Image : TFPCustomImage) : TSoftTexture;
var
  X,Y : Integer;
  C : TFPColor;
begin
  Result:=TSoftTexture.Create(Image.Width,Image.Height);
  for Y:=0 to Image.Height-1 do
    for X:=0 to Image.Width-1 do
      begin
        C:=Image.Colors[X,Y];
        Result[X,Y]:=LongWord(C.Red shr 8) shl 16 or LongWord(C.Green shr 8) shl 8 or LongWord(C.Blue shr 8);
      end;
  Result.Update;
end;


function LoadTexture(const FileName : String) : TSoftTexture;
var
  Image : TFPMemoryImage;
begin
  Image:=TFPMemoryImage.Create(0,0);
  try
    Image.LoadFromFile(FileName);
    Result:=TextureFromImage(Image);
  finally
    Image.Free;
  end;
end;


procedure SavePicture(Renderer : TSoftRenderer;const FileName : String);
var
  Image : TFPMemoryImage;
  X,Y : Integer;
  P : PLongWord;
  C : TFPColor;
begin
  Image:=TFPMemoryImage.Create(Renderer.Width,Renderer.Height);
  try
    P:=Renderer.Pixels;
    C.Alpha:=alphaOpaque;
    for Y:=0 to Renderer.Height-1 do
      for X:=0 to Renderer.Width-1 do
        begin
          C.Red:=((P^ shr 16) and $FF)*$101;
          C.Green:=((P^ shr 8) and $FF)*$101;
          C.Blue:=(P^ and $FF)*$101;
          Image.Colors[X,Y]:=C;
          Inc(P);
        end;
    Image.SaveToFile(FileName);
  finally
    Image.Free;
  end;
end;

end.
