{
    This file is part of the Free Component Library.
    Copyright (c) 2027 by the PARM developers

    A 3D renderer that draws with Metal.

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

 **********************************************************************}
{
  Draws the meshes and textures of the unit softrender with the graphics chip of
  a Mac, in a window or into a picture in memory. See TRenderer3D in softrender
  for the methods and the conventions.

    R:=TMetalRenderer.CreateWindow('Hello',960,540);
    while R.HandleEvents do
      begin
        R.View:=LookAt(Vec3(0,2,5),Vec3(0,0,0),Vec3(0,1,0));
        R.BeginFrame($203040);
        R.DrawMesh(Mesh,RotationY(0.5),Material);
        R.EndFrame;
      end;

  For many objects with the same mesh, AllocInstances and DrawInstances are much
  quicker than DrawMesh: the program writes the places of the objects directly
  into the memory that the graphics chip reads.

  A window has to be made and used by the main thread. Its size is in points;
  Width and Height are in pixels, which can be smaller, and change with the
  window. The Escape key closes it.

  Creating a renderer masks all floating point exceptions in this thread, because
  Apple's libraries would stop the program otherwise: a division by zero gives
  infinity from then on. Another thread that uses the renderer or the unit metal
  has to do the same, see SetExceptionMask.

  How it works: DrawMesh and DrawInstances only collect. EndFrame sends one draw
  call for all objects that have the mesh, the texture and the visible sides in
  common. Up to three frames are in work at the same time; each has its own
  memory for the instances. Copies of meshes and textures are kept on the
  graphics chip until they haven't been drawn for a while.
}
{$IFNDEF FPC_DOTTEDUNITS}
unit metalrender;
{$ENDIF FPC_DOTTEDUNITS}

{$mode objfpc}{$H+}
{$modeswitch objectivec1}
{$modeswitch advancedrecords}
{$inline on}
{$pointermath on}
{$R-}{$Q-}

interface

{$IFDEF FPC_DOTTEDUNITS}
uses
  System.SysUtils, System.Classes, System.Matrix, System.SoftRender, Api.Cocoa.CocoaAll, Api.Cocoa.Metal;
{$ELSE FPC_DOTTEDUNITS}
uses
  SysUtils, Classes, matrix, softrender, CocoaAll, metal;
{$ENDIF FPC_DOTTEDUNITS}

const
  FramesInWork = 3;

type
  EMetalRender = class(ESoftRender);

  TMetalRenderer = class(TRenderer3D)
  private type
    { Objects that can be drawn with one call }
    TBatch = record
      Texture : MTLTextureProtocol;
      TwoSided,Mirrored : Boolean;
      { free places in the memory of the frame }
      Next : PRenderInstance;
      Draw,Left,Size : Integer;
    end;
    { What the graphics chip has of a mesh or texture }
    TCopy = class
      Version : QWord;
      LastFrame : Int64;
      { corners and then indices }
      Buffer : MTLBufferProtocol;
      IndexStart,IndexCount : NSUInteger;
      Texture : MTLTextureProtocol;
      { of the frame LastFrame }
      Batches : array of TBatch;
      BatchCount : Integer;
      destructor Destroy;override;
    end;
    { Sorted by version }
    TCopies = record
      Items : array of TCopy;
      Count : Integer;
      Last : TCopy;
      function Find(Version : QWord;out Position : Integer) : TCopy;
      procedure Insert(Position : Integer;Copy : TCopy);
      procedure Clean(OldestFrame : Int64);
    end;
    TMemory = record
      Buffer : MTLBufferProtocol;
      Start : PByte;
      Size,Used : PtrUInt;
    end;
    TFrame = record
      Memory : array of TMemory;
      Commands : MTLCommandBufferProtocol;
    end;
    TDraw = record
      Mesh : TCopy;
      Texture : MTLTextureProtocol;
      TwoSided,Mirrored : Boolean;
      Buffer : MTLBufferProtocol;
      Offset : PtrUInt;
      Count : Integer;
    end;
  private
    FDevice : MTLDeviceProtocol;
    FQueue : MTLCommandQueueProtocol;
    FLibrary : MTLLibraryProtocol;
    FPipeline : MTLRenderPipelineStateProtocol;
    FDepthState : MTLDepthStencilStateProtocol;
    FSampler : MTLSamplerStateProtocol;
    FPlainTexture : MTLTextureProtocol;
    { the picture if there is no window }
    FPicture : MTLTextureProtocol;
    FDepth,FSampled : MTLTextureProtocol;
    FTargetWidth,FTargetHeight : Integer;
    FPixelBuffer : MTLBufferProtocol;
    FPixelsValid : Boolean;
    FWindow : NSWindow;
    FLayer : CAMetalLayer;
    FMeshes,FTextures : TCopies;
    FFrames : array[0..FramesInWork-1] of TFrame;
    FFrame : Integer;
    FFrameNumber : Int64;
    FDraws : array of TDraw;
    FDrawCount,FDrawCalls : Integer;
    FBackground : LongWord;
    FSamples : Integer;
    FGpuTime : Double;
    procedure Start;
    procedure MakePipeline;
    procedure MakeTargets;
    procedure SetSamples(AValue : Integer);
    function GetVSync : Boolean;
    procedure SetVSync(AValue : Boolean);
    function GetDeviceName : String;
    procedure FitToWindow;
    procedure WaitFor(Nr : Integer);
    function MeshCopy(Mesh : TSoftMesh) : TCopy;
    function TextureCopy(Texture : TSoftTexture) : MTLTextureProtocol;
    function Allocate(Count : Integer;out Draw : TDraw) : PRenderInstance;
    function AddDraw(const Draw : TDraw) : Integer;
  protected
    function GetPixels : PLongWord;override;
  public
    { A picture in memory }
    constructor Create(AWidth,AHeight : Integer);override;
    constructor CreateWindow(const Title : String;AWidth,AHeight : Integer);override;
    destructor Destroy;override;
    { False if this Mac has no graphics chip that Metal can use }
    class function Available : Boolean;
    procedure BeginFrame(Background : LongWord);override;
    { Mesh and texture can be changed or freed afterwards }
    procedure DrawMesh(Mesh : TSoftMesh;const Model : Tmatrix4_single;const Material : TSoftMaterial);override;
    function AllocInstances(Count : Integer) : PRenderInstance;override;
    procedure DrawInstances(Mesh : TSoftMesh;Instances : PRenderInstance;Count : Integer;
      Texture : TSoftTexture = nil;TwoSided : Boolean = False);override;
    procedure EndFrame;override;
    { Waits until the graphics chip has finished everything }
    procedure Finish;
    function HandleEvents : Boolean;override;
    { 4 gives smooth edges; 1 or 4, not between BeginFrame and EndFrame }
    property Samples : Integer read FSamples write SetSamples;
    { Wait for the screen, so that no picture is shown partly. Only for a window }
    property VSync : Boolean read GetVSync write SetVSync;
    { Draw calls in the last frame }
    property DrawCalls : Integer read FDrawCalls;
    { Seconds that the graphics chip needed for the last frame that is known to be finished }
    property GpuTime : Double read FGpuTime;
    property DeviceName : String read GetDeviceName;
    { For own Metal calls }
    property Device : MTLDeviceProtocol read FDevice;
    property Window : NSWindow read FWindow;
  end;

implementation

{$IFDEF FPC_DOTTEDUNITS}
uses
  System.Math;
{$ELSE FPC_DOTTEDUNITS}
uses
  Math;
{$ENDIF FPC_DOTTEDUNITS}

const
  { copies that weren't drawn for so many frames are thrown away }
  KeepFrames = 600;
  VertexSize = 32;
  FirstMemory = 256*1024;

type
  { as in the shader }
  TFrameData = packed record
    { column after column }
    View : array[0..15] of Single;
    { towards the light, for the camera; ambient light }
    LightX,LightY,LightZ,Ambient : Single;
    ScaleX,ScaleY,NearPlane,Unused : Single;
  end;

const
  { The light is calculated for the corners exactly as in softrender, see Shade and
    Illuminate there. The depth is NearPlane/distance: 1 at the near plane, 0 at infinity. }
  Shader : PAnsiChar =
    '#include <metal_stdlib>'#10+
    'using namespace metal;'#10+
    'struct Vertex { packed_float3 position; packed_float3 normal; packed_float2 uv; };'#10+
    'struct Instance { float4x4 model; float4 color; };'#10+
    'struct Frame { float4x4 view; float4 light; float4 projection; };'#10+
    'struct Corner { float4 position [[position]]; float2 uv; float3 color; float highlight; };'#10+
    'vertex Corner corner(uint v [[vertex_id]], uint i [[instance_id]],'#10+
    '  const device Vertex *vertices [[buffer(0)]], const device Instance *instances [[buffer(1)]],'#10+
    '  constant Frame &frame [[buffer(2)]])'#10+
    '{'#10+
    '  float4x4 m = frame.view*instances[i].model;'#10+
    '  float4 color = instances[i].color;'#10+
    '  float3 p = (m*float4(float3(vertices[v].position),1)).xyz;'#10+
    '  float3 n = vertices[v].normal;'#10+
    { the cofactors: right for every scaling }
    '  float3 a = m[0].xyz, b = m[1].xyz, c = m[2].xyz;'#10+
    '  float3 bc = cross(b,c);'#10+
    '  n = n.x*bc+n.y*cross(c,a)+n.z*cross(a,b);'#10+
    '  if (dot(a,bc)<0) n = -n;'#10+
    '  n *= 1/sqrt(dot(n,n)+1e-30);'#10+
    '  float3 l = frame.light.xyz;'#10+
    '  float diffuse = max(dot(n,l),0.0);'#10+
    '  float3 h = l-p/sqrt(dot(p,p)+0.1);'#10+
    '  float s = max(dot(n,h)/sqrt(dot(h,h)+0.001),0.1);'#10+
    '  s *= s; s *= s; s *= s; s *= s; s *= s;'#10+
    '  Corner o;'#10+
    '  o.position = float4(p.x*frame.projection.x,p.y*frame.projection.y,frame.projection.z,-p.z);'#10+
    '  o.uv = vertices[v].uv;'#10+
    '  o.color = min((diffuse+frame.light.w)*color.rgb,1.0);'#10+
    '  o.highlight = s*min(diffuse*8,1.0)*color.a;'#10+
    '  return o;'#10+
    '}'#10+
    { an alpha of 0: pixels are $00RRGGBB }
    'fragment float4 pixel(Corner c [[stage_in]], texture2d<float> t [[texture(0)]], sampler s [[sampler(0)]])'#10+
    '{'#10+
    '  return float4(c.color*t.sample(s,c.uv).rgb+c.highlight,0);'#10+
    '}'#10;

function NSStr(const S : String) : NSString;
begin
  Result:=NSString.stringWithUTF8String(PAnsiChar(S));
end;


procedure Check(OK : Boolean;const What : String;Error : NSError = nil);
var
  S : String;
begin
  if OK then
    exit;
  S:='Metal: '+What;
  if Assigned(Error) then
    S:=S+': '+Error.localizedDescription.UTF8String;
  raise EMetalRender.Create(S);
end;

{ ---------------------------------------------------------------------
  Copies of meshes and textures
  ---------------------------------------------------------------------}

destructor TMetalRenderer.TCopy.Destroy;
begin
  { frames that still use them keep them alive }
  if Assigned(Buffer) then
    Buffer.release;
  if Assigned(Texture) then
    Texture.release;
  inherited Destroy;
end;


function TMetalRenderer.TCopies.Find(Version : QWord;out Position : Integer) : TCopy;
var
  L,H,M : Integer;
begin
  Position:=0;
  if Assigned(Last) and (Last.Version=Version) then
    exit(Last);
  L:=0;
  H:=Count;
  while L<H do
    begin
      M:=(L+H) shr 1;
      if Items[M].Version<Version then
        L:=M+1
      else
        H:=M;
    end;
  Position:=L;
  if (L<Count) and (Items[L].Version=Version) then
    Last:=Items[L]
  else
    Last:=nil;
  Result:=Last;
end;


procedure TMetalRenderer.TCopies.Insert(Position : Integer;Copy : TCopy);
var
  I : Integer;
begin
  if Count=Length(Items) then
    SetLength(Items,Count*2+16);
  for I:=Count downto Position+1 do
    Items[I]:=Items[I-1];
  Items[Position]:=Copy;
  Inc(Count);
  Last:=Copy;
end;


procedure TMetalRenderer.TCopies.Clean(OldestFrame : Int64);
var
  I,N : Integer;
begin
  N:=0;
  for I:=0 to Count-1 do
    if Items[I].LastFrame<OldestFrame then
      Items[I].Free
    else
      begin
        Items[N]:=Items[I];
        Inc(N);
      end;
  Count:=N;
  Last:=nil;
end;


function TMetalRenderer.MeshCopy(Mesh : TSoftMesh) : TCopy;
var
  Position : Integer;
  VertexBytes,IndexBytes : NSUInteger;
  Data : PByte;
begin
  Result:=FMeshes.Find(Mesh.Version,Position);
  if Result=nil then
    begin
      VertexBytes:=NSUInteger(Mesh.VertexCount)*VertexSize;
      IndexBytes:=NSUInteger(Mesh.TriangleCount)*3*SizeOf(LongInt);
      Result:=TCopy.Create;
      try
        Result.Buffer:=FDevice.newBufferWithLength_options(VertexBytes+IndexBytes,MTLResourceStorageModeShared);
        Check(Assigned(Result.Buffer),'no memory for a mesh');
      except
        Result.Free;
        raise;
      end;
      Result.Version:=Mesh.Version;
      Result.IndexStart:=VertexBytes;
      Result.IndexCount:=Mesh.TriangleCount*3;
      Data:=Result.Buffer.contents;
      Mesh.CopyVertices(PSingle(Data));
      Move(Mesh.Indices^,Data[VertexBytes],IndexBytes);
      FMeshes.Insert(Position,Result);
    end;
  if Result.LastFrame<>FFrameNumber then
    begin
      Result.LastFrame:=FFrameNumber;
      Result.BatchCount:=0;
    end;
end;


function TMetalRenderer.TextureCopy(Texture : TSoftTexture) : MTLTextureProtocol;
var
  Position,L,W,H : Integer;
  Copy : TCopy;
  Pool : NSAutoreleasePool;
  Description : MTLTextureDescriptor;
begin
  if Texture=nil then
    exit(FPlainTexture);
  Copy:=FTextures.Find(Texture.Version,Position);
  if Copy=nil then
    begin
      Copy:=TCopy.Create;
      Pool:=NSAutoreleasePool.alloc.init;
      try
        Description:=MTLTextureDescriptor.texture2DDescriptorWithPixelFormat_width_height_mipmapped(
          MTLPixelFormatBGRA8Unorm,Texture.Width,Texture.Height,Texture.LevelCount>1);
        Description.setMipmapLevelCount(Texture.LevelCount);
        Description.setUsage(MTLTextureUsageShaderRead);
        Copy.Texture:=FDevice.newTextureWithDescriptor(Description);
      finally
        Pool.release;
      end;
      if Copy.Texture=nil then
        begin
          Copy.Free;
          Check(False,'no memory for a texture');
        end;
      Copy.Version:=Texture.Version;
      W:=Texture.Width;
      H:=Texture.Height;
      for L:=0 to Texture.LevelCount-1 do
        begin
          Copy.Texture.replaceRegion_mipmapLevel_withBytes_bytesPerRow(MTLRegionMake2D(0,0,W,H),L,
            Texture.LevelPixels[L],W*4);
          W:=Max(W div 2,1);
          H:=Max(H div 2,1);
        end;
      FTextures.Insert(Position,Copy);
    end;
  Copy.LastFrame:=FFrameNumber;
  Result:=Copy.Texture;
end;

{ ---------------------------------------------------------------------
  Setup
  ---------------------------------------------------------------------}

class function TMetalRenderer.Available : Boolean;
var
  D : MTLDeviceProtocol;
begin
  D:=MTLCreateSystemDefaultDevice;
  Result:=Assigned(D);
  if Result then
    D.release;
end;


procedure TMetalRenderer.Start;
const
  White : LongWord = $FFFFFFFF;
var
  Pool : NSAutoreleasePool;
  Error : NSError;
  Depth : MTLDepthStencilDescriptor;
  Sampler : MTLSamplerDescriptor;
  Texture : MTLTextureDescriptor;
begin
  { Apple's libraries calculate with infinities and other special numbers }
  SetExceptionMask([exInvalidOp,exDenormalized,exZeroDivide,exOverflow,exUnderflow,exPrecision]);
  FSamples:=1;
  Pool:=NSAutoreleasePool.alloc.init;
  try
    FDevice:=MTLCreateSystemDefaultDevice;
    Check(Assigned(FDevice),'there is no graphics chip that it can use');
    FQueue:=FDevice.newCommandQueue;
    Check(Assigned(FQueue),'no command queue');
    Error:=nil;
    FLibrary:=FDevice.newLibraryWithSource_options_error(NSString.stringWithUTF8String(Shader),nil,@Error);
    Check(Assigned(FLibrary),'the shader',Error);

    Depth:=MTLDepthStencilDescriptor.alloc.init.autorelease;
    Depth.setDepthCompareFunction(MTLCompareFunctionGreater);
    Depth.setDepthWriteEnabled(True);
    FDepthState:=FDevice.newDepthStencilStateWithDescriptor(Depth);

    Sampler:=MTLSamplerDescriptor.alloc.init.autorelease;
    Sampler.setMinFilter(MTLSamplerMinMagFilterLinear);
    Sampler.setMagFilter(MTLSamplerMinMagFilterLinear);
    { like softrender }
    Sampler.setMipFilter(MTLSamplerMipFilterNearest);
    Sampler.setSAddressMode(MTLSamplerAddressModeRepeat);
    Sampler.setTAddressMode(MTLSamplerAddressModeRepeat);
    FSampler:=FDevice.newSamplerStateWithDescriptor(Sampler);

    Texture:=MTLTextureDescriptor.texture2DDescriptorWithPixelFormat_width_height_mipmapped(
      MTLPixelFormatBGRA8Unorm,1,1,False);
    FPlainTexture:=FDevice.newTextureWithDescriptor(Texture);
    Check(Assigned(FDepthState) and Assigned(FSampler) and Assigned(FPlainTexture),'no memory');
    FPlainTexture.replaceRegion_mipmapLevel_withBytes_bytesPerRow(MTLRegionMake2D(0,0,1,1),0,@White,4);
    MakePipeline;
  finally
    Pool.release;
  end;
end;


procedure TMetalRenderer.MakePipeline;
var
  Pool : NSAutoreleasePool;
  Error : NSError;
  Description : MTLRenderPipelineDescriptor;
  Pipeline : MTLRenderPipelineStateProtocol;
begin
  Pool:=NSAutoreleasePool.alloc.init;
  try
    Description:=MTLRenderPipelineDescriptor.alloc.init.autorelease;
    Description.setVertexFunction(MTLFunctionProtocol(FLibrary.newFunctionWithName(NSStr('corner')).autorelease));
    Description.setFragmentFunction(MTLFunctionProtocol(FLibrary.newFunctionWithName(NSStr('pixel')).autorelease));
    Description.colorAttachments.objectAtIndexedSubscript(0).setPixelFormat(MTLPixelFormatBGRA8Unorm);
    Description.setDepthAttachmentPixelFormat(MTLPixelFormatDepth32Float);
    Description.setRasterSampleCount(FSamples);
    Error:=nil;
    Pipeline:=FDevice.newRenderPipelineStateWithDescriptor_error(Description,@Error);
    Check(Assigned(Pipeline),'the pipeline',Error);
    if Assigned(FPipeline) then
      FPipeline.release;
    FPipeline:=Pipeline;
  finally
    Pool.release;
  end;
end;


{ The depth buffer and, without a window, the picture }
procedure TMetalRenderer.MakeTargets;

  procedure Drop(var Texture : MTLTextureProtocol);
  begin
    if Assigned(Texture) then
      Texture.release;
    Texture:=nil;
  end;

  function Make(Format,Usage : NSUInteger;ASamples : Integer;Temporary : Boolean) : MTLTextureProtocol;
  var
    Description : MTLTextureDescriptor;
  begin
    Description:=MTLTextureDescriptor.texture2DDescriptorWithPixelFormat_width_height_mipmapped(
      Format,FWidth,FHeight,False);
    Description.setUsage(Usage);
    { Apple's chips draw in tiles: what isn't needed later takes no memory at all }
    if Temporary and FDevice.supportsFamily(MTLGPUFamilyApple1) then
      Description.setStorageMode(MTLStorageModeMemoryless)
    else
      Description.setStorageMode(MTLStorageModePrivate);
    if ASamples>1 then
      begin
        Description.setTextureType(MTLTextureType2DMultisample);
        Description.setSampleCount(ASamples);
      end;
    Result:=FDevice.newTextureWithDescriptor(Description);
    Check(Assigned(Result),'no memory for the picture');
  end;

var
  Pool : NSAutoreleasePool;
begin
  if Assigned(FDepth) and (FTargetWidth=FWidth) and (FTargetHeight=FHeight) then
    exit;
  Pool:=NSAutoreleasePool.alloc.init;
  try
    Drop(FDepth);
    Drop(FSampled);
    FTargetWidth:=FWidth;
    FTargetHeight:=FHeight;
    if (FLayer=nil) and (FPicture=nil) then
      FPicture:=Make(MTLPixelFormatBGRA8Unorm,MTLTextureUsageRenderTarget,1,False);
    if FSamples>1 then
      FSampled:=Make(MTLPixelFormatBGRA8Unorm,MTLTextureUsageRenderTarget,FSamples,True);
    FDepth:=Make(MTLPixelFormatDepth32Float,MTLTextureUsageRenderTarget,FSamples,True);
  finally
    Pool.release;
  end;
end;


constructor TMetalRenderer.Create(AWidth,AHeight : Integer);
begin
  inherited Create(AWidth,AHeight);
  Start;
end;


constructor TMetalRenderer.CreateWindow(const Title : String;AWidth,AHeight : Integer);
var
  Pool : NSAutoreleasePool;
  Style : NSUInteger;
begin
  inherited Create(AWidth,AHeight);
  Start;
  Pool:=NSAutoreleasePool.alloc.init;
  try
    NSApplication.sharedApplication.setActivationPolicy(NSApplicationActivationPolicyRegular);
    NSApp.finishLaunching;
    Style:=NSTitledWindowMask or NSClosableWindowMask or NSMiniaturizableWindowMask or NSResizableWindowMask;
    FWindow:=NSWindow.alloc.initWithContentRect_styleMask_backing_defer(
      NSMakeRect(0,0,AWidth,AHeight),Style,NSBackingStoreBuffered,False);
    FWindow.setReleasedWhenClosed(False);
    FWindow.setTitle(NSStr(Title));
    FLayer:=CAMetalLayer.alloc.init;
    FLayer.setDevice(FDevice);
    FLayer.setPixelFormat(MTLPixelFormatBGRA8Unorm);
    FLayer.setOpaque(True);
    { in this order: a view that shows a layer of the program }
    FWindow.contentView.setLayer(FLayer);
    FWindow.contentView.setWantsLayer(True);
    FWindow.center;
    FWindow.makeKeyAndOrderFront(nil);
    NSApp.activateIgnoringOtherApps(True);
    FitToWindow;
  finally
    Pool.release;
  end;
end;


destructor TMetalRenderer.Destroy;
var
  I,J : Integer;

  procedure Drop(const Item : NSObjectProtocol);
  begin
    if Assigned(Item) then
      Item.release;
  end;

begin
  for I:=0 to FramesInWork-1 do
    begin
      if Assigned(FFrames[I].Commands) then
        begin
          FFrames[I].Commands.waitUntilCompleted;
          FFrames[I].Commands.release;
        end;
      for J:=0 to High(FFrames[I].Memory) do
        Drop(FFrames[I].Memory[J].Buffer);
    end;
  FMeshes.Clean(High(Int64));
  FTextures.Clean(High(Int64));
  Drop(FPixelBuffer);
  Drop(FPicture);
  Drop(FDepth);
  Drop(FSampled);
  Drop(FPlainTexture);
  Drop(FSampler);
  Drop(FDepthState);
  Drop(FPipeline);
  Drop(FLibrary);
  Drop(FQueue);
  if Assigned(FWindow) then
    begin
      FWindow.close;
      FWindow.release;
    end;
  if Assigned(FLayer) then
    FLayer.release;
  Drop(FDevice);
  inherited Destroy;
end;


procedure TMetalRenderer.SetSamples(AValue : Integer);
var
  Old : Integer;
begin
  if AValue=FSamples then
    exit;
  if FInFrame then
    raise EMetalRender.Create('Samples can''t be changed between BeginFrame and EndFrame');
  if (AValue<>1) and (AValue<>4) then
    raise EMetalRender.Create('Samples has to be 1 or 4');
  Old:=FSamples;
  FSamples:=AValue;
  try
    MakePipeline;
  except
    FSamples:=Old;
    raise;
  end;
  { other depth buffer }
  FTargetWidth:=0;
end;


function TMetalRenderer.GetVSync : Boolean;
begin
  Result:=Assigned(FLayer) and FLayer.displaySyncEnabled;
end;


procedure TMetalRenderer.SetVSync(AValue : Boolean);
begin
  if Assigned(FLayer) then
    FLayer.setDisplaySyncEnabled(AValue);
end;


function TMetalRenderer.GetDeviceName : String;
var
  Pool : NSAutoreleasePool;
begin
  Pool:=NSAutoreleasePool.alloc.init;
  Result:=FDevice.name.UTF8String;
  Pool.release;
end;

{ ---------------------------------------------------------------------
  The window
  ---------------------------------------------------------------------}

procedure TMetalRenderer.FitToWindow;
var
  Size : NSSize;
  Scale : CGFloat;
begin
  Size:=FWindow.contentView.bounds.size;
  Scale:=FWindow.backingScaleFactor;
  FWidth:=Max(Round(Size.width*Scale),1);
  FHeight:=Max(Round(Size.height*Scale),1);
  FLayer.setContentsScale(Scale);
  FLayer.setDrawableSize(NSMakeSize(FWidth,FHeight));
end;


function TMetalRenderer.HandleEvents : Boolean;
const
  EscapeKey = 53;
var
  Pool : NSAutoreleasePool;
  Event : NSEvent;
begin
  if FWindow=nil then
    exit(True);
  if FInFrame then
    raise EMetalRender.Create('HandleEvents has to be called before BeginFrame');
  Pool:=NSAutoreleasePool.alloc.init;
  try
    repeat
      Event:=NSApp.nextEventMatchingMask_untilDate_inMode_dequeue(NSUInteger(NSAnyEventMask),nil,
        NSDefaultRunLoopMode,True);
      if Event=nil then
        break;
      if Event.type_<>NSKeyDown then
        NSApp.sendEvent(Event)
      else if Event.keyCode=EscapeKey then
        FWindow.close;
    until False;
    Result:=FWindow.isVisible or FWindow.isMiniaturized or NSApp.isHidden;
    if Result then
      FitToWindow;
  finally
    Pool.release;
  end;
end;

{ ---------------------------------------------------------------------
  Drawing
  ---------------------------------------------------------------------}

procedure TMetalRenderer.WaitFor(Nr : Integer);
var
  Commands : MTLCommandBufferProtocol;
  Pool : NSAutoreleasePool;
begin
  Commands:=FFrames[Nr].Commands;
  if Commands=nil then
    exit;
  FFrames[Nr].Commands:=nil;
  Pool:=NSAutoreleasePool.alloc.init;
  try
    Commands.waitUntilCompleted;
    Check(Commands.status=MTLCommandBufferStatusCompleted,'a frame failed',Commands.error);
    FGpuTime:=Commands.GPUEndTime-Commands.GPUStartTime;
  finally
    Commands.release;
    Pool.release;
  end;
end;


procedure TMetalRenderer.Finish;
var
  I : Integer;
begin
  { the oldest first }
  for I:=1 to FramesInWork do
    WaitFor((FFrame+I) mod FramesInWork);
end;


procedure TMetalRenderer.BeginFrame(Background : LongWord);
var
  I : Integer;
  Total : PtrUInt;
begin
  if FInFrame then
    raise EMetalRender.Create('EndFrame is missing');
  FFrame:=(FFrame+1) mod FramesInWork;
  WaitFor(FFrame);
  Inc(FFrameNumber);
  if FFrameNumber mod 64=0 then
    begin
      FMeshes.Clean(FFrameNumber-KeepFrames);
      FTextures.Clean(FFrameNumber-KeepFrames);
    end;
  with FFrames[FFrame] do
    begin
      { one piece that is large enough is better than several }
      if Length(Memory)>1 then
        begin
          Total:=0;
          for I:=0 to High(Memory) do
            begin
              Inc(Total,Memory[I].Size);
              Memory[I].Buffer.release;
            end;
          SetLength(Memory,1);
          Memory[0].Size:=0;
          Memory[0].Used:=0;
          Memory[0].Buffer:=FDevice.newBufferWithLength_options(Total,MTLResourceStorageModeShared);
          if Memory[0].Buffer=nil then
            begin
              SetLength(Memory,0);
              Check(False,'no memory for the instances');
            end;
          Memory[0].Start:=Memory[0].Buffer.contents;
          Memory[0].Size:=Total;
        end;
      if Length(Memory)=1 then
        Memory[0].Used:=0;
    end;
  FBackground:=Background;
  FDrawCount:=0;
  FInFrame:=True;
end;


{ Fills in Buffer, Offset and Count of Draw }
function TMetalRenderer.Allocate(Count : Integer;out Draw : TDraw) : PRenderInstance;
var
  Bytes,Size : PtrUInt;
  N : Integer;
  Buffer : MTLBufferProtocol;
begin
  Bytes:=PtrUInt(Count)*SizeOf(TRenderInstance);
  with FFrames[FFrame] do
    begin
      N:=High(Memory);
      if (N<0) or (Memory[N].Size-Memory[N].Used<Bytes) then
        begin
          Size:=FirstMemory;
          if N>=0 then
            Size:=Memory[N].Size*2;
          if Size<Bytes then
            Size:=Bytes;
          Buffer:=FDevice.newBufferWithLength_options(Size,MTLResourceStorageModeShared);
          Check(Assigned(Buffer),'no memory for the instances');
          Inc(N);
          SetLength(Memory,N+1);
          Memory[N].Buffer:=Buffer;
          Memory[N].Start:=Buffer.contents;
          Memory[N].Size:=Size;
          Memory[N].Used:=0;
        end;
      Draw:=Default(TDraw);
      Draw.Buffer:=Memory[N].Buffer;
      Draw.Offset:=Memory[N].Used;
      Draw.Count:=Count;
      Result:=PRenderInstance(Memory[N].Start+Memory[N].Used);
      Inc(Memory[N].Used,Bytes);
    end;
end;


function TMetalRenderer.AddDraw(const Draw : TDraw) : Integer;
begin
  Result:=FDrawCount;
  if Result=Length(FDraws) then
    SetLength(FDraws,Result*2+64);
  FDraws[Result]:=Draw;
  Inc(FDrawCount);
end;


procedure TMetalRenderer.DrawMesh(Mesh : TSoftMesh;const Model : Tmatrix4_single;const Material : TSoftMaterial);
var
  Copy : TCopy;
  Texture : MTLTextureProtocol;
  Mirrored : Boolean;
  I : Integer;
  Draw : TDraw;
  B : ^TBatch;
begin
  NeedFrame;
  if (Mesh.VertexCount=0) or (Mesh.TriangleCount=0) then
    exit;
  Copy:=MeshCopy(Mesh);
  Texture:=TextureCopy(Material.Texture);
  with Model do
    Mirrored:=data[0,0]*(data[1,1]*data[2,2]-data[1,2]*data[2,1])-
              data[0,1]*(data[1,0]*data[2,2]-data[1,2]*data[2,0])+
              data[0,2]*(data[1,0]*data[2,1]-data[1,1]*data[2,0])<0;
  I:=0;
  while (I<Copy.BatchCount) and ((Copy.Batches[I].Texture<>Texture) or
        (Copy.Batches[I].TwoSided<>Material.TwoSided) or (Copy.Batches[I].Mirrored<>Mirrored)) do
    Inc(I);
  if I=Copy.BatchCount then
    begin
      if I=Length(Copy.Batches) then
        SetLength(Copy.Batches,I*2+1);
      Copy.Batches[I]:=Default(TBatch);
      Copy.Batches[I].Texture:=Texture;
      Copy.Batches[I].TwoSided:=Material.TwoSided;
      Copy.Batches[I].Mirrored:=Mirrored;
      Inc(Copy.BatchCount);
    end;
  B:=@Copy.Batches[I];
  if B^.Left=0 then
    begin
      { another draw call, each for twice as many as the last }
      if B^.Size=0 then
        B^.Size:=4
      else if B^.Size<4096 then
        B^.Size:=B^.Size*2;
      B^.Next:=Allocate(B^.Size,Draw);
      B^.Left:=B^.Size;
      Draw.Mesh:=Copy;
      Draw.Texture:=Texture;
      Draw.TwoSided:=Material.TwoSided;
      Draw.Mirrored:=Mirrored;
      Draw.Count:=0;
      B^.Draw:=AddDraw(Draw);
    end;
  B^.Next^.SetModel(Model);
  B^.Next^.Red:=Material.Red;
  B^.Next^.Green:=Material.Green;
  B^.Next^.Blue:=Material.Blue;
  B^.Next^.Specular:=Material.Specular;
  Inc(B^.Next);
  Dec(B^.Left);
  Inc(FDraws[B^.Draw].Count);
end;


function TMetalRenderer.AllocInstances(Count : Integer) : PRenderInstance;
var
  Draw : TDraw;
begin
  NeedFrame;
  if Count<0 then
    raise EMetalRender.Create('The number of instances must not be negative');
  Result:=Allocate(Max(Count,1),Draw);
end;


procedure TMetalRenderer.DrawInstances(Mesh : TSoftMesh;Instances : PRenderInstance;Count : Integer;
  Texture : TSoftTexture;TwoSided : Boolean);
var
  Draw : TDraw;
  I : Integer;
  P : PRenderInstance;
  M : PSingle;
begin
  NeedFrame;
  if (Count<=0) or (Mesh.VertexCount=0) or (Mesh.TriangleCount=0) then
    exit;
  Draw:=Default(TDraw);
  with FFrames[FFrame] do
    for I:=0 to High(Memory) do
      if (PByte(Instances)>=Memory[I].Start) and (PByte(Instances)<Memory[I].Start+Memory[I].Used) then
        begin
          Draw.Buffer:=Memory[I].Buffer;
          Draw.Offset:=PByte(Instances)-Memory[I].Start;
          Draw.Count:=Count;
          break;
        end;
  if Draw.Buffer=nil then
    begin
      P:=Allocate(Count,Draw);
      Move(Instances^,P^,PtrUInt(Count)*SizeOf(TRenderInstance));
    end;
  Draw.Mesh:=MeshCopy(Mesh);
  Draw.Texture:=TextureCopy(Texture);
  Draw.TwoSided:=TwoSided;
  M:=@Instances^.Model[0];
  Draw.Mirrored:=M[0]*(M[5]*M[10]-M[6]*M[9])-M[1]*(M[4]*M[10]-M[6]*M[8])+M[2]*(M[4]*M[9]-M[5]*M[8])<0;
  AddDraw(Draw);
end;


procedure TMetalRenderer.EndFrame;
var
  Pool : NSAutoreleasePool;
  Drawable : CAMetalDrawableProtocol;
  Target : MTLTextureProtocol;
  Pass : MTLRenderPassDescriptor;
  Commands : MTLCommandBufferProtocol;
  Encoder : MTLRenderCommandEncoderProtocol;
  Data : TFrameData;
  I,J : Integer;
  Cull,OldCull : Integer;
  Mesh : TCopy;
  Texture : MTLTextureProtocol;
begin
  NeedFrame;
  FInFrame:=False;
  FDrawCalls:=FDrawCount;
  Pool:=NSAutoreleasePool.alloc.init;
  try
    MakeTargets;
    FPixelsValid:=False;
    Drawable:=nil;
    if Assigned(FLayer) then
      begin
        Drawable:=FLayer.nextDrawable;
        { happens if the window can't be seen }
        if Drawable=nil then
          exit;
        Target:=Drawable.texture;
        { the window has another size since HandleEvents }
        if (Target.width<>FWidth) or (Target.height<>FHeight) then
          exit;
      end
    else
      Target:=FPicture;

    Pass:=MTLRenderPassDescriptor.renderPassDescriptor;
    with Pass.colorAttachments.objectAtIndexedSubscript(0) do
      begin
        setLoadAction(MTLLoadActionClear);
        setClearColor(MTLClearColorMake(((FBackground shr 16) and $FF)/255,((FBackground shr 8) and $FF)/255,
          (FBackground and $FF)/255,0));
        if FSamples>1 then
          begin
            setTexture(FSampled);
            setResolveTexture(Target);
            setStoreAction(MTLStoreActionMultisampleResolve);
          end
        else
          begin
            setTexture(Target);
            setStoreAction(MTLStoreActionStore);
          end;
      end;
    with Pass.depthAttachment do
      begin
        setTexture(FDepth);
        setLoadAction(MTLLoadActionClear);
        setStoreAction(MTLStoreActionDontCare);
        setClearDepth(0);
      end;

    for I:=0 to 3 do
      for J:=0 to 3 do
        Data.View[I*4+J]:=View.data[J,I];
    Data.LightX:=View.data[0,0]*Light.data[0]+View.data[0,1]*Light.data[1]+View.data[0,2]*Light.data[2];
    Data.LightY:=View.data[1,0]*Light.data[0]+View.data[1,1]*Light.data[1]+View.data[1,2]*Light.data[2];
    Data.LightZ:=View.data[2,0]*Light.data[0]+View.data[2,1]*Light.data[1]+View.data[2,2]*Light.data[2];
    Data.Ambient:=Ambient;
    Data.ScaleY:=Cos(FieldOfView/2)/Sin(FieldOfView/2);
    Data.ScaleX:=Data.ScaleY*FHeight/FWidth;
    Data.NearPlane:=Self.NearPlane;
    Data.Unused:=0;

    Commands:=FQueue.commandBuffer;
    Check(Assigned(Commands),'no command buffer');
    Encoder:=Commands.renderCommandEncoderWithDescriptor(Pass);
    Check(Assigned(Encoder),'no command encoder');
    Encoder.setRenderPipelineState(FPipeline);
    Encoder.setDepthStencilState(FDepthState);
    Encoder.setVertexBytes_length_atIndex(@Data,SizeOf(Data),2);
    Encoder.setFragmentSamplerState_atIndex(FSampler,0);
    Mesh:=nil;
    Texture:=nil;
    OldCull:=-1;
    for I:=0 to FDrawCount-1 do
      begin
        if FDraws[I].Mesh<>Mesh then
          begin
            Mesh:=FDraws[I].Mesh;
            Encoder.setVertexBuffer_offset_atIndex(Mesh.Buffer,0,0);
          end;
        if FDraws[I].Texture<>Texture then
          begin
            Texture:=FDraws[I].Texture;
            Encoder.setFragmentTexture_atIndex(Texture,0);
          end;
        Cull:=Ord(FDraws[I].Mirrored)+2*Ord(FDraws[I].TwoSided);
        if Cull<>OldCull then
          begin
            OldCull:=Cull;
            if FDraws[I].Mirrored then
              Encoder.setFrontFacingWinding(MTLWindingClockwise)
            else
              Encoder.setFrontFacingWinding(MTLWindingCounterClockwise);
            if FDraws[I].TwoSided then
              Encoder.setCullMode(MTLCullModeNone)
            else
              Encoder.setCullMode(MTLCullModeBack);
          end;
        Encoder.setVertexBuffer_offset_atIndex(FDraws[I].Buffer,FDraws[I].Offset,1);
        Encoder.drawIndexedPrimitives_indexCount_indexType_indexBuffer_indexBufferOffset_instanceCount(
          MTLPrimitiveTypeTriangle,Mesh.IndexCount,MTLIndexTypeUInt32,Mesh.Buffer,Mesh.IndexStart,FDraws[I].Count);
      end;
    Encoder.endEncoding;
    if Assigned(Drawable) then
      Commands.presentDrawable(Drawable);
    Commands.commit;
    FFrames[FFrame].Commands:=MTLCommandBufferProtocol(Commands.retain);
  finally
    Pool.release;
  end;
end;


function TMetalRenderer.GetPixels : PLongWord;
var
  Pool : NSAutoreleasePool;
  Commands : MTLCommandBufferProtocol;
  Encoder : MTLBlitCommandEncoderProtocol;
begin
  if Assigned(FLayer) then
    raise EMetalRender.Create('The pixels of a window can''t be read');
  if FInFrame then
    raise EMetalRender.Create('EndFrame is missing');
  if not FPixelsValid then
    begin
      Finish;
      Pool:=NSAutoreleasePool.alloc.init;
      try
        MakeTargets;
        if FPixelBuffer=nil then
          FPixelBuffer:=FDevice.newBufferWithLength_options(NSUInteger(FWidth)*FHeight*4,MTLResourceStorageModeShared);
        Check(Assigned(FPixelBuffer),'no memory for the pixels');
        Commands:=FQueue.commandBuffer;
        Encoder:=Commands.blitCommandEncoder;
        Encoder.copyFromTexture_sourceSlice_sourceLevel_sourceOrigin_sourceSize_toBuffer_destinationOffset_destinationBytesPerRow_destinationBytesPerImage(
          FPicture,0,0,MTLOriginMake(0,0,0),MTLSizeMake(FWidth,FHeight,1),FPixelBuffer,0,
          NSUInteger(FWidth)*4,NSUInteger(FWidth)*FHeight*4);
        Encoder.endEncoding;
        Commands.commit;
        Commands.waitUntilCompleted;
        Check(Commands.status=MTLCommandBufferStatusCompleted,'reading the pixels',Commands.error);
      finally
        Pool.release;
      end;
      FPixelsValid:=True;
    end;
  Result:=FPixelBuffer.contents;
end;

end.
