{
    This file is part of the Free Component Library.
    Copyright (c) 2027 by the PARMA developers

    A 3D renderer that draws with the processor only.

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

 **********************************************************************}
{
  Draws triangle meshes with a depth buffer, perspective correct textures
  (bilinear, mipmapped) and a directional light into an array of pixels:

    R:=TSoftRenderer.Create(640,480);
    R.Threads:=4;                      // on Unix the program needs cthreads
    R.View:=LookAt(Vec3(0,2,5),Vec3(0,0,0),Vec3(0,1,0));
    R.BeginFrame($203040);
    R.DrawMesh(Mesh,RotationY(0.5),Material);
    R.EndFrame;                        // R.Pixels is the finished picture

  TRenderer3D is what programs need to draw, whatever draws it: besides this unit
  there are renderers for graphics chips with the same methods.

  Conventions: right handed coordinates, the camera looks along -Z, angles are
  in radians, a matrix is multiplied with a column vector (matrix unit), and the
  front of a triangle is the side from which its corners run anticlockwise.
  Pixels are $00RRGGBB, from top to bottom without gaps between the lines.

  How it works: DrawMesh transforms and lights the corners and sorts the
  triangles into horizontal bands of the picture. EndFrame then draws the bands,
  each by one thread, so the picture doesn't depend on the number of threads.
  Inside a band every line of a triangle is drawn in pieces of up to ChunkSize
  pixels, with one simple loop per step of the calculation. The compiler can
  vectorise these loops.
}
{$IFNDEF FPC_DOTTEDUNITS}
unit softrender;
{$ENDIF FPC_DOTTEDUNITS}

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$inline on}
{$pointermath on}
{$R-}{$Q-}

interface

{$IFDEF FPC_DOTTEDUNITS}
uses
  System.SysUtils, System.Classes, System.Matrix;
{$ELSE FPC_DOTTEDUNITS}
uses
  SysUtils, Classes, matrix;
{$ENDIF FPC_DOTTEDUNITS}

const
  ChunkSize = 32;
  BandHeight = 32;
  MaxTextureSize = 8192;

type
  ESoftRender = class(Exception);

  TSingleArray = array of Single;
  TPixelArray = array of LongWord;

  { An image with its mipmaps. Width and height are powers of two. }
  TSoftTexture = class
  private
    FWidth,FHeight,FLevels : Integer;
    FData : array of TPixelArray;
    FVersion : QWord;
    function GetLevelPixels(Level : Integer) : PLongWord;
    function GetPixel(X,Y : Integer) : LongWord;
    function GetScanLine(Y : Integer) : PLongWord;
    procedure SetPixel(X,Y : Integer;AValue : LongWord);
  public
    constructor Create(AWidth,AHeight : Integer);
    { Calculates the smaller versions; to be called after the pixels were changed }
    procedure Update;
    property Width : Integer read FWidth;
    property Height : Integer read FHeight;
    property Pixels[X,Y : Integer] : LongWord read GetPixel write SetPixel;default;
    property ScanLine[Y : Integer] : PLongWord read GetScanLine;
    { 0 is the texture itself, every other level has half the size of the one before, but at least 1 }
    property LevelCount : Integer read FLevels;
    property LevelPixels[Level : Integer] : PLongWord read GetLevelPixels;
    { Changes with every Update; no other texture or mesh ever has the same one }
    property Version : QWord read FVersion;
  end;

  TSoftMesh = class
  private
    FVertexCount,FIndexCount : Integer;
    FX,FY,FZ,FNX,FNY,FNZ,FU,FV : TSingleArray;
    FIndices : array of LongInt;
    { 0: changed since it was asked for }
    FVersion : QWord;
    function GetVersion : QWord;
    function GetIndices : PLongInt;
    function GetTriangleCount : Integer;
    { Triangles between (AColumns+1)*(ARows+1) corners added before, starting with First }
    procedure AddGrid(First,AColumns,ARows : Integer);
  public
    { Returns the number of the new corner }
    function AddVertex(const Position,Normal : Tvector3_single;U,V : Single) : Integer;
    procedure AddTriangle(A,B,C : Integer);
    { Replaces all normals by the average of the surrounding triangles }
    procedure CalculateNormals;
    procedure Clear;
    class function CreateBox(Width,Height,Depth : Single) : TSoftMesh;
    class function CreateSphere(Radius : Single;Segments,Rings : Integer) : TSoftMesh;
    class function CreateTorus(Radius,TubeRadius : Single;Segments,Sides : Integer) : TSoftMesh;
    { In the XZ plane, facing up. The texture is repeated Tiles times }
    class function CreatePlane(Width,Depth : Single;Divisions : Integer;Tiles : Single) : TSoftMesh;
    property VertexCount : Integer read FVertexCount;
    property TriangleCount : Integer read GetTriangleCount;
    { For reading, for example to export a mesh }
    property X : TSingleArray read FX;
    property Y : TSingleArray read FY;
    property Z : TSingleArray read FZ;
    property NX : TSingleArray read FNX;
    property NY : TSingleArray read FNY;
    property NZ : TSingleArray read FNZ;
    property U : TSingleArray read FU;
    property V : TSingleArray read FV;
    function Index(Nr : Integer) : Integer;
    { Three for each triangle }
    property Indices : PLongInt read GetIndices;
    { X,Y,Z,NX,NY,NZ,U,V of one corner after the other }
    procedure CopyVertices(Dest : PSingle);
    { Changes with the mesh; no other mesh or texture ever has the same one }
    property Version : QWord read GetVersion;
  end;

  TSoftMaterial = record
    { 0..1 }
    Red,Green,Blue : Single;
    { Brightness of the highlights, 0..1 }
    Specular : Single;
    { Multiplied with the colour; may be nil }
    Texture : TSoftTexture;
    { Also draw the back of the triangles }
    TwoSided : Boolean;
  end;

  { One of many copies of a mesh, in the form that graphics chips read }
  PRenderInstance = ^TRenderInstance;
  TRenderInstance = packed record
    { column after column: the matrix unit has it row after row, see SetModel }
    Model : array[0..15] of Single;
    Red,Green,Blue,Specular : Single;
    procedure SetModel(const AModel : Tmatrix4_single);inline;
  end;

  { What all renderers have in common. Create draws into memory, CreateWindow into a window }
  TRenderer3D = class
  private
    FInstances : array of Pointer;
    FView : Tmatrix4_single;
    FFieldOfView,FNearPlane,FAmbient : Single;
    FLight : Tvector3_single;
    procedure SetFieldOfView(AValue : Single);
    procedure SetNearPlane(AValue : Single);
    procedure SetLight(const AValue : Tvector3_single);
  protected
    FWidth,FHeight : Integer;
    FInFrame : Boolean;
    { For BeginFrame: gives back what the AllocInstances of this class returned }
    procedure FreeInstances;
    procedure NeedFrame;
    function GetPixels : PLongWord;virtual;abstract;
  public
    constructor Create(AWidth,AHeight : Integer);virtual;
    { Not every renderer can do this }
    constructor CreateWindow(const Title : String;AWidth,AHeight : Integer);virtual;
    destructor Destroy;override;
    procedure BeginFrame(Background : LongWord);virtual;abstract;
    { The mesh can be changed or freed afterwards, the texture only after EndFrame }
    procedure DrawMesh(Mesh : TSoftMesh;const Model : Tmatrix4_single;const Material : TSoftMaterial);virtual;abstract;
    { Memory for DrawInstances, to be used until EndFrame. It has to be written, not read:
      it can be memory of the graphics chip. Several threads can fill it together. }
    function AllocInstances(Count : Integer) : PRenderInstance;virtual;
    { Draws the mesh Count times. Instances comes from AllocInstances, and must not be
      changed between this and EndFrame. Either all or none of the matrices mirror the mesh. }
    procedure DrawInstances(Mesh : TSoftMesh;Instances : PRenderInstance;Count : Integer;
      Texture : TSoftTexture = nil;TwoSided : Boolean = False);virtual;
    { Shows the picture if there is a window }
    procedure EndFrame;virtual;abstract;
    { To be called regularly if there is a window. False: it was closed }
    function HandleEvents : Boolean;virtual;
    { The size can change in HandleEvents }
    property Width : Integer read FWidth;
    property Height : Integer read FHeight;
    { The finished picture, after EndFrame. Can be slow with a graphics chip, and impossible with a window }
    property Pixels : PLongWord read GetPixels;
    { From the world to the camera, see LookAt }
    property View : Tmatrix4_single read FView write FView;
    { Vertical, in radians }
    property FieldOfView : Single read FFieldOfView write SetFieldOfView;
    { Everything closer to the camera than this is cut off }
    property NearPlane : Single read FNearPlane write SetNearPlane;
    { Direction towards the light, in the world }
    property Light : Tvector3_single read FLight write SetLight;
    { Light on the sides that are turned away, 0..1 }
    property Ambient : Single read FAmbient write FAmbient;
  end;
  TRenderer3DClass = class of TRenderer3D;

  TSoftRenderer = class(TRenderer3D)
  private type
    { value at the middle of the top left pixel and change per pixel }
    TGradient = record
      C,DX,DY : Double;
    end;
    { 1/w; the others are divided by w }
    TAttribute = (atZ,atU,atV,atR,atG,atB,atS);
    TCorner = record
      { X and Y: position in the picture }
      X,Y : Double;
      A : array[TAttribute] of Double;
    end;
    { before the perspective division }
    TViewCorner = record
      X,Y,W : Single;
      A : array[atU..atS] of Single;
    end;
    PTriangle = ^TTriangle;
    TTriangle = record
      { from top to bottom }
      X0,Y0,X1,Y1,X2,Y2 : Double;
      SlopeLong,SlopeTop,SlopeBottom : Double;
      { the edge from the top to the bottom corner is on the left }
      LongLeft : Boolean;
      ZMin : Single;
      G : array[TAttribute] of TGradient;
      Texture : TSoftTexture;
    end;
    TBand = record
      Count : Integer;
      Items : array of LongInt;
    end;
    TWorker = class(TThread)
    private
      FOwner : TSoftRenderer;
      FStart,FDone : PRTLEvent;
      FError : String;
    protected
      procedure Execute;override;
    public
      constructor Create(AOwner : TSoftRenderer);
      destructor Destroy;override;
    end;
  private
    FPixels : TPixelArray;
    FDepth : TSingleArray;
    FBackground : LongWord;
    FTriangles : array of TTriangle;
    FTriangleCount : Integer;
    FBands : array of TBand;
    FNextBand : LongInt;
    FWorkers : array of TWorker;
    { transformed corners }
    FVX,FVY,FVW,FNX,FNY,FNZ,FSX,FSY,FIW,FR,FG,FB,FS,FT1,FT2 : TSingleArray;
    function GetThreads : Integer;
    procedure SetThreads(AValue : Integer);
    procedure NeedVertices(Count : Integer);
    procedure AddTriangle(const P0,P1,P2 : TCorner;FrontSign : Integer;Texture : TSoftTexture);
    procedure RenderBands;
    procedure RenderBand(Nr : Integer);
    class function ValueAt(constref G : TGradient;X,Y : Double) : Double;static;inline;
    procedure DrawTriangle(const T : TTriangle;Top,Bottom : Integer);
  protected
    function GetPixels : PLongWord;override;
  public
    constructor Create(AWidth,AHeight : Integer);override;
    destructor Destroy;override;
    procedure BeginFrame(Background : LongWord);override;
    procedure DrawMesh(Mesh : TSoftMesh;const Model : Tmatrix4_single;const Material : TSoftMaterial);override;
    procedure EndFrame;override;
    { Number of threads that draw, including the one that calls EndFrame }
    property Threads : Integer read GetThreads write SetThreads;
    { Triangles that were drawn in the last frame, without invisible ones }
    property VisibleTriangles : Integer read FTriangleCount;
  end;

function Vec3(X,Y,Z : Single) : Tvector3_single;
function Translation(X,Y,Z : Single) : Tmatrix4_single;
function Scaling(X,Y,Z : Single) : Tmatrix4_single;
function RotationX(Angle : Single) : Tmatrix4_single;
function RotationY(Angle : Single) : Tmatrix4_single;
function RotationZ(Angle : Single) : Tmatrix4_single;
function LookAt(const Eye,Target,Up : Tvector3_single) : Tmatrix4_single;
function Material(Red,Green,Blue : Single;Specular : Single = 0;Texture : TSoftTexture = nil) : TSoftMaterial;

implementation

const
  { Adding this to a number moves its integer part to the lowest bits }
  MagicSingle : Single = 12582912.0;
  { bits of the position between two texels }
  FractionBits = 7;
  FractionOne = 1 shl FractionBits;
  LightMask = 511;

{ ---------------------------------------------------------------------
  Matrices
  ---------------------------------------------------------------------}

function Vec3(X,Y,Z : Single) : Tvector3_single;
begin
  Result.init(X,Y,Z);
end;


function Translation(X,Y,Z : Single) : Tmatrix4_single;
begin
  Result.init_identity;
  Result.data[0,3]:=X;
  Result.data[1,3]:=Y;
  Result.data[2,3]:=Z;
end;


function Scaling(X,Y,Z : Single) : Tmatrix4_single;
begin
  Result.init_identity;
  Result.data[0,0]:=X;
  Result.data[1,1]:=Y;
  Result.data[2,2]:=Z;
end;


{ Turns axis A towards axis B }
function Rotation(A,B : Integer;Angle : Single) : Tmatrix4_single;
var
  S,C : Single;
begin
  S:=Sin(Angle);
  C:=Cos(Angle);
  Result.init_identity;
  Result.data[A,A]:=C;
  Result.data[B,B]:=C;
  Result.data[A,B]:=-S;
  Result.data[B,A]:=S;
end;


function RotationX(Angle : Single) : Tmatrix4_single;
begin
  Result:=Rotation(1,2,Angle);
end;


function RotationY(Angle : Single) : Tmatrix4_single;
begin
  Result:=Rotation(2,0,Angle);
end;


function RotationZ(Angle : Single) : Tmatrix4_single;
begin
  Result:=Rotation(0,1,Angle);
end;


function Normalized(const V : Tvector3_single) : Tvector3_single;
var
  L : Single;
begin
  L:=V.length;
  if L=0 then
    raise ESoftRender.Create('A direction must not be zero');
  Result:=V/L;
end;


function LookAt(const Eye,Target,Up : Tvector3_single) : Tmatrix4_single;
var
  Axis : array[0..2] of Tvector3_single;
  I,J : Integer;
begin
  Axis[2]:=Normalized(Eye-Target);
  Axis[0]:=Normalized(Up >< Axis[2]);
  Axis[1]:=Axis[2] >< Axis[0];
  Result.init_identity;
  for I:=0 to 2 do
    begin
      for J:=0 to 2 do
        Result.data[I,J]:=Axis[I].data[J];
      Result.data[I,3]:=-(Axis[I] ** Eye);
    end;
end;


function Material(Red,Green,Blue : Single;Specular : Single;Texture : TSoftTexture) : TSoftMaterial;
begin
  Result.Red:=Red;
  Result.Green:=Green;
  Result.Blue:=Blue;
  Result.Specular:=Specular;
  Result.Texture:=Texture;
  Result.TwoSided:=False;
end;

{ ---------------------------------------------------------------------
  TSoftTexture
  ---------------------------------------------------------------------}

var
  LastVersion : {$ifdef cpu64}Int64{$else}LongInt{$endif} = 0;

function NewVersion : QWord;
begin
  {$ifdef cpu64}
  Result:=InterlockedIncrement64(LastVersion);
  {$else}
  Result:=LongWord(InterlockedIncrement(LastVersion));
  {$endif}
end;


constructor TSoftTexture.Create(AWidth,AHeight : Integer);
var
  I : Integer;
begin
  inherited Create;
  if (AWidth<1) or (AHeight<1) or (AWidth>MaxTextureSize) or (AHeight>MaxTextureSize) or
     (AWidth and (AWidth-1)<>0) or (AHeight and (AHeight-1)<>0) then
    raise ESoftRender.CreateFmt('The size of a texture must be a power of two up to %d, not %dx%d',
      [MaxTextureSize,AWidth,AHeight]);
  FWidth:=AWidth;
  FHeight:=AHeight;
  FLevels:=1;
  while (AWidth shr FLevels>0) or (AHeight shr FLevels>0) do
    Inc(FLevels);
  SetLength(FData,FLevels);
  for I:=0 to FLevels-1 do
    begin
      SetLength(FData[I],AWidth*AHeight);
      if AWidth>1 then
        AWidth:=AWidth div 2;
      if AHeight>1 then
        AHeight:=AHeight div 2;
    end;
  FVersion:=NewVersion;
end;


function TSoftTexture.GetLevelPixels(Level : Integer) : PLongWord;
begin
  if (Level<0) or (Level>=FLevels) then
    raise ESoftRender.CreateFmt('The texture has no level %d',[Level]);
  Result:=@FData[Level][0];
end;


function TSoftTexture.GetPixel(X,Y : Integer) : LongWord;
begin
  Result:=ScanLine[Y][X and (FWidth-1)];
end;


procedure TSoftTexture.SetPixel(X,Y : Integer;AValue : LongWord);
begin
  ScanLine[Y][X and (FWidth-1)]:=AValue;
end;


function TSoftTexture.GetScanLine(Y : Integer) : PLongWord;
begin
  Result:=@FData[0][(Y and (FHeight-1))*FWidth];
end;


procedure TSoftTexture.Update;
var
  L,X,Y,W,H,SX,SY : Integer;
  P0,P1,D : PLongWord;
  A,B,C,E,RB,G : LongWord;
begin
  W:=FWidth;
  H:=FHeight;
  for L:=1 to FLevels-1 do
    begin
      { distance of the second pixel }
      SX:=Ord(W>1);
      SY:=Ord(H>1);
      D:=@FData[L][0];
      for Y:=0 to (H shr SY)-1 do
        begin
          P0:=@FData[L-1][(Y shl SY)*W];
          P1:=P0+SY*W;
          for X:=0 to (W shr SX)-1 do
            begin
              A:=P0[X shl SX];
              B:=P0[X shl SX+SX];
              C:=P1[X shl SX];
              E:=P1[X shl SX+SX];
              RB:=(A and $FF00FF)+(B and $FF00FF)+(C and $FF00FF)+(E and $FF00FF)+$20002;
              G:=(A and $FF00)+(B and $FF00)+(C and $FF00)+(E and $FF00)+$200;
              D^:=((RB shr 2) and $FF00FF) or ((G shr 2) and $FF00);
              Inc(D);
            end;
        end;
      W:=W shr SX;
      H:=H shr SY;
    end;
  FVersion:=NewVersion;
end;

{ ---------------------------------------------------------------------
  TSoftMesh
  ---------------------------------------------------------------------}

function TSoftMesh.GetTriangleCount : Integer;
begin
  Result:=FIndexCount div 3;
end;


function TSoftMesh.GetIndices : PLongInt;
begin
  Result:=PLongInt(FIndices);
end;


function TSoftMesh.GetVersion : QWord;
begin
  if FVersion=0 then
    FVersion:=NewVersion;
  Result:=FVersion;
end;


procedure TSoftMesh.CopyVertices(Dest : PSingle);
var
  I : Integer;
begin
  for I:=0 to FVertexCount-1 do
    begin
      Dest[0]:=FX[I];
      Dest[1]:=FY[I];
      Dest[2]:=FZ[I];
      Dest[3]:=FNX[I];
      Dest[4]:=FNY[I];
      Dest[5]:=FNZ[I];
      Dest[6]:=FU[I];
      Dest[7]:=FV[I];
      Inc(Dest,8);
    end;
end;


function TSoftMesh.Index(Nr : Integer) : Integer;
begin
  if (Nr<0) or (Nr>=FIndexCount) then
    raise ESoftRender.CreateFmt('There is no index %d',[Nr]);
  Result:=FIndices[Nr];
end;


function TSoftMesh.AddVertex(const Position,Normal : Tvector3_single;U,V : Single) : Integer;
var
  N : Integer;
begin
  Result:=FVertexCount;
  if Result=Length(FX) then
    begin
      N:=Result*2+32;
      SetLength(FX,N);
      SetLength(FY,N);
      SetLength(FZ,N);
      SetLength(FNX,N);
      SetLength(FNY,N);
      SetLength(FNZ,N);
      SetLength(FU,N);
      SetLength(FV,N);
    end;
  FX[Result]:=Position.data[0];
  FY[Result]:=Position.data[1];
  FZ[Result]:=Position.data[2];
  FNX[Result]:=Normal.data[0];
  FNY[Result]:=Normal.data[1];
  FNZ[Result]:=Normal.data[2];
  FU[Result]:=U;
  FV[Result]:=V;
  Inc(FVertexCount);
  FVersion:=0;
end;


procedure TSoftMesh.AddTriangle(A,B,C : Integer);
begin
  if (A<0) or (B<0) or (C<0) or (A>=FVertexCount) or (B>=FVertexCount) or (C>=FVertexCount) then
    raise ESoftRender.CreateFmt('Triangle %d,%d,%d uses a corner that does not exist',[A,B,C]);
  if FIndexCount+3>Length(FIndices) then
    SetLength(FIndices,FIndexCount*2+48);
  FIndices[FIndexCount]:=A;
  FIndices[FIndexCount+1]:=B;
  FIndices[FIndexCount+2]:=C;
  Inc(FIndexCount,3);
  FVersion:=0;
end;


procedure TSoftMesh.AddGrid(First,AColumns,ARows : Integer);
var
  I,J,P : Integer;
begin
  for J:=0 to ARows-1 do
    for I:=0 to AColumns-1 do
      begin
        P:=First+J*(AColumns+1)+I;
        AddTriangle(P,P+AColumns+1,P+1);
        AddTriangle(P+1,P+AColumns+1,P+AColumns+2);
      end;
end;


procedure TSoftMesh.Clear;
begin
  FVertexCount:=0;
  FIndexCount:=0;
  FVersion:=0;
end;


procedure TSoftMesh.CalculateNormals;
var
  I,J,P : Integer;
  A,B,N : Tvector3_single;
  L : Single;
begin
  FVersion:=0;
  for I:=0 to FVertexCount-1 do
    begin
      FNX[I]:=0;
      FNY[I]:=0;
      FNZ[I]:=0;
    end;
  for I:=0 to TriangleCount-1 do
    begin
      P:=FIndices[I*3];
      J:=FIndices[I*3+1];
      A:=Vec3(FX[J]-FX[P],FY[J]-FY[P],FZ[J]-FZ[P]);
      J:=FIndices[I*3+2];
      B:=Vec3(FX[J]-FX[P],FY[J]-FY[P],FZ[J]-FZ[P]);
      { its length is proportional to the area }
      N:=A >< B;
      for J:=0 to 2 do
        begin
          P:=FIndices[I*3+J];
          FNX[P]:=FNX[P]+N.data[0];
          FNY[P]:=FNY[P]+N.data[1];
          FNZ[P]:=FNZ[P]+N.data[2];
        end;
    end;
  for I:=0 to FVertexCount-1 do
    begin
      L:=Vec3(FNX[I],FNY[I],FNZ[I]).length;
      if L>0 then
        begin
          FNX[I]:=FNX[I]/L;
          FNY[I]:=FNY[I]/L;
          FNZ[I]:=FNZ[I]/L;
        end;
    end;
end;


class function TSoftMesh.CreateBox(Width,Height,Depth : Single) : TSoftMesh;
var
  Size,N,A,B : Tvector3_single;
  Axis,Side,I,First : Integer;
  P : Tvector3_single;
begin
  Result:=TSoftMesh.Create;
  Size:=Vec3(Width/2,Height/2,Depth/2);
  for Axis:=0 to 2 do
    for Side:=0 to 1 do
      begin
        { A points to the right and B up on the side that is seen from outside }
        N:=Vec3(0,0,0);
        N.data[Axis]:=1-2*Side;
        B:=Vec3(0,0,0);
        if Axis=1 then
          B.data[2]:=-N.data[1]
        else
          B.data[1]:=1;
        A:=B >< N;
        First:=Result.VertexCount;
        for I:=0 to 3 do
          begin
            P:=(N+A*Single((I and 1)*2-1)+B*Single(1-(I and 2)))*Size;
            Result.AddVertex(P,N,I and 1,I shr 1);
          end;
        Result.AddGrid(First,1,1);
      end;
end;


class function TSoftMesh.CreateSphere(Radius : Single;Segments,Rings : Integer) : TSoftMesh;
var
  I,J : Integer;
  A,B : Double;
  N : Tvector3_single;
begin
  if (Segments<3) or (Rings<2) then
    raise ESoftRender.Create('A sphere needs at least 3 segments and 2 rings');
  Result:=TSoftMesh.Create;
  for J:=0 to Rings do
    for I:=0 to Segments do
      begin
        A:=2*Pi*I/Segments;
        B:=Pi*J/Rings;
        N:=Vec3(Sin(A)*Sin(B),Cos(B),Cos(A)*Sin(B));
        Result.AddVertex(N*Radius,N,I/Segments,J/Rings);
      end;
  Result.AddGrid(0,Segments,Rings);
end;


class function TSoftMesh.CreateTorus(Radius,TubeRadius : Single;Segments,Sides : Integer) : TSoftMesh;
var
  I,J : Integer;
  A,B : Double;
  N : Tvector3_single;
begin
  if (Segments<3) or (Sides<3) then
    raise ESoftRender.Create('A torus needs at least 3 segments and 3 sides');
  Result:=TSoftMesh.Create;
  for J:=0 to Sides do
    for I:=0 to Segments do
      begin
        A:=2*Pi*I/Segments;
        B:=-2*Pi*J/Sides;
        N:=Vec3(Sin(A)*Cos(B),Sin(B),Cos(A)*Cos(B));
        Result.AddVertex(Vec3(Sin(A)*Radius,0,Cos(A)*Radius)+N*TubeRadius,N,I/Segments*4,J/Sides);
      end;
  Result.AddGrid(0,Segments,Sides);
end;


class function TSoftMesh.CreatePlane(Width,Depth : Single;Divisions : Integer;Tiles : Single) : TSoftMesh;
var
  I,J : Integer;
begin
  if Divisions<1 then
    raise ESoftRender.Create('A plane needs at least 1 division');
  Result:=TSoftMesh.Create;
  for J:=0 to Divisions do
    for I:=0 to Divisions do
      Result.AddVertex(Vec3(Width*(I/Divisions-0.5),0,Depth*(J/Divisions-0.5)),Vec3(0,1,0),
        Tiles*I/Divisions,Tiles*J/Divisions);
  Result.AddGrid(0,Divisions,Divisions);
end;

{ ---------------------------------------------------------------------
  Corners. Simple loops over arrays, so that they can be vectorised
  ---------------------------------------------------------------------}

{ D:=X*A+Y*B+Z*C+E }
procedure Transform(D,X,Y,Z : PSingle;A,B,C,E : Single;Count : Integer);
var
  I : Integer;
begin
  for I:=0 to Count-1 do
    D[I]:=X[I]*A+Y[I]*B+Z[I]*C+E;
end;


procedure Normalize(X,Y,Z,T : PSingle;Count : Integer);
const
  One : Single = 1;
  Tiny : Single = 1e-30;
var
  I : Integer;
begin
  for I:=0 to Count-1 do
    T[I]:=One/Sqrt(X[I]*X[I]+Y[I]*Y[I]+Z[I]*Z[I]+Tiny);
  for I:=0 to Count-1 do
    X[I]:=X[I]*T[I];
  for I:=0 to Count-1 do
    Y[I]:=Y[I]*T[I];
  for I:=0 to Count-1 do
    Z[I]:=Z[I]*T[I];
end;


{ 1/w and the position in the picture. Corners behind the near plane are replaced later. }
procedure Project(SX,SY,IW,X,Y,W : PSingle;Near,Scale,CenterX,CenterY : Single;Count : Integer);
const
  One : Single = 1;
var
  I : Integer;
  H : Single;
begin
  for I:=0 to Count-1 do
    begin
      H:=W[I];
      if H<Near then
        H:=Near;
      IW[I]:=One/H;
    end;
  for I:=0 to Count-1 do
    SX[I]:=X[I]*IW[I]*Scale+CenterX;
  for I:=0 to Count-1 do
    SY[I]:=CenterY-Y[I]*IW[I]*Scale;
end;


{ T1: share of the light that arrives, S: brightness of the highlight }
procedure Shade(NX,NY,NZ,VX,VY,VW,T1,T2,S : PSingle;LX,LY,LZ,Specular : Single;Count : Integer);
const
  Zero : Single = 0;
  One : Single = 1;
  Eight : Single = 8;
  { smaller bases would only produce denormal numbers }
  Base : Single = 0.1;
var
  I : Integer;
  H : Single;
begin
  for I:=0 to Count-1 do
    begin
      H:=NX[I]*LX+NY[I]*LY+NZ[I]*LZ;
      if H<Zero then
        H:=Zero;
      T1[I]:=H;
    end;
  if Specular<=0 then
    begin
      for I:=0 to Count-1 do
        S[I]:=Zero;
      exit;
    end;
  { the normal times the sum of the directions to the light and to the camera, which
    is at 0,0,0: VX,VY,-VW is the position }
  for I:=0 to Count-1 do
    T2[I]:=One/Sqrt(VX[I]*VX[I]+VY[I]*VY[I]+VW[I]*VW[I]+Base);
  for I:=0 to Count-1 do
    S[I]:=(NX[I]*(LX-VX[I]*T2[I])+NY[I]*(LY-VY[I]*T2[I])+NZ[I]*(LZ+VW[I]*T2[I]))/
      Sqrt((LX-VX[I]*T2[I])*(LX-VX[I]*T2[I])+(LY-VY[I]*T2[I])*(LY-VY[I]*T2[I])+
           (LZ+VW[I]*T2[I])*(LZ+VW[I]*T2[I])+Base*Base*Base);
  for I:=0 to Count-1 do
    begin
      H:=S[I];
      if H<Base then
        H:=Base;
      H:=H*H;
      H:=H*H;
      H:=H*H;
      H:=H*H;
      S[I]:=H*H;
    end;
  { no highlights on the side that is turned away }
  for I:=0 to Count-1 do
    begin
      H:=T1[I]*Eight;
      if H>One then
        H:=One;
      S[I]:=S[I]*H*Specular;
    end;
end;


procedure Illuminate(D,T : PSingle;Ambient,Factor,Limit : Single;Count : Integer);
var
  I : Integer;
  H : Single;
begin
  for I:=0 to Count-1 do
    begin
      H:=(T[I]+Ambient)*Factor;
      if H>Limit then
        H:=Limit;
      D[I]:=H;
    end;
end;

{ ---------------------------------------------------------------------
  Pixels
  ---------------------------------------------------------------------}

type
  TSingleChunk = array[0..ChunkSize-1] of Single;
  TIntChunk = array[0..ChunkSize-1] of LongInt;
  TColorChunk = record
    { position in the texture, with FractionBits bits after the point }
    U,V : TIntChunk;
    { light: 256 is the full brightness of the texture, highlight: 0..255 }
    R,G,B,S : TIntChunk;
    Mask : TIntChunk;
  end;

{ How the loops are written matters for their speed, because most pieces of lines
  are short:
  - Loops that touch only the arrays of a chunk calculate Padded pixels, a multiple
    of 8, so no pixels are left for the slower loop after the vectorised one. Only
    Count pixels of the picture may be touched, the next ones can belong to another
    thread.
  - A variable that is set in a loop may be needed after it, so its last value has
    to be calculated separately. Inline functions and repeated expressions avoid that. }

function AtLeast(V,Min : Single) : Single;inline;
begin
  Result:=V;
  if Result<Min then
    Result:=Min;
end;


function Min255(V : LongInt) : LongInt;inline;
begin
  Result:=V;
  if Result>255 then
    Result:=255;
end;


function Larger(A,B : LongInt) : LongInt;inline;
begin
  Result:=B;
  if A>B then
    Result:=A;
end;


{ all bits set if A is larger }
function LargerMask(A,B : LongInt) : LongInt;inline;
begin
  Result:=0;
  if A>B then
    Result:=-1;
end;


{ Tests and replaces the depths; returns 0 if the chunk is completely hidden.
  W is 1/depth, the distance. ZMin prevents divisions by zero for the padding.
  Depths are never negative, and then the bits of
  floating point numbers have the same order as the numbers. }
function DepthChunk(Depth : PLongInt;out W : TSingleChunk;out Mask : TIntChunk;Z,DZ,ZMin : Single;
  Count,Padded : Integer) : LongInt;inline;
const
  One : Single = 1;
var
  I,Any : LongInt;
  ZS : TSingleChunk;
  ZBits : TIntChunk absolute ZS;
begin
  for I:=0 to Padded-1 do
    ZS[I]:=AtLeast(Z+DZ*I,ZMin);
  Any:=0;
  for I:=0 to Count-1 do
    begin
      Mask[I]:=LargerMask(ZBits[I],Depth[I]);
      Any:=Any or LargerMask(ZBits[I],Depth[I]);
    end;
  if Any<>0 then
    begin
      for I:=0 to Count-1 do
        Depth[I]:=Larger(ZBits[I],Depth[I]);
      for I:=0 to Padded-1 do
        W[I]:=One/ZS[I];
    end;
  Result:=Any;
end;


{ Positions in the texture. Only the part after the point counts, because
  textures are repeated }
procedure TextureChunk(out D : TIntChunk;const W : TSingleChunk;A,DA,Size : Single;Padded : Integer);inline;
var
  I : LongInt;
  Magic : Single;
  F : TSingleChunk absolute D;
begin
  Magic:=MagicSingle;
  for I:=0 to Padded-1 do
    F[I]:=((A+DA*I)*W[I]-(((A+DA*I)*W[I]+Magic)-Magic))*Size+Magic;
end;


{ The light is in the lowest 9 bits, 0..256. It is in this range at the corners, so
  it is for all pixels of the triangle; the others are not stored. }
procedure LightChunk(out D1,D2 : TIntChunk;const W : TSingleChunk;A1,DA1,A2,DA2 : Single;Padded : Integer);inline;
var
  I : LongInt;
  Magic : Single;
  F1 : TSingleChunk absolute D1;
  F2 : TSingleChunk absolute D2;
begin
  Magic:=MagicSingle;
  for I:=0 to Padded-1 do
    begin
      F1[I]:=(A1+DA1*I)*W[I]+Magic;
      F2[I]:=(A2+DA2*I)*W[I]+Magic;
    end;
end;


{ replaces the visible pixels }
procedure StoreChunk(Dest : PLongInt;const Color,Mask : TIntChunk;Count : Integer);inline;
var
  I : LongInt;
begin
  for I:=0 to Count-1 do
    Dest[I]:=(Dest[I] and not Mask[I]) or (Color[I] and Mask[I]);
end;


procedure PlainChunk(Dest : PLongInt;const C : TColorChunk;Count,Padded : Integer);inline;
var
  I : LongInt;
  P : TIntChunk;
begin
  for I:=0 to Padded-1 do
    P[I]:=(Min255(LongInt(LongWord((C.R[I] and LightMask)*255) shr 8)+(C.S[I] and LightMask)) shl 16) or
          (Min255(LongInt(LongWord((C.G[I] and LightMask)*255) shr 8)+(C.S[I] and LightMask)) shl 8) or
          Min255(LongInt(LongWord((C.B[I] and LightMask)*255) shr 8)+(C.S[I] and LightMask));
  StoreChunk(Dest,P,C.Mask,Count);
end;


procedure TexturedChunk(Dest,Texels : PLongInt;ShiftX : LongInt;MaskX,MaskY : PtrInt;const C : TColorChunk;
  Count,Padded : Integer);
const
  FMask = FractionOne-1;
var
  I : LongInt;
  { for addresses }
  Nr,X,X1,Y,Y1 : PtrInt;
  { the four texels around each pixel }
  T00,T10,T01,T11 : TIntChunk;
  { red and blue, green }
  RB0,RB1,G0,G1,P : TIntChunk;
begin
  for Nr:=0 to Count-1 do
    begin
      X:=(C.U[Nr] shr FractionBits) and MaskX;
      X1:=(X+1) and MaskX;
      Y:=(C.V[Nr] shr FractionBits) and MaskY;
      Y1:=((Y+1) and MaskY) shl ShiftX;
      Y:=Y shl ShiftX;
      T00[Nr]:=Texels[Y+X];
      T10[Nr]:=Texels[Y+X1];
      T01[Nr]:=Texels[Y1+X];
      T11[Nr]:=Texels[Y1+X1];
    end;
  for I:=0 to Padded-1 do
    begin
      RB0[I]:=(LongWord((T00[I] and $FF00FF)*(FractionOne-(C.U[I] and FMask))+
        (T10[I] and $FF00FF)*(C.U[I] and FMask)) shr FractionBits) and $FF00FF;
      RB1[I]:=(LongWord((T01[I] and $FF00FF)*(FractionOne-(C.U[I] and FMask))+
        (T11[I] and $FF00FF)*(C.U[I] and FMask)) shr FractionBits) and $FF00FF;
    end;
  for I:=0 to Padded-1 do
    begin
      G0[I]:=LongWord(((LongWord(T00[I]) shr 8) and $FF)*(FractionOne-(C.U[I] and FMask))+
        ((LongWord(T10[I]) shr 8) and $FF)*(C.U[I] and FMask)) shr FractionBits;
      G1[I]:=LongWord(((LongWord(T01[I]) shr 8) and $FF)*(FractionOne-(C.U[I] and FMask))+
        ((LongWord(T11[I]) shr 8) and $FF)*(C.U[I] and FMask)) shr FractionBits;
    end;
  for I:=0 to Padded-1 do
    begin
      RB0[I]:=LongWord(RB0[I]*(FractionOne-(C.V[I] and FMask))+RB1[I]*(C.V[I] and FMask)) shr FractionBits;
      G0[I]:=LongWord(G0[I]*(FractionOne-(C.V[I] and FMask))+G1[I]*(C.V[I] and FMask)) shr FractionBits;
    end;
  for I:=0 to Padded-1 do
    P[I]:=(Min255(LongInt(LongWord(((LongWord(RB0[I]) shr 16) and $FF)*(C.R[I] and LightMask)) shr 8)+(C.S[I] and LightMask)) shl 16) or
          (Min255(LongInt(LongWord(G0[I]*(C.G[I] and LightMask)) shr 8)+(C.S[I] and LightMask)) shl 8) or
          Min255(LongInt(LongWord((RB0[I] and $FF)*(C.B[I] and LightMask)) shr 8)+(C.S[I] and LightMask));
  StoreChunk(Dest,P,C.Mask,Count);
end;


{ The first pixel whose middle is not left of (above) V, limited to 0..Limit }
function FirstPixel(V : Double;Limit : Integer) : Integer;inline;
begin
  V:=V-0.5;
  if V<=0 then
    Result:=0
  else if V>=Limit then
    Result:=Limit
  else
    begin
      Result:=Trunc(V);
      if Result<V then
        Inc(Result);
    end;
end;

{ ---------------------------------------------------------------------
  TSoftRenderer.TWorker
  ---------------------------------------------------------------------}

constructor TSoftRenderer.TWorker.Create(AOwner : TSoftRenderer);
begin
  FOwner:=AOwner;
  FStart:=RTLEventCreate;
  FDone:=RTLEventCreate;
  inherited Create(False);
end;


destructor TSoftRenderer.TWorker.Destroy;
begin
  if Assigned(FStart) then
    begin
      Terminate;
      RTLEventSetEvent(FStart);
    end;
  { waits for the end of Execute }
  inherited Destroy;
  if Assigned(FStart) then
    RTLEventDestroy(FStart);
  if Assigned(FDone) then
    RTLEventDestroy(FDone);
end;


procedure TSoftRenderer.TWorker.Execute;
begin
  repeat
    RTLEventWaitFor(FStart);
    if Terminated then
      exit;
    try
      FOwner.RenderBands;
    except
      on E : Exception do
        FError:=E.Message;
    end;
    RTLEventSetEvent(FDone);
  until False;
end;

{ ---------------------------------------------------------------------
  TRenderer3D
  ---------------------------------------------------------------------}

procedure TRenderInstance.SetModel(const AModel : Tmatrix4_single);
var
  I : Integer;
begin
  for I:=0 to 3 do
    begin
      Model[I*4]:=AModel.data[0,I];
      Model[I*4+1]:=AModel.data[1,I];
      Model[I*4+2]:=AModel.data[2,I];
      Model[I*4+3]:=AModel.data[3,I];
    end;
end;


constructor TRenderer3D.Create(AWidth,AHeight : Integer);
begin
  inherited Create;
  if (AWidth<1) or (AHeight<1) or (AWidth>32768) or (AHeight>32768) then
    raise ESoftRender.CreateFmt('A picture of %dx%d pixels is not possible',[AWidth,AHeight]);
  FWidth:=AWidth;
  FHeight:=AHeight;
  FView.init_identity;
  FFieldOfView:=Pi/3;
  FNearPlane:=0.1;
  FAmbient:=0.25;
  Light:=Vec3(0.4,0.8,0.45);
end;


constructor TRenderer3D.CreateWindow(const Title : String;AWidth,AHeight : Integer);
begin
  raise ESoftRender.Create(ClassName+' cannot open a window');
end;


destructor TRenderer3D.Destroy;
begin
  FreeInstances;
  inherited Destroy;
end;


procedure TRenderer3D.SetFieldOfView(AValue : Single);
begin
  if (AValue<=0) or (AValue>=Pi) then
    raise ESoftRender.Create('The field of view must be between 0 and Pi');
  FFieldOfView:=AValue;
end;


procedure TRenderer3D.SetNearPlane(AValue : Single);
begin
  if AValue<=0 then
    raise ESoftRender.Create('The distance of the near plane must be positive');
  FNearPlane:=AValue;
end;


procedure TRenderer3D.SetLight(const AValue : Tvector3_single);
begin
  FLight:=Normalized(AValue);
end;


procedure TRenderer3D.NeedFrame;
begin
  if not FInFrame then
    raise ESoftRender.Create('BeginFrame is missing');
end;


procedure TRenderer3D.FreeInstances;
var
  I : Integer;
begin
  for I:=0 to High(FInstances) do
    FreeMem(FInstances[I]);
  FInstances:=nil;
end;


function TRenderer3D.AllocInstances(Count : Integer) : PRenderInstance;
begin
  NeedFrame;
  if Count<0 then
    raise ESoftRender.CreateFmt('%d instances are not possible',[Count]);
  SetLength(FInstances,Length(FInstances)+1);
  FInstances[High(FInstances)]:=nil;
  GetMem(Result,SizeInt(Count)*SizeOf(TRenderInstance));
  FInstances[High(FInstances)]:=Result;
end;


procedure TRenderer3D.DrawInstances(Mesh : TSoftMesh;Instances : PRenderInstance;Count : Integer;
  Texture : TSoftTexture;TwoSided : Boolean);
var
  I,J,K : Integer;
  Matrix4 : Tmatrix4_single;
  M : TSoftMaterial;
begin
  M.Texture:=Texture;
  M.TwoSided:=TwoSided;
  for I:=0 to Count-1 do
    with Instances[I] do
      begin
        for J:=0 to 3 do
          for K:=0 to 3 do
            Matrix4.data[J,K]:=Model[K*4+J];
        M.Red:=Red;
        M.Green:=Green;
        M.Blue:=Blue;
        M.Specular:=Specular;
        DrawMesh(Mesh,Matrix4,M);
      end;
end;


function TRenderer3D.HandleEvents : Boolean;
begin
  Result:=True;
end;

{ ---------------------------------------------------------------------
  TSoftRenderer
  ---------------------------------------------------------------------}

constructor TSoftRenderer.Create(AWidth,AHeight : Integer);
begin
  inherited Create(AWidth,AHeight);
  SetLength(FPixels,AWidth*AHeight);
  SetLength(FDepth,AWidth*AHeight);
  SetLength(FBands,(AHeight+BandHeight-1) div BandHeight);
end;


destructor TSoftRenderer.Destroy;
begin
  Threads:=1;
  inherited Destroy;
end;


function TSoftRenderer.GetPixels : PLongWord;
begin
  Result:=@FPixels[0];
end;


function TSoftRenderer.GetThreads : Integer;
begin
  Result:=Length(FWorkers)+1;
end;


procedure TSoftRenderer.SetThreads(AValue : Integer);
var
  I,Old : Integer;
begin
  if AValue<1 then
    AValue:=1;
  Old:=Length(FWorkers);
  for I:=AValue-1 to Old-1 do
    FreeAndNil(FWorkers[I]);
  if AValue-1<Old then
    SetLength(FWorkers,AValue-1);
  for I:=Old to AValue-2 do
    begin
      { one after the other, in case a thread cannot be created }
      SetLength(FWorkers,I+1);
      try
        FWorkers[I]:=TWorker.Create(Self);
      except
        SetLength(FWorkers,I);
        raise;
      end;
    end;
end;


procedure TSoftRenderer.NeedVertices(Count : Integer);
begin
  if Count<=Length(FVX) then
    exit;
  SetLength(FVX,Count);
  SetLength(FVY,Count);
  SetLength(FVW,Count);
  SetLength(FNX,Count);
  SetLength(FNY,Count);
  SetLength(FNZ,Count);
  SetLength(FSX,Count);
  SetLength(FSY,Count);
  SetLength(FIW,Count);
  SetLength(FR,Count);
  SetLength(FG,Count);
  SetLength(FB,Count);
  SetLength(FS,Count);
  SetLength(FT1,Count);
  SetLength(FT2,Count);
end;


procedure TSoftRenderer.BeginFrame(Background : LongWord);
var
  I : Integer;
begin
  if FInFrame then
    raise ESoftRender.Create('EndFrame is missing');
  FreeInstances;
  FInFrame:=True;
  FBackground:=Background;
  FTriangleCount:=0;
  for I:=0 to High(FBands) do
    FBands[I].Count:=0;
end;


procedure TSoftRenderer.DrawMesh(Mesh : TSoftMesh;const Model : Tmatrix4_single;const Material : TSoftMaterial);
var
  M : Tmatrix4_single;
  { transforms normals }
  N : array[0..2,0..2] of Single;
  L : array[0..2] of Single;
  Scale,CX,CY,Det,Sign : Single;
  Count,FrontSign,I,J,K,Behind : Integer;
  MU,MV : PSingle;
  C : array[0..2] of TCorner;

  { the whole mesh is beyond one side of the picture }
  function Outside : Boolean;
  var
    I : Integer;
    All,O : Integer;
    X,Y,W : PSingle;
    XLimit,YLimit : Single;
  begin
    XLimit:=CX/Scale*1.001;
    YLimit:=CY/Scale*1.001;
    X:=@FVX[0];
    Y:=@FVY[0];
    W:=@FVW[0];
    All:=31;
    for I:=0 to Count-1 do
      begin
        O:=0;
        if W[I]<FNearPlane then
          O:=1;
        if X[I]>W[I]*XLimit then
          O:=O or 2
        else if -X[I]>W[I]*XLimit then
          O:=O or 4;
        if Y[I]>W[I]*YLimit then
          O:=O or 8
        else if -Y[I]>W[I]*YLimit then
          O:=O or 16;
        All:=All and O;
        if All=0 then
          exit(False);
      end;
    Result:=True;
  end;

  procedure GetCorner(Nr : Integer;out P : TCorner);
  var
    Z : Double;
    R : TSoftRenderer;
  begin
    { quicker than through the frame of the other procedure every time }
    R:=Self;
    P.X:=R.FSX[Nr];
    P.Y:=R.FSY[Nr];
    Z:=R.FIW[Nr];
    P.A[atZ]:=Z;
    P.A[atU]:=MU[Nr]*Z;
    P.A[atV]:=MV[Nr]*Z;
    P.A[atR]:=R.FR[Nr]*Z;
    P.A[atG]:=R.FG[Nr]*Z;
    P.A[atB]:=R.FB[Nr]*Z;
    P.A[atS]:=R.FS[Nr]*Z;
  end;

  { cuts off the part behind the near plane }
  procedure ClipTriangle(First : Integer);
  var
    V : array[0..2] of TViewCorner;
    P : array[0..3] of TCorner;
    Nr,I,Next,Number : Integer;

    procedure Add(const A,B : TViewCorner;T : Double);
    var
      W,Z : Double;
      At : TAttribute;
    begin
      W:=A.W+(B.W-A.W)*T;
      if W<FNearPlane then
        W:=FNearPlane;
      Z:=1/W;
      P[Number].X:=(A.X+(B.X-A.X)*T)*Z*Scale+CX;
      P[Number].Y:=CY-(A.Y+(B.Y-A.Y)*T)*Z*Scale;
      P[Number].A[atZ]:=Z;
      for At:=atU to atS do
        P[Number].A[At]:=(A.A[At]+(B.A[At]-A.A[At])*T)*Z;
      Inc(Number);
    end;

  begin
    for I:=0 to 2 do
      begin
        Nr:=Mesh.FIndices[First+I];
        V[I].X:=FVX[Nr];
        V[I].Y:=FVY[Nr];
        V[I].W:=FVW[Nr];
        V[I].A[atU]:=MU[Nr];
        V[I].A[atV]:=MV[Nr];
        V[I].A[atR]:=FR[Nr];
        V[I].A[atG]:=FG[Nr];
        V[I].A[atB]:=FB[Nr];
        V[I].A[atS]:=FS[Nr];
      end;
    Number:=0;
    for I:=0 to 2 do
      begin
        Next:=(I+1) mod 3;
        if V[I].W>=FNearPlane then
          Add(V[I],V[I],0);
        { always from the visible corner to the hidden one: the triangle on the
          other side of the edge has to get exactly the same point }
        if (V[I].W>=FNearPlane) and (V[Next].W<FNearPlane) then
          Add(V[I],V[Next],(Double(V[I].W)-FNearPlane)/(Double(V[I].W)-V[Next].W))
        else if (V[I].W<FNearPlane) and (V[Next].W>=FNearPlane) then
          Add(V[Next],V[I],(Double(V[Next].W)-FNearPlane)/(Double(V[Next].W)-V[I].W));
      end;
    for I:=2 to Number-1 do
      AddTriangle(P[0],P[I-1],P[I],FrontSign,Material.Texture);
  end;

begin
  NeedFrame;
  Count:=Mesh.FVertexCount;
  if (Count=0) or (Mesh.FIndexCount=0) then
    exit;
  NeedVertices(Count);
  M:=FView*Model;
  Scale:=FHeight/2/(Sin(FFieldOfView/2)/Cos(FFieldOfView/2));
  CX:=FWidth/2;
  CY:=FHeight/2;
  Transform(@FVX[0],@Mesh.FX[0],@Mesh.FY[0],@Mesh.FZ[0],M.data[0,0],M.data[0,1],M.data[0,2],M.data[0,3],Count);
  Transform(@FVY[0],@Mesh.FX[0],@Mesh.FY[0],@Mesh.FZ[0],M.data[1,0],M.data[1,1],M.data[1,2],M.data[1,3],Count);
  Transform(@FVW[0],@Mesh.FX[0],@Mesh.FY[0],@Mesh.FZ[0],-M.data[2,0],-M.data[2,1],-M.data[2,2],-M.data[2,3],Count);
  if Outside then
    exit;
  { the cofactors: right for every scaling, and normalised later }
  for I:=0 to 2 do
    for J:=0 to 2 do
      N[I,J]:=M.data[(I+1) mod 3,(J+1) mod 3]*M.data[(I+2) mod 3,(J+2) mod 3]-
              M.data[(I+1) mod 3,(J+2) mod 3]*M.data[(I+2) mod 3,(J+1) mod 3];
  Det:=M.data[0,0]*N[0,0]+M.data[0,1]*N[0,1]+M.data[0,2]*N[0,2];
  { a mirrored mesh }
  if Det<0 then
    Sign:=-1
  else
    Sign:=1;
  if Material.TwoSided then
    FrontSign:=0
  else
    FrontSign:=Round(Sign);
  Transform(@FNX[0],@Mesh.FNX[0],@Mesh.FNY[0],@Mesh.FNZ[0],N[0,0]*Sign,N[0,1]*Sign,N[0,2]*Sign,0,Count);
  Transform(@FNY[0],@Mesh.FNX[0],@Mesh.FNY[0],@Mesh.FNZ[0],N[1,0]*Sign,N[1,1]*Sign,N[1,2]*Sign,0,Count);
  Transform(@FNZ[0],@Mesh.FNX[0],@Mesh.FNY[0],@Mesh.FNZ[0],N[2,0]*Sign,N[2,1]*Sign,N[2,2]*Sign,0,Count);
  Normalize(@FNX[0],@FNY[0],@FNZ[0],@FT1[0],Count);
  for I:=0 to 2 do
    L[I]:=FView.data[I,0]*FLight.data[0]+FView.data[I,1]*FLight.data[1]+FView.data[I,2]*FLight.data[2];
  Shade(@FNX[0],@FNY[0],@FNZ[0],@FVX[0],@FVY[0],@FVW[0],@FT1[0],@FT2[0],@FS[0],L[0],L[1],L[2],
    Material.Specular*255,Count);
  Illuminate(@FR[0],@FT1[0],FAmbient,Material.Red*256,256,Count);
  Illuminate(@FG[0],@FT1[0],FAmbient,Material.Green*256,256,Count);
  Illuminate(@FB[0],@FT1[0],FAmbient,Material.Blue*256,256,Count);
  Project(@FSX[0],@FSY[0],@FIW[0],@FVX[0],@FVY[0],@FVW[0],FNearPlane,Scale,CX,CY,Count);
  MU:=@Mesh.FU[0];
  MV:=@Mesh.FV[0];
  I:=0;
  while I<Mesh.FIndexCount do
    begin
      Behind:=0;
      for J:=0 to 2 do
        Inc(Behind,Ord(FVW[Mesh.FIndices[I+J]]<FNearPlane));
      if Behind=0 then
        begin
          for K:=0 to 2 do
            GetCorner(Mesh.FIndices[I+K],C[K]);
          AddTriangle(C[0],C[1],C[2],FrontSign,Material.Texture);
        end
      else if Behind<3 then
        ClipTriangle(I);
      Inc(I,3);
    end;
end;


procedure TSoftRenderer.AddTriangle(const P0,P1,P2 : TCorner;FrontSign : Integer;Texture : TSoftTexture);
var
  Area,F,X10,X20,Y10,Y20,C,D1,D2,DX,DY,XM,YM,MinX,MaxX : Double;
  Top,Middle,Bottom,H : ^TCorner;
  T : PTriangle;
  G : ^TGradient;
  At : TAttribute;
  First,Last,I : Integer;
begin
  X10:=P1.X-P0.X;
  Y10:=P1.Y-P0.Y;
  X20:=P2.X-P0.X;
  Y20:=P2.Y-P0.Y;
  Area:=X10*Y20-X20*Y10;
  { Y runs downwards here, so the area of the front is negative }
  if (Area*FrontSign>0) or (Abs(Area)<1e-6) then
    exit;
  Top:=@P0;
  Middle:=@P1;
  Bottom:=@P2;
  if Middle^.Y<Top^.Y then
    begin
      H:=Top;
      Top:=Middle;
      Middle:=H;
    end;
  if Bottom^.Y<Middle^.Y then
    begin
      H:=Bottom;
      Bottom:=Middle;
      Middle:=H;
      if Middle^.Y<Top^.Y then
        begin
          H:=Top;
          Top:=Middle;
          Middle:=H;
        end;
    end;
  { skip triangles between the middles of the pixels and outside of the picture }
  First:=FirstPixel(Top^.Y,FHeight);
  Last:=FirstPixel(Bottom^.Y,FHeight)-1;
  if First>Last then
    exit;
  MinX:=P0.X;
  MaxX:=P0.X;
  if P1.X<MinX then
    MinX:=P1.X;
  if P1.X>MaxX then
    MaxX:=P1.X;
  if P2.X<MinX then
    MinX:=P2.X;
  if P2.X>MaxX then
    MaxX:=P2.X;
  if FirstPixel(MinX,FWidth)>=FirstPixel(MaxX,FWidth) then
    exit;
  if FTriangleCount=Length(FTriangles) then
    SetLength(FTriangles,FTriangleCount*2+256);
  T:=@FTriangles[FTriangleCount];
  T^.X0:=Top^.X;
  T^.Y0:=Top^.Y;
  T^.X1:=Middle^.X;
  T^.Y1:=Middle^.Y;
  T^.X2:=Bottom^.X;
  T^.Y2:=Bottom^.Y;
  { Edges always run from top to bottom. So both triangles at an edge calculate the
    same border, and there are neither gaps nor pixels that are drawn twice. }
  T^.SlopeLong:=(T^.X2-T^.X0)/(T^.Y2-T^.Y0);
  T^.SlopeTop:=0;
  T^.SlopeBottom:=0;
  if T^.Y1>T^.Y0 then
    T^.SlopeTop:=(T^.X1-T^.X0)/(T^.Y1-T^.Y0);
  if T^.Y2>T^.Y1 then
    T^.SlopeBottom:=(T^.X2-T^.X1)/(T^.Y2-T^.Y1);
  T^.LongLeft:=(T^.X1-T^.X0)*(T^.Y2-T^.Y0)>(T^.X2-T^.X0)*(T^.Y1-T^.Y0);
  F:=1/Area;
  XM:=P0.X-0.5;
  YM:=P0.Y-0.5;
  G:=@T^.G[Low(TAttribute)];
  for At:=Low(TAttribute) to High(TAttribute) do
    begin
      C:=P0.A[At];
      D1:=(P1.A[At]-C)*F;
      D2:=(P2.A[At]-C)*F;
      DX:=D1*Y20-D2*Y10;
      DY:=D2*X10-D1*X20;
      G^.DX:=DX;
      G^.DY:=DY;
      G^.C:=C-DX*XM-DY*YM;
      Inc(G);
    end;
  D1:=P0.A[atZ];
  if P1.A[atZ]<D1 then
    D1:=P1.A[atZ];
  if P2.A[atZ]<D1 then
    D1:=P2.A[atZ];
  T^.ZMin:=D1;
  T^.Texture:=Texture;
  for I:=First div BandHeight to Last div BandHeight do
    with FBands[I] do
      begin
        if Count=Length(Items) then
          SetLength(Items,Count*2+64);
        Items[Count]:=FTriangleCount;
        Inc(Count);
      end;
  Inc(FTriangleCount);
end;


procedure TSoftRenderer.EndFrame;
var
  I : Integer;
  Error : String;
begin
  NeedFrame;
  FNextBand:=0;
  for I:=0 to High(FWorkers) do
    begin
      FWorkers[I].FError:='';
      RTLEventSetEvent(FWorkers[I].FStart);
    end;
  Error:='';
  try
    RenderBands;
  finally
    { also after an exception: they use the data of this frame }
    for I:=0 to High(FWorkers) do
      begin
        RTLEventWaitFor(FWorkers[I].FDone);
        if FWorkers[I].FError<>'' then
          Error:=FWorkers[I].FError;
      end;
    FInFrame:=False;
  end;
  if Error<>'' then
    raise ESoftRender.Create(Error);
end;


procedure TSoftRenderer.RenderBands;
var
  Nr : LongInt;
begin
  repeat
    Nr:=InterlockedIncrement(FNextBand)-1;
    if Nr>High(FBands) then
      exit;
    RenderBand(Nr);
  until False;
end;


procedure TSoftRenderer.RenderBand(Nr : Integer);
var
  Top,Bottom,I : Integer;
begin
  Top:=Nr*BandHeight;
  Bottom:=Top+BandHeight;
  if Bottom>FHeight then
    Bottom:=FHeight;
  FillDWord(FPixels[Top*FWidth],(Bottom-Top)*FWidth,FBackground);
  { 0 is infinitely far away }
  FillDWord(FDepth[Top*FWidth],(Bottom-Top)*FWidth,0);
  for I:=0 to FBands[Nr].Count-1 do
    DrawTriangle(FTriangles[FBands[Nr].Items[I]],Top,Bottom);
end;


{ an attribute in the middle of a pixel }
class function TSoftRenderer.ValueAt(constref G : TGradient;X,Y : Double) : Double;
begin
  Result:=G.C+G.DY*Y+G.DX*X;
end;


procedure TSoftRenderer.DrawTriangle(const T : TTriangle;Top,Bottom : Integer);
var
  W : TSingleChunk;
  C : TColorChunk;
  X,Y,XEnd,Count,Padded,Half,Level,LevelShift,W0,H0,Shift : Integer;
  YC,XLong,XShort,Left,Right : Double;
  Z,U,V,UX,VX,UY,VY,Rho,ZValue,UValue,VValue : Double;
  PixelRow : PLongWord;
  DepthRow : PSingle;
begin
  Y:=FirstPixel(T.Y0,Bottom);
  if Y<Top then
    Y:=Top;
  Bottom:=FirstPixel(T.Y2,Bottom);
  Shift:=0;
  if Assigned(T.Texture) then
    while 1 shl Shift<T.Texture.FWidth do
      Inc(Shift);
  while Y<Bottom do
    begin
      YC:=Y+0.5;
      XLong:=T.X0+(YC-T.Y0)*T.SlopeLong;
      if YC<T.Y1 then
        XShort:=T.X0+(YC-T.Y0)*T.SlopeTop
      else
        XShort:=T.X1+(YC-T.Y1)*T.SlopeBottom;
      if T.LongLeft then
        begin
          Left:=XLong;
          Right:=XShort;
        end
      else
        begin
          Left:=XShort;
          Right:=XLong;
        end;
      X:=FirstPixel(Left,FWidth);
      XEnd:=FirstPixel(Right,FWidth);
      if X<XEnd then
        begin
          PixelRow:=@FPixels[Y*FWidth];
          DepthRow:=@FDepth[Y*FWidth];
          repeat
            Count:=XEnd-X;
            if Count>ChunkSize then
              Count:=ChunkSize;
            Padded:=(Count+7) and not 7;
            if DepthChunk(PLongInt(DepthRow+X),W,C.Mask,ValueAt(T.G[atZ],X,Y),T.G[atZ].DX,T.ZMin,Count,Padded)<>0 then
              begin
                LightChunk(C.R,C.G,W,ValueAt(T.G[atR],X,Y),T.G[atR].DX,ValueAt(T.G[atG],X,Y),T.G[atG].DX,Padded);
                LightChunk(C.B,C.S,W,ValueAt(T.G[atB],X,Y),T.G[atB].DX,ValueAt(T.G[atS],X,Y),T.G[atS].DX,Padded);
                if Assigned(T.Texture) then
                  begin
                    { how many texels is the next pixel away, in the middle of the chunk? }
                    Half:=Count shr 1;
                    Z:=W[Half];
                    ZValue:=ValueAt(T.G[atZ],X,Y);
                    UValue:=ValueAt(T.G[atU],X,Y);
                    VValue:=ValueAt(T.G[atV],X,Y);
                    U:=(UValue+T.G[atU].DX*Half)*Z;
                    V:=(VValue+T.G[atV].DX*Half)*Z;
                    W0:=T.Texture.FWidth;
                    H0:=T.Texture.FHeight;
                    UX:=(T.G[atU].DX-U*T.G[atZ].DX)*Z*W0;
                    VX:=(T.G[atV].DX-V*T.G[atZ].DX)*Z*H0;
                    UY:=(T.G[atU].DY-U*T.G[atZ].DY)*Z*W0;
                    VY:=(T.G[atV].DY-V*T.G[atZ].DY)*Z*H0;
                    Rho:=UX*UX+VX*VX;
                    if UY*UY+VY*VY>Rho then
                      Rho:=UY*UY+VY*VY;
                    Level:=0;
                    while (Rho>2) and (Level<T.Texture.FLevels-1) do
                      begin
                        Rho:=Rho*0.25;
                        Inc(Level);
                      end;
                    W0:=W0 shr Level;
                    if W0=0 then
                      W0:=1;
                    H0:=H0 shr Level;
                    if H0=0 then
                      H0:=1;
                    { the middle of the first texel is at half a texel }
                    TextureChunk(C.U,W,UValue-ZValue*0.5/W0,T.G[atU].DX-T.G[atZ].DX*0.5/W0,
                      W0*FractionOne,Padded);
                    TextureChunk(C.V,W,VValue-ZValue*0.5/H0,T.G[atV].DX-T.G[atZ].DX*0.5/H0,
                      H0*FractionOne,Padded);
                    LevelShift:=Shift-Level;
                    if LevelShift<0 then
                      LevelShift:=0;
                    TexturedChunk(PLongInt(PixelRow+X),@T.Texture.FData[Level][0],LevelShift,W0-1,H0-1,C,Count,Padded);
                  end
                else
                  PlainChunk(PLongInt(PixelRow+X),C,Count,Padded);
              end;
            Inc(X,Count);
          until X=XEnd;
        end;
      Inc(Y);
    end;
end;

end.
