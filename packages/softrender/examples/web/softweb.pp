{
    Shows the example scene in a web page, see index.html. Public domain.

      fpc -Pwasm32 -Twasip1 -O3 -CX -XX -Xs -Fu.. -osoftweb.wasm softweb.pp

    Then serve this folder, for example with python3 -m http.server, and open
    it in a browser. -XX leaves out what isn't used.
}
library softweb;

{$mode objfpc}{$H+}

uses
  softrender, softscene;

var
  Renderer : TSoftRenderer;
  Scene : TScene;

{ To be called first, and when the size changes }
procedure Resize(Width,Height : Integer);
begin
  Renderer.Free;
  Renderer:=TSoftRenderer.Create(Width,Height);
  if not Assigned(Scene) then
    Scene:=TScene.Create;
end;


{ Draws the scene and returns the address of the pixels: red, green, blue and alpha, one byte each,
  as a canvas expects them }
function Draw(Time : Double) : Pointer;
var
  P : PLongWord;
  I : Integer;
  C : LongWord;
begin
  Renderer.BeginFrame($8FB4D9);
  Scene.Draw(Renderer,Time);
  Renderer.EndFrame;
  P:=PLongWord(Renderer.Pixels);
  for I:=0 to Renderer.Width*Renderer.Height-1 do
    begin
      C:=P[I];
      P[I]:=LongWord($FF000000) or ((C and $FF) shl 16) or (C and $FF00) or ((C shr 16) and $FF);
    end;
  Result:=P;
end;


function Triangles : Integer;
begin
  Result:=Renderer.VisibleTriangles;
end;

exports
  Resize, Draw, Triangles;

end.
