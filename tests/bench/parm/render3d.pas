{
  The software renderer of packages/softrender against the same one in C++
  (render3d.cpp).

  usage: render3d record FILE   writes the scene for render3d.cpp, so that both
                                draw exactly the same
         render3d WIDTH HEIGHT THREADS ROUNDS
                                prints a checksum of all pictures, the fastest time
                                per picture in ms, and how much of it is for the corners
}
program render3d;

{$mode objfpc}{$H+}

uses
  cthreads,
  {$ifdef linux}linux,{$endif} unixtype, SysUtils, Classes, matrix, softrender, softscene;

{$ifdef darwin}
const
  CLOCK_MONOTONIC = 6;

function clock_gettime(id : LongInt;t : ptimespec) : LongInt;cdecl;external 'c' name 'clock_gettime';
{$endif}

const
  Frames = 12;

type
  TBenchScene = class(TScene)
  private
    FFile : TFileStream;
    FMeshes : array of TSoftMesh;
    FTextures : array of TSoftTexture;
    FDraws : array of record
      Mesh : TSoftMesh;
      Model : Tmatrix4_single;
      Material : TSoftMaterial;
    end;
  protected
    procedure DrawMesh(Renderer : TSoftRenderer;Mesh : TSoftMesh;const Model : Tmatrix4_single;
      const Material : TSoftMaterial);override;
  public
    procedure RecordFrame(Renderer : TSoftRenderer;Time : Double);
  end;


procedure TBenchScene.DrawMesh(Renderer : TSoftRenderer;Mesh : TSoftMesh;const Model : Tmatrix4_single;
  const Material : TSoftMaterial);
begin
  if Assigned(FFile) then
    begin
      SetLength(FDraws,Length(FDraws)+1);
      FDraws[High(FDraws)].Mesh:=Mesh;
      FDraws[High(FDraws)].Model:=Model;
      FDraws[High(FDraws)].Material:=Material;
    end
  else
    inherited DrawMesh(Renderer,Mesh,Model,Material);
end;


procedure TBenchScene.RecordFrame(Renderer : TSoftRenderer;Time : Double);
var
  I,J,N : Integer;
  Found : Boolean;
begin
  FDraws:=nil;
  Draw(Renderer,Time);
  FFile.WriteBuffer(Renderer.View.data,64);
  FFile.WriteDWord(Length(FDraws));
  for I:=0 to High(FDraws) do
    with FDraws[I] do
      begin
        { a new mesh or texture follows its number }
        N:=0;
        while (N<Length(FMeshes)) and (FMeshes[N]<>Mesh) do
          Inc(N);
        Found:=N<Length(FMeshes);
        FFile.WriteDWord(N);
        if not Found then
          begin
            SetLength(FMeshes,N+1);
            FMeshes[N]:=Mesh;
            J:=Mesh.VertexCount*4;
            FFile.WriteDWord(Mesh.VertexCount);
            FFile.WriteDWord(Mesh.TriangleCount*3);
            FFile.WriteBuffer(Mesh.X[0],J);
            FFile.WriteBuffer(Mesh.Y[0],J);
            FFile.WriteBuffer(Mesh.Z[0],J);
            FFile.WriteBuffer(Mesh.NX[0],J);
            FFile.WriteBuffer(Mesh.NY[0],J);
            FFile.WriteBuffer(Mesh.NZ[0],J);
            FFile.WriteBuffer(Mesh.U[0],J);
            FFile.WriteBuffer(Mesh.V[0],J);
            for J:=0 to Mesh.TriangleCount*3-1 do
              FFile.WriteDWord(Mesh.Index(J));
          end;
        FFile.WriteBuffer(Model.data,64);
        FFile.WriteBuffer(Material.Red,16);
        if not Assigned(Material.Texture) then
          FFile.WriteDWord(DWord(-1))
        else
          begin
            N:=0;
            while (N<Length(FTextures)) and (FTextures[N]<>Material.Texture) do
              Inc(N);
            FFile.WriteDWord(N);
            if N=Length(FTextures) then
              begin
                SetLength(FTextures,N+1);
                FTextures[N]:=Material.Texture;
                FFile.WriteDWord(Material.Texture.Width);
                FFile.WriteDWord(Material.Texture.Height);
                for J:=0 to Material.Texture.Height-1 do
                  FFile.WriteBuffer(Material.Texture.ScanLine[J]^,Material.Texture.Width*4);
              end;
          end;
      end;
end;


{ nanoseconds }
function Clock : QWord;
var
  T : timespec;
begin
  clock_gettime(CLOCK_MONOTONIC,@T);
  Result:=QWord(T.tv_sec)*1000000000+QWord(T.tv_nsec);
end;

var
  Renderer : TSoftRenderer;
  Scene : TBenchScene;
  Round,Frame,I : Integer;
  Hash : LongWord;
  Start,Middle,Stop : QWord;
  Best,BestCorners : array[0..Frames-1] of QWord;
  Total,Corners : QWord;
  P : PLongWord;


begin
  Scene:=TBenchScene.Create;
  if ParamStr(1)='record' then
    begin
      Renderer:=TSoftRenderer.Create(64,64);
      Scene.FFile:=TFileStream.Create(ParamStr(2),fmCreate);
      Scene.FFile.WriteDWord(Frames);
      Scene.FFile.WriteBuffer(Renderer.Light.data,12);
      for Frame:=0 to Frames-1 do
        Scene.RecordFrame(Renderer,Frame*0.9);
      Scene.FFile.Free;
      Halt;
    end;
  Renderer:=TSoftRenderer.Create(StrToInt(ParamStr(1)),StrToInt(ParamStr(2)));
  Renderer.Threads:=StrToInt(ParamStr(3));
  Hash:=0;
  for Round:=0 to StrToInt(ParamStr(4))-1 do
    for Frame:=0 to Frames-1 do
      begin
        Start:=Clock;
        Renderer.BeginFrame($8FB4D9);
        Scene.Draw(Renderer,Frame*0.9);
        Middle:=Clock;
        Renderer.EndFrame;
        Stop:=Clock;
        if (Round=0) or (Stop-Start<Best[Frame]) then
          Best[Frame]:=Stop-Start;
        if (Round=0) or (Middle-Start<BestCorners[Frame]) then
          BestCorners[Frame]:=Middle-Start;
        if Round=0 then
          begin
            P:=Renderer.Pixels;
            for I:=0 to Renderer.Width*Renderer.Height-1 do
              Hash:=(Hash xor P[I])*16777619;
          end;
      end;
  Total:=0;
  Corners:=0;
  for Frame:=0 to Frames-1 do
    begin
      Inc(Total,Best[Frame]);
      Inc(Corners,BestCorners[Frame]);
    end;
  WriteLn(HexStr(Hash,8),' ',Total/Frames/1e6:0:3,' ',Corners/Frames/1e6:0:3);
  Renderer.Free;
  Scene.Free;
end.
