{
    The scene of the softrender examples: some shapes that turn above a tiled
    floor. This file is in the public domain.
}
unit softscene;

{$mode objfpc}{$H+}

interface

uses
  matrix, softrender;

type
  TScene = class
  private
    FFloor,FBox,FSphere,FTorus : TSoftMesh;
    FTiles,FBricks : TSoftTexture;
  protected
    { the benchmark tests/bench/parm/render3d.pas overrides this }
    procedure DrawMesh(Renderer : TSoftRenderer;Mesh : TSoftMesh;const Model : Tmatrix4_single;
      const Material : TSoftMaterial);virtual;
  public
    constructor Create;
    destructor Destroy;override;
    { Between BeginFrame and EndFrame; Time in seconds }
    procedure Draw(Renderer : TSoftRenderer;Time : Double);
  end;

implementation

function Gray(Value : Integer) : LongWord;
begin
  Result:=Value*$10101;
end;


constructor TScene.Create;
var
  X,Y,V,Row : Integer;
begin
  FFloor:=TSoftMesh.CreatePlane(40,40,20,20);
  FBox:=TSoftMesh.CreateBox(1.5,1.5,1.5);
  FSphere:=TSoftMesh.CreateSphere(0.9,48,32);
  FTorus:=TSoftMesh.CreateTorus(1,0.4,64,32);
  FTiles:=TSoftTexture.Create(128,128);
  FBricks:=TSoftTexture.Create(128,128);
  for Y:=0 to 127 do
    for X:=0 to 127 do
      begin
        { something irregular }
        V:=((X*73+Y*151) xor (X*Y)) and 15;
        if ((X xor Y) and 64)=0 then
          FTiles[X,Y]:=Gray(200+V)
        else
          FTiles[X,Y]:=Gray(70+V);
        Row:=Y div 32;
        if (Y mod 32<3) or ((X+32*(Row and 1)) mod 64<3) then
          FBricks[X,Y]:=Gray(190+V)
        else
          FBricks[X,Y]:=LongWord(170+V) shl 16 or LongWord(75+V) shl 8 or LongWord(55+V);
      end;
  FTiles.Update;
  FBricks.Update;
end;


destructor TScene.Destroy;
begin
  FFloor.Free;
  FBox.Free;
  FSphere.Free;
  FTorus.Free;
  FTiles.Free;
  FBricks.Free;
  inherited Destroy;
end;


procedure TScene.DrawMesh(Renderer : TSoftRenderer;Mesh : TSoftMesh;const Model : Tmatrix4_single;
  const Material : TSoftMaterial);
begin
  Renderer.DrawMesh(Mesh,Model,Material);
end;


procedure TScene.Draw(Renderer : TSoftRenderer;Time : Double);
const
  Number = 8;
var
  I : Integer;
  Angle : Double;
  Place,Turn : Tmatrix4_single;
begin
  Renderer.View:=LookAt(Vec3(8*Sin(Time*0.2),3.2,8*Cos(Time*0.2)),Vec3(0,0.9,0),Vec3(0,1,0));
  DrawMesh(Renderer,FFloor,Translation(0,-0.5,0),Material(0.75,0.8,0.9,0,FTiles));
  for I:=0 to Number-1 do
    begin
      Angle:=2*Pi*I/Number;
      Place:=Translation(4*Sin(Angle),0.9+0.3*Sin(Time*2+I),4*Cos(Angle));
      Turn:=Place*RotationY(Time+I)*RotationX(Time*0.7);
      case I mod 3 of
        0:
          DrawMesh(Renderer,FBox,Turn,Material(1,1,1,0.2,FBricks));
        1:
          DrawMesh(Renderer,FSphere,Turn,Material(0.15+0.1*I,0.5,0.9-0.1*I,0.8));
        2:
          DrawMesh(Renderer,FTorus,Turn,Material(0.9,0.65,0.2,0.7));
      end;
    end;
  DrawMesh(Renderer,FTorus,Translation(0,1.2,0)*RotationX(Time)*RotationZ(Time*0.5)*Scaling(1.5,1.5,1.5),
    Material(0.9,0.9,0.9,0.6,FBricks));
end;

end.
