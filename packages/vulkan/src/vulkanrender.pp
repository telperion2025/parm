{
    This file is part of the Free Component Library.
    Copyright (c) 2027 by the PARMA developers

    A 3D renderer that draws with the graphics chip, through Vulkan.

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

 **********************************************************************}
{
  TVulkanRenderer has the same methods as all TRenderer3D, see the unit softrender,
  which also has the meshes, textures and matrices:

    R:=TVulkanRenderer.CreateWindow('Title',1280,720);
    while R.HandleEvents do
      begin
        R.View:=LookAt(Vec3(0,2,5),Vec3(0,0,0),Vec3(0,1,0));
        R.BeginFrame($203040);
        R.DrawMesh(Mesh,RotationY(0.5),Material(1,1,1));
        R.EndFrame;
      end;

  Create draws without a window; the picture is in Pixels. CreateWindow works where
  there is an X server. CreateForSurface draws into the windows of other libraries.

  Needs Vulkan 1.0 and nothing optional. Nothing is linked: without Vulkan, creating
  a renderer raises EVulkan. All renderers of a program have to be used by one thread.

  How it works: meshes and textures are copied to the memory of the graphics chip
  when they are drawn for the first time, and found by their Version afterwards.
  DrawMesh only notes the matrix and the colour. EndFrame draws everything with the
  same mesh, texture and sides in one call, as instances.
}
{$IFNDEF FPC_DOTTEDUNITS}
unit vulkanrender;
{$ENDIF FPC_DOTTEDUNITS}

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$pointermath on}
{$macro on}
{$ifdef windows}
  {$define VKAPI:=stdcall}
{$else}
  {$define VKAPI:=cdecl}
{$endif}

interface

{$IFDEF FPC_DOTTEDUNITS}
uses
  System.SysUtils, System.Classes, System.Matrix, System.SoftRender, Api.Vulkan;
{$ELSE FPC_DOTTEDUNITS}
uses
  SysUtils, Classes, matrix, softrender, vulkan;
{$ENDIF FPC_DOTTEDUNITS}

const
  { Pictures that the processor can prepare while the graphics chip still draws }
  FramesInFlight = 2;

type
  EVulkan = class(ESoftRender);

  { Returns the surface for a window, made with one of the vkCreate...SurfaceKHR functions }
  TCreateSurface = function(Instance : TVkInstance) : TVkSurfaceKHR of object;

  { A part of a large piece of the graphics chip's memory }
  TVulkanMemory = record
    Block : TObject;
    Memory : TVkDeviceMemory;
    Offset,Size : TVkDeviceSize;
  end;

  TVulkanRenderer = class(TRenderer3D)
  private type
    { a buffer that is always mapped }
    TArenaChunk = record
      Buffer : TVkBuffer;
      Memory : TVkDeviceMemory;
      Data : PByte;
      Size,Used : SizeUInt;
    end;
    TFrame = record
      Pool : TVkCommandPool;
      Commands : TVkCommandBuffer;
      Done : TVkFence;
      ImageReady : TVkSemaphore;
      { instances, and corners and texels on the way to the graphics chip }
      Chunks : array of TArenaChunk;
    end;
    TTextureCopy = class
      Version : QWord;
      LastUse : QWord;
      Image : TVkImage;
      View : TVkImageView;
      Memory : TVulkanMemory;
      Pool : TVkDescriptorPool;
      Descriptors : TVkDescriptorSet;
    end;
    TMeshCopy = class;
    { What one call draws }
    TBatch = record
      Mesh : TMeshCopy;
      Texture : TTextureCopy;
      { which triangles are left out: see Pipelines }
      Side : Integer;
      { of DrawInstances, otherwise VK_NULL_HANDLE }
      Buffer : TVkBuffer;
      Offset : TVkDeviceSize;
      { of DrawMesh }
      Instances : array of TRenderInstance;
      Count : Integer;
      { of the same mesh, or -1 }
      Next : Integer;
    end;
    TMeshCopy = class
      Version : QWord;
      LastUse : QWord;
      Buffer : TVkBuffer;
      Memory : TVulkanMemory;
      IndexOffset : TVkDeviceSize;
      IndexCount : Integer;
      { in the picture number LastUse }
      FirstBatch : Integer;
    end;
    { the copies by their version }
    TCopies = record
      Keys : array of QWord;
      Items : array of TObject;
      Count : Integer;
      function Find(Key : QWord) : TObject;
      procedure Add(Key : QWord;Item : TObject);
      { without the ones that are nil }
      procedure Rebuild(NewSize : Integer);
    end;
    TTarget = record
      Image : TVkImage;
      View : TVkImageView;
      Framebuffer : TVkFramebuffer;
      { it is finished and can be shown }
      Finished : TVkSemaphore;
    end;
    TConstants = packed record
      View : array[0..2,0..3] of Single;
      ScaleX,ScaleY,NearPlane,Ambient : Single;
      Light : array[0..3] of Single;
    end;
  private
    FDeviceName : String;
    FGPU : TVkPhysicalDevice;
    FMemoryProperties : TVkPhysicalDeviceMemoryProperties;
    FFamily : LongWord;
    FDevice : TVkDevice;
    FQueue : TVkQueue;
    FInstanceUsed : Boolean;
    FSurface : TVkSurfaceKHR;
    FWindow : TObject;
    FSwapchain : TVkSwapchainKHR;
    FFormat,FDepthFormat : TVkFormat;
    FTargets : array of TTarget;
    FTarget : LongWord;
    FTargetMemory,FDepthMemory : TVulkanMemory;
    FDepth : TVkImage;
    FDepthView : TVkImageView;
    FNewSize,FVSync : Boolean;
    FRenderPass : TVkRenderPass;
    FSetLayout : TVkDescriptorSetLayout;
    FLayout : TVkPipelineLayout;
    FSampler : TVkSampler;
    { 0: both sides are drawn, 1: only the front, 2: only the front of mirrored meshes }
    FPipelines : array[0..2] of TVkPipeline;
    FPools : array of TVkDescriptorPool;
    FBlocks : TList;
    FFrames : array[0..FramesInFlight-1] of TFrame;
    FFrame : Integer;
    { counts from 1 on }
    FFrameNumber : QWord;
    FBackground : LongWord;
    FMeshes,FTextures : TCopies;
    FWhite : TSoftTexture;
    FBatches : array of TBatch;
    FBatchCount : Integer;
    FUploads : Boolean;
    FPicture : array of LongWord;
    FPictureRead : Boolean;
    FDrawCalls : Integer;
    procedure Init;
    procedure ChooseDevice;
    procedure CreateDevice;
    procedure CreateFixedObjects;
    procedure CreatePipelines;
    procedure CreateFrames;
    procedure CreateTargets;
    procedure CreateSwapchain;
    procedure DestroyTargets;
    procedure DestroyEverything;
    procedure SetVSync(AValue : Boolean);
    function FindMemoryType(Bits : LongWord;Flags : TVkMemoryPropertyFlags) : Integer;
    function GetMemory(const Needs : TVkMemoryRequirements;Linear : Boolean) : TVulkanMemory;
    procedure ReleaseMemory(var M : TVulkanMemory);
    procedure CreateBuffer(Size : TVkDeviceSize;Usage : TVkBufferUsageFlags;
      Flags,Wanted : TVkMemoryPropertyFlags;out Chunk : TArenaChunk);
    procedure DestroyBuffer(var Chunk : TArenaChunk);
    procedure CreateImage(AWidth,AHeight,Levels : LongWord;Format : TVkFormat;Usage : TVkImageUsageFlags;
      out Image : TVkImage;out Memory : TVulkanMemory);
    function CreateImageView(Image : TVkImage;Format : TVkFormat;Aspect : TVkImageAspectFlags;Levels : LongWord) : TVkImageView;
    { Memory until the graphics chip has finished this picture }
    function Allocate(Size : SizeUInt;out Buffer : TVkBuffer;out Offset : TVkDeviceSize) : Pointer;
    procedure ResetChunks(var Frame : TFrame);
    function GetMesh(Mesh : TSoftMesh) : TMeshCopy;
    function GetTexture(Texture : TSoftTexture) : TTextureCopy;
    procedure FreeMesh(M : TMeshCopy);
    procedure FreeTexture(T : TTextureCopy);
    procedure FreeUnused;
    function AddBatch(Mesh : TMeshCopy;Texture : TTextureCopy;Side : Integer) : Integer;
    procedure RecordPicture;
    procedure Wait;
  protected
    function GetPixels : PLongWord;override;
  public
    constructor Create(AWidth,AHeight : Integer);override;
    constructor CreateWindow(const Title : String;AWidth,AHeight : Integer);override;
    { For a window of another library, such as one of SDL or GLFW. The renderer destroys
      the surface. Resize has to be called when the size of the window has changed. }
    constructor CreateForSurface(CreateSurface : TCreateSurface;AWidth,AHeight : Integer);
    destructor Destroy;override;
    procedure Resize(AWidth,AHeight : Integer);
    procedure BeginFrame(Background : LongWord);override;
    procedure DrawMesh(Mesh : TSoftMesh;const Model : Tmatrix4_single;const Material : TSoftMaterial);override;
    function AllocInstances(Count : Integer) : PRenderInstance;override;
    procedure DrawInstances(Mesh : TSoftMesh;Instances : PRenderInstance;Count : Integer;
      Texture : TSoftTexture = nil;TwoSided : Boolean = False);override;
    procedure EndFrame;override;
    function HandleEvents : Boolean;override;
    { The graphics chip }
    property DeviceName : String read FDeviceName;
    { Waits for the screen, so that pictures are shown whole and not faster than it can
      show them. True at first. }
    property VSync : Boolean read FVSync write SetVSync;
    { Calls of the last picture, after EndFrame }
    property DrawCalls : Integer read FDrawCalls;
  end;

var
  { A part of the name of the graphics chip to use. If it's empty or there is none
    like this, separate graphics chips are preferred }
  VulkanDevice : String = '';
  { Checks every call, and writes mistakes to the standard error output. Needs the
    layer VK_LAYER_KHRONOS_validation. To be set before the first renderer is created }
  VulkanValidation : Boolean = False;
  { Number of mistakes so far }
  VulkanMistakes : Integer = 0;

implementation

{$IFDEF FPC_DOTTEDUNITS}
uses
  System.DynLibs, System.Math;
{$ELSE FPC_DOTTEDUNITS}
uses
  dynlibs, math;
{$ENDIF FPC_DOTTEDUNITS}

{$i vkshaders.inc}
{$i vkwindow.inc}

const
  ColorFormat = VK_FORMAT_B8G8R8A8_UNORM;
  MemoryBlockSize = 32*1024*1024;
  ChunkSize = 1024*1024;
  TexturesPerPool = 256;
  { copies on the graphics chip that were not used for so many pictures are freed }
  KeepFrames = 60;

procedure Check(R : TVkResult;const What : String);
var
  S : String;
begin
  if R>=VK_SUCCESS then
    exit;
  case R of
    VK_ERROR_OUT_OF_HOST_MEMORY: S:='out of memory';
    VK_ERROR_OUT_OF_DEVICE_MEMORY: S:='the memory of the graphics chip is full';
    VK_ERROR_DEVICE_LOST: S:='the graphics chip has stopped working';
    VK_ERROR_SURFACE_LOST_KHR: S:='the window is gone';
    VK_ERROR_INCOMPATIBLE_DRIVER: S:='there is no driver';
    else S:='error '+IntToStr(Ord(R));
  end;
  raise EVulkan.Create(What+': '+S);
end;

{ ---------------------------------------------------------------------
  The instance, which all renderers share
  ---------------------------------------------------------------------}

var
  Instance : TVkInstance = nil;
  InstanceUsers : Integer = 0;
  Messenger : TVkDebugUtilsMessengerEXT = VK_NULL_HANDLE;

function ShowMessage(messageSeverity : TVkDebugUtilsMessageSeverityFlagBitsEXT;messageTypes : TVkDebugUtilsMessageTypeFlagsEXT;
  pCallbackData : PVkDebugUtilsMessengerCallbackDataEXT;pUserData : Pointer) : TVkBool32;VKAPI;
begin
  InterlockedIncrement(VulkanMistakes);
  WriteLn(StdErr,'Vulkan: ',pCallbackData^.pMessage);
  Result:=VK_FALSE;
end;


procedure UseInstance;
var
  Available : array of TVkExtensionProperties;
  Names : array of PAnsiChar;
  Count : LongWord;
  App : TVkApplicationInfo;
  Info : TVkInstanceCreateInfo;
  Debug : TVkDebugUtilsMessengerCreateInfoEXT;
  Layer : PAnsiChar;
  R : TVkResult;

  function Add(Name : PAnsiChar) : Boolean;
  var
    I : Integer;
  begin
    for I:=0 to Integer(Count)-1 do
      if StrComp(Available[I].extensionName,Name)=0 then
        begin
          SetLength(Names,Length(Names)+1);
          Names[High(Names)]:=Name;
          exit(True);
        end;
    Result:=False;
  end;

begin
  if Instance=nil then
    begin
      if not LoadVulkan then
        raise EVulkan.Create('Vulkan is not installed here');
      Available:=nil;
      Names:=nil;
      Count:=0;
      Check(vkEnumerateInstanceExtensionProperties(nil,@Count,nil),'Extensions of Vulkan');
      SetLength(Available,Count+1);
      Check(vkEnumerateInstanceExtensionProperties(nil,@Count,@Available[0]),'Extensions of Vulkan');
      App:=TVkApplicationInfo.Make;
      App.pEngineName:='PARMA';
      App.apiVersion:=VK_API_VERSION_1_0;
      Info:=TVkInstanceCreateInfo.Make;
      Info.pApplicationInfo:=@App;
      if Add(VK_KHR_SURFACE_EXTENSION_NAME) then
        begin
          Add(VK_KHR_XLIB_SURFACE_EXTENSION_NAME);
          Add(VK_KHR_XCB_SURFACE_EXTENSION_NAME);
          Add(VK_KHR_WAYLAND_SURFACE_EXTENSION_NAME);
          Add(VK_KHR_WIN32_SURFACE_EXTENSION_NAME);
          Add(VK_KHR_ANDROID_SURFACE_EXTENSION_NAME);
          Add(VK_EXT_METAL_SURFACE_EXTENSION_NAME);
        end;
      { without this MoltenVK is not listed }
      if Add(VK_KHR_PORTABILITY_ENUMERATION_EXTENSION_NAME) then
        Info.flags:=VK_INSTANCE_CREATE_ENUMERATE_PORTABILITY_BIT_KHR;
      Add(VK_KHR_GET_PHYSICAL_DEVICE_PROPERTIES_2_EXTENSION_NAME);
      Layer:='VK_LAYER_KHRONOS_validation';
      if VulkanValidation then
        begin
          Info.enabledLayerCount:=1;
          Info.ppEnabledLayerNames:=@Layer;
          { the layer has this extension, so it need not be listed }
          if not Add(VK_EXT_DEBUG_UTILS_EXTENSION_NAME) then
            begin
              SetLength(Names,Length(Names)+1);
              Names[High(Names)]:=VK_EXT_DEBUG_UTILS_EXTENSION_NAME;
            end;
          Debug:=TVkDebugUtilsMessengerCreateInfoEXT.Make;
          Debug.messageSeverity:=VK_DEBUG_UTILS_MESSAGE_SEVERITY_WARNING_BIT_EXT or
            VK_DEBUG_UTILS_MESSAGE_SEVERITY_ERROR_BIT_EXT;
          Debug.messageType:=VK_DEBUG_UTILS_MESSAGE_TYPE_VALIDATION_BIT_EXT or
            VK_DEBUG_UTILS_MESSAGE_TYPE_PERFORMANCE_BIT_EXT;
          Debug.pfnUserCallback:=@ShowMessage;
          Info.pNext:=@Debug;
        end;
      Info.enabledExtensionCount:=Length(Names);
      Info.ppEnabledExtensionNames:=PPAnsiChar(Names);
      R:=vkCreateInstance(@Info,nil,@Instance);
      if R<>VK_SUCCESS then
        begin
          Instance:=nil;
          UnloadVulkan;
          if R=VK_ERROR_LAYER_NOT_PRESENT then
            raise EVulkan.Create('The validation layer of Vulkan is not installed');
          Check(R,'Start of Vulkan');
        end;
      LoadVulkanInstance(Instance);
      if VulkanValidation then
        Check(vkCreateDebugUtilsMessengerEXT(Instance,@Debug,nil,@Messenger),'Validation');
    end;
  Inc(InstanceUsers);
end;


procedure ReleaseInstance;
begin
  Dec(InstanceUsers);
  if InstanceUsers>0 then
    exit;
  if Messenger<>VK_NULL_HANDLE then
    vkDestroyDebugUtilsMessengerEXT(Instance,Messenger,nil);
  Messenger:=VK_NULL_HANDLE;
  vkDestroyInstance(Instance,nil);
  Instance:=nil;
  UnloadVulkan;
end;

{ ---------------------------------------------------------------------
  Creation
  ---------------------------------------------------------------------}

constructor TVulkanRenderer.Create(AWidth,AHeight : Integer);
begin
  inherited Create(AWidth,AHeight);
  Init;
  CreateFixedObjects;
  CreateTargets;
end;


constructor TVulkanRenderer.CreateWindow(const Title : String;AWidth,AHeight : Integer);
begin
  inherited Create(AWidth,AHeight);
  {$ifdef VKWINDOW}
  FWindow:=TX11Window.Create(Title,AWidth,AHeight);
  CreateForSurface(@TX11Window(FWindow).CreateSurface,AWidth,AHeight);
  {$else}
  raise EVulkan.Create('CreateWindow needs an X server; use CreateForSurface');
  {$endif}
end;


constructor TVulkanRenderer.CreateForSurface(CreateSurface : TCreateSurface;AWidth,AHeight : Integer);
begin
  inherited Create(AWidth,AHeight);
  UseInstance;
  FInstanceUsed:=True;
  FSurface:=CreateSurface(Instance);
  if FSurface=VK_NULL_HANDLE then
    raise EVulkan.Create('There is no surface for the window');
  Init;
  CreateFixedObjects;
  CreateTargets;
end;


procedure TVulkanRenderer.Init;
begin
  if not FInstanceUsed then
    UseInstance;
  FInstanceUsed:=True;
  FVSync:=True;
  FBlocks:=TList.Create;
  FWhite:=TSoftTexture.Create(1,1);
  FWhite[0,0]:=$FFFFFF;
  FWhite.Update;
  ChooseDevice;
  CreateDevice;
end;


destructor TVulkanRenderer.Destroy;
begin
  if Assigned(FDevice) then
    begin
      vkDeviceWaitIdle(FDevice);
      DestroyEverything;
    end;
  if FSurface<>VK_NULL_HANDLE then
    vkDestroySurfaceKHR(Instance,FSurface,nil);
  FWindow.Free;
  FWhite.Free;
  FBlocks.Free;
  if FInstanceUsed then
    ReleaseInstance;
  inherited Destroy;
end;


procedure TVulkanRenderer.ChooseDevice;
var
  List : array of TVkPhysicalDevice;
  Families : array of TVkQueueFamilyProperties;
  Count,Number : LongWord;
  P : TVkPhysicalDeviceProperties;
  I,J,Points,Best : Integer;
  Supported : TVkBool32;
begin
  Count:=0;
  List:=nil;
  Families:=nil;
  Check(vkEnumeratePhysicalDevices(Instance,@Count,nil),'Search for graphics chips');
  SetLength(List,Count+1);
  Check(vkEnumeratePhysicalDevices(Instance,@Count,@List[0]),'Search for graphics chips');
  Best:=-1;
  for I:=0 to Integer(Count)-1 do
    begin
      vkGetPhysicalDeviceProperties(List[I],@P);
      case P.deviceType of
        VK_PHYSICAL_DEVICE_TYPE_DISCRETE_GPU: Points:=4;
        VK_PHYSICAL_DEVICE_TYPE_INTEGRATED_GPU: Points:=3;
        VK_PHYSICAL_DEVICE_TYPE_VIRTUAL_GPU: Points:=2;
        { drawn by the processor }
        VK_PHYSICAL_DEVICE_TYPE_CPU: Points:=0;
        else Points:=1;
      end;
      if (VulkanDevice<>'') and (Pos(LowerCase(VulkanDevice),LowerCase(P.deviceName))>0) then
        Inc(Points,10);
      if Points<=Best then
        continue;
      vkGetPhysicalDeviceQueueFamilyProperties(List[I],@Number,nil);
      SetLength(Families,Number+1);
      vkGetPhysicalDeviceQueueFamilyProperties(List[I],@Number,@Families[0]);
      for J:=0 to Integer(Number)-1 do
        begin
          if Families[J].queueFlags and VK_QUEUE_GRAPHICS_BIT=0 then
            continue;
          Supported:=VK_TRUE;
          if (FSurface<>VK_NULL_HANDLE) and
             (vkGetPhysicalDeviceSurfaceSupportKHR(List[I],J,FSurface,@Supported)<>VK_SUCCESS) then
            Supported:=VK_FALSE;
          if Supported<>VK_FALSE then
            begin
              Best:=Points;
              FGPU:=List[I];
              FFamily:=J;
              FDeviceName:=P.deviceName;
              break;
            end;
        end;
    end;
  if Best<0 then
    raise EVulkan.Create('Vulkan has found no graphics chip that can be used');
end;


procedure TVulkanRenderer.CreateDevice;
var
  Queue : TVkDeviceQueueCreateInfo;
  Info : TVkDeviceCreateInfo;
  Priority : Single;
  Names : array of PAnsiChar;
  Available : array of TVkExtensionProperties;
  Count : LongWord;
  I : Integer;
  P : TVkFormatProperties;
begin
  Names:=nil;
  Available:=nil;
  Count:=0;
  Check(vkEnumerateDeviceExtensionProperties(FGPU,nil,@Count,nil),'Extensions of the graphics chip');
  SetLength(Available,Count+1);
  Check(vkEnumerateDeviceExtensionProperties(FGPU,nil,@Count,@Available[0]),'Extensions of the graphics chip');
  for I:=0 to Integer(Count)-1 do
    { the second one is for MoltenVK, and has to be used if it's there }
    if ((FSurface<>VK_NULL_HANDLE) and (StrComp(Available[I].extensionName,VK_KHR_SWAPCHAIN_EXTENSION_NAME)=0)) or
       (StrComp(Available[I].extensionName,'VK_KHR_portability_subset')=0) then
      begin
        SetLength(Names,Length(Names)+1);
        Names[High(Names)]:=Available[I].extensionName;
      end;
  Priority:=1;
  Queue:=TVkDeviceQueueCreateInfo.Make;
  Queue.queueFamilyIndex:=FFamily;
  Queue.queueCount:=1;
  Queue.pQueuePriorities:=@Priority;
  Info:=TVkDeviceCreateInfo.Make;
  Info.queueCreateInfoCount:=1;
  Info.pQueueCreateInfos:=@Queue;
  Info.enabledExtensionCount:=Length(Names);
  Info.ppEnabledExtensionNames:=PPAnsiChar(Names);
  Check(vkCreateDevice(FGPU,@Info,nil,@FDevice),'Start of the graphics chip');
  vkGetDeviceQueue(FDevice,FFamily,0,@FQueue);
  vkGetPhysicalDeviceMemoryProperties(FGPU,@FMemoryProperties);
  { one of the two always works }
  FDepthFormat:=VK_FORMAT_D32_SFLOAT;
  vkGetPhysicalDeviceFormatProperties(FGPU,FDepthFormat,@P);
  if P.optimalTilingFeatures and VK_FORMAT_FEATURE_DEPTH_STENCIL_ATTACHMENT_BIT=0 then
    FDepthFormat:=VK_FORMAT_X8_D24_UNORM_PACK32;
end;


procedure TVulkanRenderer.CreateFixedObjects;
var
  Binding : TVkDescriptorSetLayoutBinding;
  SetInfo : TVkDescriptorSetLayoutCreateInfo;
  LayoutInfo : TVkPipelineLayoutCreateInfo;
  Range : TVkPushConstantRange;
  SamplerInfo : TVkSamplerCreateInfo;
  Formats : array of TVkSurfaceFormatKHR;
  Count : LongWord;
  Attachments : array[0..1] of TVkAttachmentDescription;
  Color,Depth : TVkAttachmentReference;
  Subpass : TVkSubpassDescription;
  Dependencies : array[0..1] of TVkSubpassDependency;
  PassInfo : TVkRenderPassCreateInfo;
  I : Integer;
begin
  FFormat:=ColorFormat;
  if FSurface<>VK_NULL_HANDLE then
    begin
      Count:=0;
      Formats:=nil;
      Check(vkGetPhysicalDeviceSurfaceFormatsKHR(FGPU,FSurface,@Count,nil),'Colours of the window');
      SetLength(Formats,Count+1);
      Check(vkGetPhysicalDeviceSurfaceFormatsKHR(FGPU,FSurface,@Count,@Formats[0]),'Colours of the window');
      FFormat:=Formats[0].format;
      for I:=Integer(Count)-1 downto 0 do
        if (Formats[I].format=VK_FORMAT_B8G8R8A8_UNORM) or (Formats[I].format=VK_FORMAT_R8G8B8A8_UNORM) then
          FFormat:=Formats[I].format;
      if FFormat=VK_FORMAT_UNDEFINED then
        FFormat:=ColorFormat;
    end;

  { the texture }
  Binding:=Default(TVkDescriptorSetLayoutBinding);
  Binding.descriptorType:=VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER;
  Binding.descriptorCount:=1;
  Binding.stageFlags:=VK_SHADER_STAGE_FRAGMENT_BIT;
  SetInfo:=TVkDescriptorSetLayoutCreateInfo.Make;
  SetInfo.bindingCount:=1;
  SetInfo.pBindings:=@Binding;
  Check(vkCreateDescriptorSetLayout(FDevice,@SetInfo,nil,@FSetLayout),'Layout of the textures');
  Range.stageFlags:=VK_SHADER_STAGE_VERTEX_BIT;
  Range.offset:=0;
  Range.size:=SizeOf(TConstants);
  LayoutInfo:=TVkPipelineLayoutCreateInfo.Make;
  LayoutInfo.setLayoutCount:=1;
  LayoutInfo.pSetLayouts:=@FSetLayout;
  LayoutInfo.pushConstantRangeCount:=1;
  LayoutInfo.pPushConstantRanges:=@Range;
  Check(vkCreatePipelineLayout(FDevice,@LayoutInfo,nil,@FLayout),'Layout of the shaders');
  SamplerInfo:=TVkSamplerCreateInfo.Make;
  SamplerInfo.magFilter:=VK_FILTER_LINEAR;
  SamplerInfo.minFilter:=VK_FILTER_LINEAR;
  SamplerInfo.mipmapMode:=VK_SAMPLER_MIPMAP_MODE_NEAREST;
  SamplerInfo.maxLod:=VK_LOD_CLAMP_NONE;
  Check(vkCreateSampler(FDevice,@SamplerInfo,nil,@FSampler),'Access to the textures');

  { clears the picture and the depths, and keeps the picture }
  FillChar(Attachments,SizeOf(Attachments),0);
  Attachments[0].format:=FFormat;
  Attachments[0].samples:=VK_SAMPLE_COUNT_1_BIT;
  Attachments[0].loadOp:=VK_ATTACHMENT_LOAD_OP_CLEAR;
  Attachments[0].storeOp:=VK_ATTACHMENT_STORE_OP_STORE;
  Attachments[0].stencilLoadOp:=VK_ATTACHMENT_LOAD_OP_DONT_CARE;
  Attachments[0].stencilStoreOp:=VK_ATTACHMENT_STORE_OP_DONT_CARE;
  Attachments[0].initialLayout:=VK_IMAGE_LAYOUT_UNDEFINED;
  if FSurface<>VK_NULL_HANDLE then
    Attachments[0].finalLayout:=VK_IMAGE_LAYOUT_PRESENT_SRC_KHR
  else
    Attachments[0].finalLayout:=VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL;
  Attachments[1]:=Attachments[0];
  Attachments[1].format:=FDepthFormat;
  Attachments[1].storeOp:=VK_ATTACHMENT_STORE_OP_DONT_CARE;
  Attachments[1].finalLayout:=VK_IMAGE_LAYOUT_DEPTH_STENCIL_ATTACHMENT_OPTIMAL;
  Color.attachment:=0;
  Color.layout:=VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL;
  Depth.attachment:=1;
  Depth.layout:=VK_IMAGE_LAYOUT_DEPTH_STENCIL_ATTACHMENT_OPTIMAL;
  Subpass:=Default(TVkSubpassDescription);
  Subpass.pipelineBindPoint:=VK_PIPELINE_BIND_POINT_GRAPHICS;
  Subpass.colorAttachmentCount:=1;
  Subpass.pColorAttachments:=@Color;
  Subpass.pDepthStencilAttachment:=@Depth;
  FillChar(Dependencies,SizeOf(Dependencies),0);
  { all pictures use the same depths, and without a window also the same colours }
  Dependencies[0].srcSubpass:=VK_SUBPASS_EXTERNAL;
  Dependencies[0].dstSubpass:=0;
  Dependencies[0].srcStageMask:=VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT or
    VK_PIPELINE_STAGE_LATE_FRAGMENT_TESTS_BIT or VK_PIPELINE_STAGE_TRANSFER_BIT;
  Dependencies[0].dstStageMask:=VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT or
    VK_PIPELINE_STAGE_EARLY_FRAGMENT_TESTS_BIT;
  Dependencies[0].srcAccessMask:=VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT or VK_ACCESS_DEPTH_STENCIL_ATTACHMENT_WRITE_BIT;
  Dependencies[0].dstAccessMask:=VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT or VK_ACCESS_DEPTH_STENCIL_ATTACHMENT_WRITE_BIT or
    VK_ACCESS_DEPTH_STENCIL_ATTACHMENT_READ_BIT;
  { Pixels reads the picture }
  Dependencies[1].srcSubpass:=0;
  Dependencies[1].dstSubpass:=VK_SUBPASS_EXTERNAL;
  Dependencies[1].srcStageMask:=VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT;
  Dependencies[1].dstStageMask:=VK_PIPELINE_STAGE_TRANSFER_BIT;
  Dependencies[1].srcAccessMask:=VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT;
  Dependencies[1].dstAccessMask:=VK_ACCESS_TRANSFER_READ_BIT;
  PassInfo:=TVkRenderPassCreateInfo.Make;
  PassInfo.attachmentCount:=2;
  PassInfo.pAttachments:=@Attachments;
  PassInfo.subpassCount:=1;
  PassInfo.pSubpasses:=@Subpass;
  PassInfo.dependencyCount:=1+Ord(FSurface=VK_NULL_HANDLE);
  PassInfo.pDependencies:=@Dependencies;
  Check(vkCreateRenderPass(FDevice,@PassInfo,nil,@FRenderPass),'Description of the picture');
  CreatePipelines;
  CreateFrames;
end;


procedure TVulkanRenderer.CreatePipelines;
const
  DynamicStates : array[0..1] of TVkDynamicState = (VK_DYNAMIC_STATE_VIEWPORT,VK_DYNAMIC_STATE_SCISSOR);
var
  Modules : array[0..1] of TVkShaderModule;
  ModuleInfo : TVkShaderModuleCreateInfo;
  Stages : array[0..1] of TVkPipelineShaderStageCreateInfo;
  Bindings : array[0..1] of TVkVertexInputBindingDescription;
  Attributes : array[0..7] of TVkVertexInputAttributeDescription;
  Input : TVkPipelineVertexInputStateCreateInfo;
  Assembly : TVkPipelineInputAssemblyStateCreateInfo;
  Viewport : TVkPipelineViewportStateCreateInfo;
  Raster : TVkPipelineRasterizationStateCreateInfo;
  Samples : TVkPipelineMultisampleStateCreateInfo;
  Depth : TVkPipelineDepthStencilStateCreateInfo;
  Mask : TVkPipelineColorBlendAttachmentState;
  Blend : TVkPipelineColorBlendStateCreateInfo;
  Dynamic : TVkPipelineDynamicStateCreateInfo;
  Info : TVkGraphicsPipelineCreateInfo;
  I : Integer;
  R : TVkResult;

  procedure Attribute(Nr,Binding : Integer;Format : TVkFormat;Offset : Integer);
  begin
    Attributes[Nr].location:=Nr;
    Attributes[Nr].binding:=Binding;
    Attributes[Nr].format:=Format;
    Attributes[Nr].offset:=Offset;
  end;

begin
  Modules[0]:=VK_NULL_HANDLE;
  Modules[1]:=VK_NULL_HANDLE;
  ModuleInfo:=TVkShaderModuleCreateInfo.Make;
  ModuleInfo.codeSize:=SizeOf(VertexShader);
  ModuleInfo.pCode:=@VertexShader;
  Check(vkCreateShaderModule(FDevice,@ModuleInfo,nil,@Modules[0]),'Shader for corners');
  ModuleInfo.codeSize:=SizeOf(FragmentShader);
  ModuleInfo.pCode:=@FragmentShader;
  R:=vkCreateShaderModule(FDevice,@ModuleInfo,nil,@Modules[1]);
  if R=VK_SUCCESS then
    begin
      for I:=0 to 1 do
        begin
          Stages[I]:=TVkPipelineShaderStageCreateInfo.Make;
          Stages[I].module:=Modules[I];
          Stages[I].pName:='main';
        end;
      Stages[0].stage:=VK_SHADER_STAGE_VERTEX_BIT;
      Stages[1].stage:=VK_SHADER_STAGE_FRAGMENT_BIT;
      { corners as CopyVertices writes them, and TRenderInstance }
      Bindings[0].binding:=0;
      Bindings[0].stride:=32;
      Bindings[0].inputRate:=VK_VERTEX_INPUT_RATE_VERTEX;
      Bindings[1].binding:=1;
      Bindings[1].stride:=SizeOf(TRenderInstance);
      Bindings[1].inputRate:=VK_VERTEX_INPUT_RATE_INSTANCE;
      Attribute(0,0,VK_FORMAT_R32G32B32_SFLOAT,0);
      Attribute(1,0,VK_FORMAT_R32G32B32_SFLOAT,12);
      Attribute(2,0,VK_FORMAT_R32G32_SFLOAT,24);
      for I:=0 to 4 do
        Attribute(3+I,1,VK_FORMAT_R32G32B32A32_SFLOAT,I*16);
      Input:=TVkPipelineVertexInputStateCreateInfo.Make;
      Input.vertexBindingDescriptionCount:=Length(Bindings);
      Input.pVertexBindingDescriptions:=@Bindings;
      Input.vertexAttributeDescriptionCount:=Length(Attributes);
      Input.pVertexAttributeDescriptions:=@Attributes;
      Assembly:=TVkPipelineInputAssemblyStateCreateInfo.Make;
      Assembly.topology:=VK_PRIMITIVE_TOPOLOGY_TRIANGLE_LIST;
      Viewport:=TVkPipelineViewportStateCreateInfo.Make;
      Viewport.viewportCount:=1;
      Viewport.scissorCount:=1;
      Raster:=TVkPipelineRasterizationStateCreateInfo.Make;
      Raster.polygonMode:=VK_POLYGON_MODE_FILL;
      Raster.lineWidth:=1;
      Samples:=TVkPipelineMultisampleStateCreateInfo.Make;
      Samples.rasterizationSamples:=VK_SAMPLE_COUNT_1_BIT;
      Depth:=TVkPipelineDepthStencilStateCreateInfo.Make;
      Depth.depthTestEnable:=VK_TRUE;
      Depth.depthWriteEnable:=VK_TRUE;
      Depth.depthCompareOp:=VK_COMPARE_OP_GREATER;
      Mask:=Default(TVkPipelineColorBlendAttachmentState);
      { the highest byte stays as it was cleared }
      Mask.colorWriteMask:=VK_COLOR_COMPONENT_R_BIT or VK_COLOR_COMPONENT_G_BIT or VK_COLOR_COMPONENT_B_BIT;
      Blend:=TVkPipelineColorBlendStateCreateInfo.Make;
      Blend.attachmentCount:=1;
      Blend.pAttachments:=@Mask;
      Dynamic:=TVkPipelineDynamicStateCreateInfo.Make;
      Dynamic.dynamicStateCount:=Length(DynamicStates);
      Dynamic.pDynamicStates:=@DynamicStates;
      Info:=TVkGraphicsPipelineCreateInfo.Make;
      Info.stageCount:=Length(Stages);
      Info.pStages:=@Stages;
      Info.pVertexInputState:=@Input;
      Info.pInputAssemblyState:=@Assembly;
      Info.pViewportState:=@Viewport;
      Info.pRasterizationState:=@Raster;
      Info.pMultisampleState:=@Samples;
      Info.pDepthStencilState:=@Depth;
      Info.pColorBlendState:=@Blend;
      Info.pDynamicState:=@Dynamic;
      Info.layout:=FLayout;
      Info.renderPass:=FRenderPass;
      Info.basePipelineIndex:=-1;
      for I:=0 to High(FPipelines) do
        begin
          Raster.cullMode:=VK_CULL_MODE_NONE;
          if I>0 then
            Raster.cullMode:=VK_CULL_MODE_BACK_BIT;
          Raster.frontFace:=VK_FRONT_FACE_COUNTER_CLOCKWISE;
          if I=2 then
            Raster.frontFace:=VK_FRONT_FACE_CLOCKWISE;
          if R=VK_SUCCESS then
            R:=vkCreateGraphicsPipelines(FDevice,VK_NULL_HANDLE,1,@Info,nil,@FPipelines[I]);
        end;
    end;
  for I:=0 to 1 do
    vkDestroyShaderModule(FDevice,Modules[I],nil);
  Check(R,'Shaders');
end;


procedure TVulkanRenderer.CreateFrames;
var
  PoolInfo : TVkCommandPoolCreateInfo;
  BufferInfo : TVkCommandBufferAllocateInfo;
  FenceInfo : TVkFenceCreateInfo;
  SemaphoreInfo : TVkSemaphoreCreateInfo;
  I : Integer;
begin
  PoolInfo:=TVkCommandPoolCreateInfo.Make;
  PoolInfo.flags:=VK_COMMAND_POOL_CREATE_TRANSIENT_BIT;
  PoolInfo.queueFamilyIndex:=FFamily;
  BufferInfo:=TVkCommandBufferAllocateInfo.Make;
  BufferInfo.level:=VK_COMMAND_BUFFER_LEVEL_PRIMARY;
  BufferInfo.commandBufferCount:=1;
  FenceInfo:=TVkFenceCreateInfo.Make;
  { as if a picture had been finished }
  FenceInfo.flags:=VK_FENCE_CREATE_SIGNALED_BIT;
  SemaphoreInfo:=TVkSemaphoreCreateInfo.Make;
  for I:=0 to High(FFrames) do
    with FFrames[I] do
      begin
        Check(vkCreateCommandPool(FDevice,@PoolInfo,nil,@Pool),'List of commands');
        BufferInfo.commandPool:=Pool;
        Check(vkAllocateCommandBuffers(FDevice,@BufferInfo,@Commands),'List of commands');
        Check(vkCreateFence(FDevice,@FenceInfo,nil,@Done),'Fence');
        Check(vkCreateSemaphore(FDevice,@SemaphoreInfo,nil,@ImageReady),'Semaphore');
      end;
end;


procedure TVulkanRenderer.CreateSwapchain;
var
  Possible : TVkSurfaceCapabilitiesKHR;
  Modes : array of TVkPresentModeKHR;
  Images : array of TVkImage;
  Info : TVkSwapchainCreateInfoKHR;
  Count : LongWord;
  I : Integer;
  Old : TVkSwapchainKHR;
  R : TVkResult;
begin
  Modes:=nil;
  Images:=nil;
  Check(vkGetPhysicalDeviceSurfaceCapabilitiesKHR(FGPU,FSurface,@Possible),'Size of the window');
  { otherwise the window gets the size of the picture }
  if Possible.currentExtent.width<>$FFFFFFFF then
    begin
      FWidth:=Possible.currentExtent.width;
      FHeight:=Possible.currentExtent.height;
    end;
  { it is minimised: there is nothing to draw into }
  if (FWidth=0) or (FHeight=0) then
    exit;
  Info:=TVkSwapchainCreateInfoKHR.Make;
  Info.surface:=FSurface;
  Info.minImageCount:=Possible.minImageCount+1;
  if (Possible.maxImageCount>0) and (Info.minImageCount>Possible.maxImageCount) then
    Info.minImageCount:=Possible.maxImageCount;
  Info.imageFormat:=FFormat;
  Info.imageColorSpace:=VK_COLOR_SPACE_SRGB_NONLINEAR_KHR;
  Info.imageExtent.width:=FWidth;
  Info.imageExtent.height:=FHeight;
  Info.imageArrayLayers:=1;
  Info.imageUsage:=VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT;
  Info.imageSharingMode:=VK_SHARING_MODE_EXCLUSIVE;
  Info.preTransform:=Possible.currentTransform;
  Info.compositeAlpha:=VK_COMPOSITE_ALPHA_OPAQUE_BIT_KHR;
  if Possible.supportedCompositeAlpha and VK_COMPOSITE_ALPHA_OPAQUE_BIT_KHR=0 then
    { the lowest one }
    Info.compositeAlpha:=Possible.supportedCompositeAlpha and (not Possible.supportedCompositeAlpha+1);
  { this one always exists }
  Info.presentMode:=VK_PRESENT_MODE_FIFO_KHR;
  if not FVSync then
    begin
      Count:=0;
      Check(vkGetPhysicalDeviceSurfacePresentModesKHR(FGPU,FSurface,@Count,nil),'Ways to show pictures');
      SetLength(Modes,Count+1);
      Check(vkGetPhysicalDeviceSurfacePresentModesKHR(FGPU,FSurface,@Count,@Modes[0]),'Ways to show pictures');
      for I:=0 to Integer(Count)-1 do
        if (Modes[I]=VK_PRESENT_MODE_IMMEDIATE_KHR) or
           ((Modes[I]=VK_PRESENT_MODE_MAILBOX_KHR) and (Info.presentMode=VK_PRESENT_MODE_FIFO_KHR)) then
          Info.presentMode:=Modes[I];
    end;
  Info.clipped:=VK_TRUE;
  Old:=FSwapchain;
  Info.oldSwapchain:=Old;
  FSwapchain:=VK_NULL_HANDLE;
  R:=vkCreateSwapchainKHR(FDevice,@Info,nil,@FSwapchain);
  vkDestroySwapchainKHR(FDevice,Old,nil);
  Check(R,'Pictures for the window');
  Count:=0;
  Check(vkGetSwapchainImagesKHR(FDevice,FSwapchain,@Count,nil),'Pictures of the window');
  SetLength(Images,Count);
  Check(vkGetSwapchainImagesKHR(FDevice,FSwapchain,@Count,@Images[0]),'Pictures of the window');
  SetLength(FTargets,Count);
  for I:=0 to High(FTargets) do
    begin
      FTargets[I]:=Default(TTarget);
      FTargets[I].Image:=Images[I];
    end;
end;


{ Everything that depends on the size of the picture }
procedure TVulkanRenderer.CreateTargets;
var
  Info : TVkFramebufferCreateInfo;
  SemaphoreInfo : TVkSemaphoreCreateInfo;
  Views : array[0..1] of TVkImageView;
  I : Integer;
begin
  FNewSize:=False;
  if FSurface<>VK_NULL_HANDLE then
    begin
      CreateSwapchain;
      if FTargets=nil then
        exit;
    end
  else
    begin
      SetLength(FTargets,1);
      FTargets[0]:=Default(TTarget);
      CreateImage(FWidth,FHeight,1,FFormat,VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT or VK_IMAGE_USAGE_TRANSFER_SRC_BIT,
        FTargets[0].Image,FTargetMemory);
    end;
  CreateImage(FWidth,FHeight,1,FDepthFormat,VK_IMAGE_USAGE_DEPTH_STENCIL_ATTACHMENT_BIT,FDepth,FDepthMemory);
  FDepthView:=CreateImageView(FDepth,FDepthFormat,VK_IMAGE_ASPECT_DEPTH_BIT,1);
  SemaphoreInfo:=TVkSemaphoreCreateInfo.Make;
  for I:=0 to High(FTargets) do
    begin
      FTargets[I].View:=CreateImageView(FTargets[I].Image,FFormat,VK_IMAGE_ASPECT_COLOR_BIT,1);
      Views[0]:=FTargets[I].View;
      Views[1]:=FDepthView;
      Info:=TVkFramebufferCreateInfo.Make;
      Info.renderPass:=FRenderPass;
      Info.attachmentCount:=2;
      Info.pAttachments:=@Views;
      Info.width:=FWidth;
      Info.height:=FHeight;
      Info.layers:=1;
      Check(vkCreateFramebuffer(FDevice,@Info,nil,@FTargets[I].Framebuffer),'Memory for the picture');
      Check(vkCreateSemaphore(FDevice,@SemaphoreInfo,nil,@FTargets[I].Finished),'Semaphore');
    end;
end;


{ Nothing may be in use any more }
procedure TVulkanRenderer.DestroyTargets;
var
  I : Integer;
begin
  for I:=0 to High(FTargets) do
    with FTargets[I] do
      begin
        vkDestroySemaphore(FDevice,Finished,nil);
        vkDestroyFramebuffer(FDevice,Framebuffer,nil);
        vkDestroyImageView(FDevice,View,nil);
        if FSurface=VK_NULL_HANDLE then
          vkDestroyImage(FDevice,Image,nil);
      end;
  FTargets:=nil;
  vkDestroyImageView(FDevice,FDepthView,nil);
  vkDestroyImage(FDevice,FDepth,nil);
  FDepthView:=VK_NULL_HANDLE;
  FDepth:=VK_NULL_HANDLE;
  ReleaseMemory(FDepthMemory);
  ReleaseMemory(FTargetMemory);
end;


procedure TVulkanRenderer.DestroyEverything;
var
  I,J : Integer;
begin
  for I:=0 to High(FMeshes.Items) do
    if Assigned(FMeshes.Items[I]) then
      FreeMesh(TMeshCopy(FMeshes.Items[I]));
  for I:=0 to High(FTextures.Items) do
    if Assigned(FTextures.Items[I]) then
      FreeTexture(TTextureCopy(FTextures.Items[I]));
  DestroyTargets;
  if FSwapchain<>VK_NULL_HANDLE then
    vkDestroySwapchainKHR(FDevice,FSwapchain,nil);
  for I:=0 to High(FFrames) do
    with FFrames[I] do
      begin
        for J:=0 to High(Chunks) do
          DestroyBuffer(Chunks[J]);
        vkDestroySemaphore(FDevice,ImageReady,nil);
        vkDestroyFence(FDevice,Done,nil);
        vkDestroyCommandPool(FDevice,Pool,nil);
      end;
  for I:=0 to High(FPipelines) do
    vkDestroyPipeline(FDevice,FPipelines[I],nil);
  for I:=0 to High(FPools) do
    vkDestroyDescriptorPool(FDevice,FPools[I],nil);
  vkDestroyRenderPass(FDevice,FRenderPass,nil);
  vkDestroySampler(FDevice,FSampler,nil);
  vkDestroyPipelineLayout(FDevice,FLayout,nil);
  vkDestroyDescriptorSetLayout(FDevice,FSetLayout,nil);
  vkDestroyDevice(FDevice,nil);
end;


procedure TVulkanRenderer.SetVSync(AValue : Boolean);
begin
  if FVSync=AValue then
    exit;
  FVSync:=AValue;
  FNewSize:=FSurface<>VK_NULL_HANDLE;
end;


procedure TVulkanRenderer.Resize(AWidth,AHeight : Integer);
begin
  if FInFrame then
    raise EVulkan.Create('The size cannot change between BeginFrame and EndFrame');
  if (AWidth=FWidth) and (AHeight=FHeight) then
    exit;
  if FSurface=VK_NULL_HANDLE then
    begin
      if (AWidth<1) or (AHeight<1) then
        raise EVulkan.CreateFmt('A picture of %dx%d pixels is not possible',[AWidth,AHeight]);
      FPicture:=nil;
      FPictureRead:=False;
    end;
  FWidth:=AWidth;
  FHeight:=AHeight;
  Wait;
  DestroyTargets;
  CreateTargets;
end;


procedure TVulkanRenderer.Wait;
begin
  Check(vkDeviceWaitIdle(FDevice),'End of the picture');
end;

{ ---------------------------------------------------------------------
  Memory
  ---------------------------------------------------------------------}

type
  { Gives out parts of one allocation, because there may be only a few thousand }
  TMemoryBlock = class
    Memory : TVkDeviceMemory;
    MemoryType : Integer;
    { buffers and images must not be neighbours everywhere }
    Linear : Boolean;
    Size,Unused : TVkDeviceSize;
    { the free parts, in order }
    Parts : array of record
      Offset,Size : TVkDeviceSize;
    end;
    function Take(ASize,Alignment : TVkDeviceSize;out Offset : TVkDeviceSize) : Boolean;
    procedure Give(Offset,ASize : TVkDeviceSize);
  end;

function TMemoryBlock.Take(ASize,Alignment : TVkDeviceSize;out Offset : TVkDeviceSize) : Boolean;
var
  I : Integer;
  Stop : TVkDeviceSize;
begin
  for I:=0 to High(Parts) do
    begin
      Offset:=(Parts[I].Offset+Alignment-1) and not (Alignment-1);
      Stop:=Parts[I].Offset+Parts[I].Size;
      if Offset+ASize>Stop then
        continue;
      Dec(Unused,ASize);
      Parts[I].Size:=Offset-Parts[I].Offset;
      if Stop>Offset+ASize then
        if Parts[I].Size=0 then
          begin
            Parts[I].Offset:=Offset+ASize;
            Parts[I].Size:=Stop-Offset-ASize;
          end
        else
          begin
            Insert(Parts[I],Parts,I+1);
            Parts[I+1].Offset:=Offset+ASize;
            Parts[I+1].Size:=Stop-Offset-ASize;
          end
      else if Parts[I].Size=0 then
        Delete(Parts,I,1);
      exit(True);
    end;
  Result:=False;
end;


procedure TMemoryBlock.Give(Offset,ASize : TVkDeviceSize);
var
  I : Integer;
begin
  Inc(Unused,ASize);
  I:=0;
  while (I<Length(Parts)) and (Parts[I].Offset<Offset) do
    Inc(I);
  { together with the free part before it }
  if (I>0) and (Parts[I-1].Offset+Parts[I-1].Size=Offset) then
    begin
      Dec(I);
      Inc(Parts[I].Size,ASize);
    end
  else
    begin
      SetLength(Parts,Length(Parts)+1);
      if I<High(Parts) then
        Move(Parts[I],Parts[I+1],(High(Parts)-I)*SizeOf(Parts[0]));
      Parts[I].Offset:=Offset;
      Parts[I].Size:=ASize;
    end;
  { and after it }
  if (I<High(Parts)) and (Parts[I].Offset+Parts[I].Size=Parts[I+1].Offset) then
    begin
      Inc(Parts[I].Size,Parts[I+1].Size);
      Delete(Parts,I+1,1);
    end;
end;


{ -1: there is none }
function TVulkanRenderer.FindMemoryType(Bits : LongWord;Flags : TVkMemoryPropertyFlags) : Integer;
var
  I : Integer;
begin
  for I:=0 to Integer(FMemoryProperties.memoryTypeCount)-1 do
    if (Bits and (LongWord(1) shl I)<>0) and (FMemoryProperties.memoryTypes[I].propertyFlags and Flags=Flags) then
      exit(I);
  Result:=-1;
end;


{ Memory that only the graphics chip uses }
function TVulkanRenderer.GetMemory(const Needs : TVkMemoryRequirements;Linear : Boolean) : TVulkanMemory;
var
  Info : TVkMemoryAllocateInfo;
  B : TMemoryBlock;
  I,MemoryType : Integer;
begin
  Result:=Default(TVulkanMemory);
  MemoryType:=FindMemoryType(Needs.memoryTypeBits,VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT);
  if MemoryType<0 then
    MemoryType:=FindMemoryType(Needs.memoryTypeBits,0);
  Result.Size:=Needs.size;
  for I:=0 to FBlocks.Count-1 do
    begin
      B:=TMemoryBlock(FBlocks[I]);
      if (B.MemoryType=MemoryType) and (B.Linear=Linear) and (B.Unused>=Needs.size) and
         B.Take(Needs.size,Needs.alignment,Result.Offset) then
        begin
          Result.Block:=B;
          Result.Memory:=B.Memory;
          exit;
        end;
    end;
  Info:=TVkMemoryAllocateInfo.Make;
  Info.memoryTypeIndex:=MemoryType;
  Info.allocationSize:=MemoryBlockSize;
  { large ones get their own }
  if Needs.size>MemoryBlockSize div 2 then
    Info.allocationSize:=Needs.size;
  B:=TMemoryBlock.Create;
  B.MemoryType:=MemoryType;
  B.Linear:=Linear;
  B.Size:=Info.allocationSize;
  B.Unused:=B.Size;
  SetLength(B.Parts,1);
  B.Parts[0].Offset:=0;
  B.Parts[0].Size:=B.Size;
  try
    Check(vkAllocateMemory(FDevice,@Info,nil,@B.Memory),'Memory of the graphics chip');
  except
    B.Free;
    raise;
  end;
  FBlocks.Add(B);
  B.Take(Needs.size,Needs.alignment,Result.Offset);
  Result.Block:=B;
  Result.Memory:=B.Memory;
end;


procedure TVulkanRenderer.ReleaseMemory(var M : TVulkanMemory);
var
  B : TMemoryBlock;
begin
  B:=TMemoryBlock(M.Block);
  if B=nil then
    exit;
  B.Give(M.Offset,M.Size);
  M.Block:=nil;
  if B.Unused=B.Size then
    begin
      vkFreeMemory(FDevice,B.Memory,nil);
      FBlocks.Remove(B);
      B.Free;
    end;
end;


{ A buffer that the processor can use. Wanted is not necessary }
procedure TVulkanRenderer.CreateBuffer(Size : TVkDeviceSize;Usage : TVkBufferUsageFlags;
  Flags,Wanted : TVkMemoryPropertyFlags;out Chunk : TArenaChunk);
var
  Info : TVkBufferCreateInfo;
  Needs : TVkMemoryRequirements;
  Memory : TVkMemoryAllocateInfo;
  R : TVkResult;
begin
  Chunk:=Default(TArenaChunk);
  Info:=TVkBufferCreateInfo.Make;
  Info.size:=Size;
  Info.usage:=Usage;
  Info.sharingMode:=VK_SHARING_MODE_EXCLUSIVE;
  Check(vkCreateBuffer(FDevice,@Info,nil,@Chunk.Buffer),'Memory for the processor');
  try
    vkGetBufferMemoryRequirements(FDevice,Chunk.Buffer,@Needs);
    Memory:=TVkMemoryAllocateInfo.Make;
    Memory.allocationSize:=Needs.size;
    R:=VK_ERROR_OUT_OF_DEVICE_MEMORY;
    if FindMemoryType(Needs.memoryTypeBits,Flags or Wanted)>=0 then
      begin
        Memory.memoryTypeIndex:=FindMemoryType(Needs.memoryTypeBits,Flags or Wanted);
        R:=vkAllocateMemory(FDevice,@Memory,nil,@Chunk.Memory);
      end;
    if R<>VK_SUCCESS then
      begin
        { this type always exists }
        Chunk.Memory:=VK_NULL_HANDLE;
        Memory.memoryTypeIndex:=FindMemoryType(Needs.memoryTypeBits,Flags);
        Check(vkAllocateMemory(FDevice,@Memory,nil,@Chunk.Memory),'Memory for the processor');
      end;
    Check(vkBindBufferMemory(FDevice,Chunk.Buffer,Chunk.Memory,0),'Memory for the processor');
    Check(vkMapMemory(FDevice,Chunk.Memory,0,VK_WHOLE_SIZE,0,@Chunk.Data),'Memory for the processor');
    Chunk.Size:=Size;
  except
    DestroyBuffer(Chunk);
    raise;
  end;
end;


procedure TVulkanRenderer.DestroyBuffer(var Chunk : TArenaChunk);
begin
  vkDestroyBuffer(FDevice,Chunk.Buffer,nil);
  vkFreeMemory(FDevice,Chunk.Memory,nil);
  Chunk:=Default(TArenaChunk);
end;


procedure TVulkanRenderer.CreateImage(AWidth,AHeight,Levels : LongWord;Format : TVkFormat;Usage : TVkImageUsageFlags;
  out Image : TVkImage;out Memory : TVulkanMemory);
var
  Info : TVkImageCreateInfo;
  Needs : TVkMemoryRequirements;
begin
  Memory:=Default(TVulkanMemory);
  Info:=TVkImageCreateInfo.Make;
  Info.imageType:=VK_IMAGE_TYPE_2D;
  Info.format:=Format;
  Info.extent.width:=AWidth;
  Info.extent.height:=AHeight;
  Info.extent.depth:=1;
  Info.mipLevels:=Levels;
  Info.arrayLayers:=1;
  Info.samples:=VK_SAMPLE_COUNT_1_BIT;
  Info.tiling:=VK_IMAGE_TILING_OPTIMAL;
  Info.usage:=Usage;
  Info.sharingMode:=VK_SHARING_MODE_EXCLUSIVE;
  Info.initialLayout:=VK_IMAGE_LAYOUT_UNDEFINED;
  Check(vkCreateImage(FDevice,@Info,nil,@Image),'Image');
  vkGetImageMemoryRequirements(FDevice,Image,@Needs);
  Memory:=GetMemory(Needs,False);
  Check(vkBindImageMemory(FDevice,Image,Memory.Memory,Memory.Offset),'Image');
end;


function TVulkanRenderer.CreateImageView(Image : TVkImage;Format : TVkFormat;Aspect : TVkImageAspectFlags;
  Levels : LongWord) : TVkImageView;
var
  Info : TVkImageViewCreateInfo;
begin
  Info:=TVkImageViewCreateInfo.Make;
  Info.image:=Image;
  Info.viewType:=VK_IMAGE_VIEW_TYPE_2D;
  Info.format:=Format;
  Info.subresourceRange.aspectMask:=Aspect;
  Info.subresourceRange.levelCount:=Levels;
  Info.subresourceRange.layerCount:=1;
  Check(vkCreateImageView(FDevice,@Info,nil,@Result),'Image');
end;


function TVulkanRenderer.Allocate(Size : SizeUInt;out Buffer : TVkBuffer;out Offset : TVkDeviceSize) : Pointer;
var
  NewSize : SizeUInt;
  N : Integer;
begin
  Size:=(Size+63) and not SizeUInt(63);
  with FFrames[FFrame] do
    begin
      N:=High(Chunks);
      if (N<0) or (Chunks[N].Size-Chunks[N].Used<Size) then
        begin
          NewSize:=ChunkSize;
          { twice as much every time }
          if N>=0 then
            NewSize:=Chunks[N].Size*2;
          if NewSize<Size then
            NewSize:=Size;
          Inc(N);
          SetLength(Chunks,N+1);
          Chunks[N]:=Default(TArenaChunk);
          try
            CreateBuffer(NewSize,VK_BUFFER_USAGE_VERTEX_BUFFER_BIT or VK_BUFFER_USAGE_TRANSFER_SRC_BIT,
              VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT or VK_MEMORY_PROPERTY_HOST_COHERENT_BIT,
              VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT,Chunks[N]);
          except
            SetLength(Chunks,N);
            raise;
          end;
        end;
      Buffer:=Chunks[N].Buffer;
      Offset:=Chunks[N].Used;
      Result:=Chunks[N].Data+Chunks[N].Used;
      Inc(Chunks[N].Used,Size);
    end;
end;


{ The graphics chip has finished this picture }
procedure TVulkanRenderer.ResetChunks(var Frame : TFrame);
var
  I,Last : Integer;
begin
  { only the last one is kept, which is larger than all others together }
  Last:=High(Frame.Chunks);
  if Last<0 then
    exit;
  for I:=0 to Last-1 do
    DestroyBuffer(Frame.Chunks[I]);
  Frame.Chunks[0]:=Frame.Chunks[Last];
  SetLength(Frame.Chunks,1);
  Frame.Chunks[0].Used:=0;
end;

{ ---------------------------------------------------------------------
  Copies of meshes and textures
  ---------------------------------------------------------------------}

{ Open addressing; versions are numbered one after the other, so they hardly collide }
function TVulkanRenderer.TCopies.Find(Key : QWord) : TObject;
var
  I : SizeInt;
begin
  if Keys=nil then
    exit(nil);
  I:=Key and High(Keys);
  while Keys[I]<>0 do
    begin
      if Keys[I]=Key then
        exit(Items[I]);
      I:=(I+1) and High(Keys);
    end;
  Result:=nil;
end;


procedure TVulkanRenderer.TCopies.Add(Key : QWord;Item : TObject);
var
  I : SizeInt;
begin
  if (Count+1)*2>Length(Keys) then
    Rebuild(Length(Keys)*2+16);
  I:=Key and High(Keys);
  while Keys[I]<>0 do
    I:=(I+1) and High(Keys);
  Keys[I]:=Key;
  Items[I]:=Item;
  Inc(Count);
end;


procedure TVulkanRenderer.TCopies.Rebuild(NewSize : Integer);
var
  OldKeys : array of QWord;
  OldItems : array of TObject;
  I,Size : Integer;
begin
  Size:=16;
  while Size<NewSize do
    Size:=Size*2;
  OldKeys:=Keys;
  OldItems:=Items;
  Keys:=nil;
  Items:=nil;
  SetLength(Keys,Size);
  SetLength(Items,Size);
  Count:=0;
  for I:=0 to High(OldKeys) do
    if Assigned(OldItems[I]) then
      Add(OldKeys[I],OldItems[I]);
end;


function TVulkanRenderer.GetMesh(Mesh : TSoftMesh) : TMeshCopy;
var
  Info : TVkBufferCreateInfo;
  Needs : TVkMemoryRequirements;
  Region : TVkBufferCopy;
  Source : TVkBuffer;
  P : PByte;
  IndexSize : SizeUInt;
begin
  Result:=TMeshCopy(FMeshes.Find(Mesh.Version));
  if Assigned(Result) then
    begin
      if Result.LastUse<>FFrameNumber then
        Result.FirstBatch:=-1;
      Result.LastUse:=FFrameNumber;
      exit;
    end;
  Result:=TMeshCopy.Create;
  try
    Result.Version:=Mesh.Version;
    Result.LastUse:=FFrameNumber;
    Result.FirstBatch:=-1;
    Result.IndexCount:=Mesh.TriangleCount*3;
    Result.IndexOffset:=Mesh.VertexCount*32;
    IndexSize:=SizeUInt(Result.IndexCount)*4;
    Info:=TVkBufferCreateInfo.Make;
    Info.size:=Result.IndexOffset+IndexSize;
    Info.usage:=VK_BUFFER_USAGE_VERTEX_BUFFER_BIT or VK_BUFFER_USAGE_INDEX_BUFFER_BIT or VK_BUFFER_USAGE_TRANSFER_DST_BIT;
    Info.sharingMode:=VK_SHARING_MODE_EXCLUSIVE;
    Check(vkCreateBuffer(FDevice,@Info,nil,@Result.Buffer),'Mesh');
    vkGetBufferMemoryRequirements(FDevice,Result.Buffer,@Needs);
    Result.Memory:=GetMemory(Needs,True);
    Check(vkBindBufferMemory(FDevice,Result.Buffer,Result.Memory.Memory,Result.Memory.Offset),'Mesh');
    Region.size:=Info.size;
    Region.dstOffset:=0;
    P:=Allocate(Info.size,Source,Region.srcOffset);
    Mesh.CopyVertices(PSingle(P));
    Move(Mesh.Indices^,P[Result.IndexOffset],IndexSize);
    vkCmdCopyBuffer(FFrames[FFrame].Commands,Source,Result.Buffer,1,@Region);
    FUploads:=True;
    FMeshes.Add(Result.Version,Result);
  except
    FreeMesh(Result);
    raise;
  end;
end;


function TVulkanRenderer.GetTexture(Texture : TSoftTexture) : TTextureCopy;
var
  Regions : array of TVkBufferImageCopy;
  Barrier : TVkImageMemoryBarrier;
  SizeInfo : TVkDescriptorPoolSize;
  PoolInfo : TVkDescriptorPoolCreateInfo;
  SetInfo : TVkDescriptorSetAllocateInfo;
  ImageInfo : TVkDescriptorImageInfo;
  Write : TVkWriteDescriptorSet;
  Source : TVkBuffer;
  Offset : TVkDeviceSize;
  P : PByte;
  Size : SizeUInt;
  I : Integer;
  R : TVkResult;
begin
  if Texture=nil then
    Texture:=FWhite;
  Result:=TTextureCopy(FTextures.Find(Texture.Version));
  if Assigned(Result) then
    begin
      Result.LastUse:=FFrameNumber;
      exit;
    end;
  Result:=TTextureCopy.Create;
  try
    Result.Version:=Texture.Version;
    Result.LastUse:=FFrameNumber;
    CreateImage(Texture.Width,Texture.Height,Texture.LevelCount,ColorFormat,
      VK_IMAGE_USAGE_SAMPLED_BIT or VK_IMAGE_USAGE_TRANSFER_DST_BIT,Result.Image,Result.Memory);
    Result.View:=CreateImageView(Result.Image,ColorFormat,VK_IMAGE_ASPECT_COLOR_BIT,Texture.LevelCount);

    { its place in the shader }
    SetInfo:=TVkDescriptorSetAllocateInfo.Make;
    SetInfo.descriptorSetCount:=1;
    SetInfo.pSetLayouts:=@FSetLayout;
    R:=VK_ERROR_OUT_OF_POOL_MEMORY;
    for I:=High(FPools) downto 0 do
      begin
        SetInfo.descriptorPool:=FPools[I];
        R:=vkAllocateDescriptorSets(FDevice,@SetInfo,@Result.Descriptors);
        if R=VK_SUCCESS then
          break;
      end;
    if R<>VK_SUCCESS then
      begin
        SizeInfo.type_:=VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER;
        SizeInfo.descriptorCount:=TexturesPerPool;
        PoolInfo:=TVkDescriptorPoolCreateInfo.Make;
        PoolInfo.flags:=VK_DESCRIPTOR_POOL_CREATE_FREE_DESCRIPTOR_SET_BIT;
        PoolInfo.maxSets:=TexturesPerPool;
        PoolInfo.poolSizeCount:=1;
        PoolInfo.pPoolSizes:=@SizeInfo;
        Check(vkCreateDescriptorPool(FDevice,@PoolInfo,nil,@SetInfo.descriptorPool),'Texture');
        SetLength(FPools,Length(FPools)+1);
        FPools[High(FPools)]:=SetInfo.descriptorPool;
        Check(vkAllocateDescriptorSets(FDevice,@SetInfo,@Result.Descriptors),'Texture');
      end;
    Result.Pool:=SetInfo.descriptorPool;
    ImageInfo.sampler:=FSampler;
    ImageInfo.imageView:=Result.View;
    ImageInfo.imageLayout:=VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL;
    Write:=TVkWriteDescriptorSet.Make;
    Write.dstSet:=Result.Descriptors;
    Write.descriptorCount:=1;
    Write.descriptorType:=VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER;
    Write.pImageInfo:=@ImageInfo;
    vkUpdateDescriptorSets(FDevice,1,@Write,0,nil);

    { all levels }
    Regions:=nil;
    SetLength(Regions,Texture.LevelCount);
    Size:=0;
    for I:=0 to High(Regions) do
      begin
        Regions[I].bufferOffset:=Size;
        Regions[I].imageSubresource.aspectMask:=VK_IMAGE_ASPECT_COLOR_BIT;
        Regions[I].imageSubresource.mipLevel:=I;
        Regions[I].imageSubresource.layerCount:=1;
        Regions[I].imageExtent.width:=Max(Texture.Width shr I,1);
        Regions[I].imageExtent.height:=Max(Texture.Height shr I,1);
        Regions[I].imageExtent.depth:=1;
        Inc(Size,SizeUInt(Regions[I].imageExtent.width)*Regions[I].imageExtent.height*4);
      end;
    P:=Allocate(Size,Source,Offset);
    for I:=0 to High(Regions) do
      begin
        Move(Texture.LevelPixels[I]^,P[Regions[I].bufferOffset],
          SizeUInt(Regions[I].imageExtent.width)*Regions[I].imageExtent.height*4);
        Inc(Regions[I].bufferOffset,Offset);
      end;
    Barrier:=TVkImageMemoryBarrier.Make;
    Barrier.dstAccessMask:=VK_ACCESS_TRANSFER_WRITE_BIT;
    Barrier.oldLayout:=VK_IMAGE_LAYOUT_UNDEFINED;
    Barrier.newLayout:=VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL;
    Barrier.srcQueueFamilyIndex:=VK_QUEUE_FAMILY_IGNORED;
    Barrier.dstQueueFamilyIndex:=VK_QUEUE_FAMILY_IGNORED;
    Barrier.image:=Result.Image;
    Barrier.subresourceRange.aspectMask:=VK_IMAGE_ASPECT_COLOR_BIT;
    Barrier.subresourceRange.levelCount:=Texture.LevelCount;
    Barrier.subresourceRange.layerCount:=1;
    vkCmdPipelineBarrier(FFrames[FFrame].Commands,VK_PIPELINE_STAGE_TOP_OF_PIPE_BIT,VK_PIPELINE_STAGE_TRANSFER_BIT,0,
      0,nil,0,nil,1,@Barrier);
    vkCmdCopyBufferToImage(FFrames[FFrame].Commands,Source,Result.Image,VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL,
      Length(Regions),@Regions[0]);
    Barrier.srcAccessMask:=VK_ACCESS_TRANSFER_WRITE_BIT;
    Barrier.dstAccessMask:=VK_ACCESS_SHADER_READ_BIT;
    Barrier.oldLayout:=VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL;
    Barrier.newLayout:=VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL;
    vkCmdPipelineBarrier(FFrames[FFrame].Commands,VK_PIPELINE_STAGE_TRANSFER_BIT,VK_PIPELINE_STAGE_FRAGMENT_SHADER_BIT,0,
      0,nil,0,nil,1,@Barrier);
    FTextures.Add(Result.Version,Result);
  except
    FreeTexture(Result);
    raise;
  end;
end;


procedure TVulkanRenderer.FreeMesh(M : TMeshCopy);
begin
  vkDestroyBuffer(FDevice,M.Buffer,nil);
  ReleaseMemory(M.Memory);
  M.Free;
end;


procedure TVulkanRenderer.FreeTexture(T : TTextureCopy);
begin
  if T.Descriptors<>VK_NULL_HANDLE then
    vkFreeDescriptorSets(FDevice,T.Pool,1,@T.Descriptors);
  vkDestroyImageView(FDevice,T.View,nil);
  vkDestroyImage(FDevice,T.Image,nil);
  ReleaseMemory(T.Memory);
  T.Free;
end;


{ Frees the copies that were not used lately, which includes old versions of
  meshes that change all the time. }
procedure TVulkanRenderer.FreeUnused;
var
  I,Old : Integer;
  Size : QWord;
  Limit : QWord;
begin
  if FFrameNumber mod 16<>0 then
    exit;
  Size:=0;
  for I:=0 to FBlocks.Count-1 do
    Inc(Size,TMemoryBlock(FBlocks[I]).Size);
  Limit:=KeepFrames;
  { if much memory is used, everything that the graphics chip cannot be using any more }
  if Size>256*1024*1024 then
    Limit:=FramesInFlight+1;
  Old:=0;
  for I:=0 to High(FMeshes.Items) do
    if Assigned(FMeshes.Items[I]) and (TMeshCopy(FMeshes.Items[I]).LastUse+Limit<FFrameNumber) then
      begin
        FreeMesh(TMeshCopy(FMeshes.Items[I]));
        FMeshes.Items[I]:=nil;
        Inc(Old);
      end;
  if Old>0 then
    FMeshes.Rebuild((FMeshes.Count-Old)*2);
  Old:=0;
  for I:=0 to High(FTextures.Items) do
    if Assigned(FTextures.Items[I]) and (TTextureCopy(FTextures.Items[I]).LastUse+Limit<FFrameNumber) then
      begin
        FreeTexture(TTextureCopy(FTextures.Items[I]));
        FTextures.Items[I]:=nil;
        Inc(Old);
      end;
  if Old>0 then
    FTextures.Rebuild((FTextures.Count-Old)*2);
end;

{ ---------------------------------------------------------------------
  Drawing
  ---------------------------------------------------------------------}

function TVulkanRenderer.HandleEvents : Boolean;
begin
  Result:=True;
  {$ifdef VKWINDOW}
  if Assigned(FWindow) then
    begin
      Result:=TX11Window(FWindow).HandleEvents;
      if (TX11Window(FWindow).Width<>FWidth) or (TX11Window(FWindow).Height<>FHeight) then
        FNewSize:=True;
    end;
  {$endif}
  if FNewSize and not FInFrame then
    begin
      Wait;
      DestroyTargets;
      CreateTargets;
    end;
end;


procedure TVulkanRenderer.BeginFrame(Background : LongWord);
var
  Info : TVkCommandBufferBeginInfo;
  I : Integer;
begin
  if FInFrame then
    raise EVulkan.Create('EndFrame is missing');
  if FNewSize then
    begin
      Wait;
      DestroyTargets;
      CreateTargets;
    end;
  Inc(FFrameNumber);
  FFrame:=FFrameNumber mod FramesInFlight;
  with FFrames[FFrame] do
    begin
      Check(vkWaitForFences(FDevice,1,@Done,VK_TRUE,High(QWord)),'End of the picture before');
      ResetChunks(FFrames[FFrame]);
      FreeUnused;
      Check(vkResetCommandPool(FDevice,Pool,0),'List of commands');
      Info:=TVkCommandBufferBeginInfo.Make;
      Info.flags:=VK_COMMAND_BUFFER_USAGE_ONE_TIME_SUBMIT_BIT;
      Check(vkBeginCommandBuffer(Commands,@Info),'List of commands');
    end;
  FBackground:=Background;
  for I:=0 to FBatchCount-1 do
    FBatches[I].Count:=0;
  FBatchCount:=0;
  FUploads:=False;
  FInFrame:=True;
end;


function TVulkanRenderer.AddBatch(Mesh : TMeshCopy;Texture : TTextureCopy;Side : Integer) : Integer;
begin
  if FBatchCount=Length(FBatches) then
    SetLength(FBatches,FBatchCount*2+16);
  Result:=FBatchCount;
  Inc(FBatchCount);
  FBatches[Result].Mesh:=Mesh;
  FBatches[Result].Texture:=Texture;
  FBatches[Result].Side:=Side;
  FBatches[Result].Buffer:=VK_NULL_HANDLE;
  FBatches[Result].Count:=0;
  FBatches[Result].Next:=-1;
end;


function Mirrored(A,B,C : PSingle) : Boolean;
begin
  Result:=A[0]*(B[1]*C[2]-B[2]*C[1])-A[1]*(B[0]*C[2]-B[2]*C[0])+A[2]*(B[0]*C[1]-B[1]*C[0])<0;
end;


procedure TVulkanRenderer.DrawMesh(Mesh : TSoftMesh;const Model : Tmatrix4_single;const Material : TSoftMaterial);
var
  M : TMeshCopy;
  T : TTextureCopy;
  Side,Nr : Integer;
  Instance : PRenderInstance;
  Camera : Tmatrix4_single;
begin
  NeedFrame;
  if (Mesh.VertexCount=0) or (Mesh.TriangleCount=0) then
    exit;
  M:=GetMesh(Mesh);
  T:=GetTexture(Material.Texture);
  Side:=0;
  if not Material.TwoSided then
    begin
      Camera:=View;
      { the rows do as well as the columns; the view can mirror everything once more }
      Side:=1+Ord(Mirrored(@Model.data[0],@Model.data[1],@Model.data[2])<>
                  Mirrored(@Camera.data[0],@Camera.data[1],@Camera.data[2]));
    end;
  Nr:=M.FirstBatch;
  while (Nr>=0) and ((FBatches[Nr].Texture<>T) or (FBatches[Nr].Side<>Side)) do
    Nr:=FBatches[Nr].Next;
  if Nr<0 then
    begin
      Nr:=AddBatch(M,T,Side);
      FBatches[Nr].Next:=M.FirstBatch;
      M.FirstBatch:=Nr;
    end;
  with FBatches[Nr] do
    begin
      if Count=Length(Instances) then
        SetLength(Instances,Count*2+4);
      Instance:=@Instances[Count];
      Inc(Count);
    end;
  Instance^.SetModel(Model);
  Instance^.Red:=Material.Red;
  Instance^.Green:=Material.Green;
  Instance^.Blue:=Material.Blue;
  Instance^.Specular:=Material.Specular;
end;


function TVulkanRenderer.AllocInstances(Count : Integer) : PRenderInstance;
var
  Buffer : TVkBuffer;
  Offset : TVkDeviceSize;
begin
  NeedFrame;
  if Count<0 then
    raise EVulkan.CreateFmt('%d instances are not possible',[Count]);
  Result:=Allocate(SizeUInt(Count)*SizeOf(TRenderInstance),Buffer,Offset);
end;


procedure TVulkanRenderer.DrawInstances(Mesh : TSoftMesh;Instances : PRenderInstance;Count : Integer;
  Texture : TSoftTexture;TwoSided : Boolean);
var
  I,Nr,Side,Chunk : Integer;
  Start : SizeUInt;
  M : TMeshCopy;
  Camera : Tmatrix4_single;
begin
  NeedFrame;
  if (Count<=0) or (Mesh.VertexCount=0) or (Mesh.TriangleCount=0) then
    exit;
  Chunk:=-1;
  with FFrames[FFrame] do
    for I:=0 to High(Chunks) do
      if (PByte(Instances)>=Chunks[I].Data) and (PByte(Instances)<Chunks[I].Data+Chunks[I].Used) then
        begin
          Chunk:=I;
          Start:=PByte(Instances)-Chunks[I].Data;
          if Start+SizeUInt(Count)*SizeOf(TRenderInstance)>Chunks[I].Used then
            raise EVulkan.Create('More instances than AllocInstances has returned');
        end;
  if Chunk<0 then
    raise EVulkan.Create('The instances must come from AllocInstances, after the last BeginFrame');
  M:=GetMesh(Mesh);
  Side:=0;
  if not TwoSided then
    begin
      Camera:=View;
      Side:=1+Ord(Mirrored(@Instances^.Model[0],@Instances^.Model[4],@Instances^.Model[8])<>
                  Mirrored(@Camera.data[0],@Camera.data[1],@Camera.data[2]));
    end;
  Nr:=AddBatch(M,GetTexture(Texture),Side);
  FBatches[Nr].Buffer:=FFrames[FFrame].Chunks[Chunk].Buffer;
  FBatches[Nr].Offset:=Start;
  FBatches[Nr].Count:=Count;
end;


{ Between the copies to the graphics chip, which are already in the list, and the end }
procedure TVulkanRenderer.RecordPicture;
var
  List : TVkCommandBuffer;
  Barrier : TVkMemoryBarrier;
  Info : TVkRenderPassBeginInfo;
  Clear : array[0..1] of TVkClearValue;
  Viewport : TVkViewport;
  Constants : TConstants;
  I,J,Side,K : Integer;
  Mesh : TMeshCopy;
  Texture : TTextureCopy;
  T : Single;
  Zero : TVkDeviceSize;
begin
  List:=FFrames[FFrame].Commands;
  for I:=0 to FBatchCount-1 do
    with FBatches[I] do
      if Buffer=VK_NULL_HANDLE then
        Move(Instances[0],Allocate(SizeUInt(Count)*SizeOf(TRenderInstance),Buffer,Offset)^,
          SizeUInt(Count)*SizeOf(TRenderInstance));
  if FUploads then
    begin
      Barrier:=TVkMemoryBarrier.Make;
      Barrier.srcAccessMask:=VK_ACCESS_TRANSFER_WRITE_BIT;
      Barrier.dstAccessMask:=VK_ACCESS_VERTEX_ATTRIBUTE_READ_BIT or VK_ACCESS_INDEX_READ_BIT;
      vkCmdPipelineBarrier(List,VK_PIPELINE_STAGE_TRANSFER_BIT,VK_PIPELINE_STAGE_VERTEX_INPUT_BIT,0,1,@Barrier,0,nil,0,nil);
    end;
  FillChar(Clear,SizeOf(Clear),0);
  Clear[0].color.float32[0]:=((FBackground shr 16) and $FF)/255;
  Clear[0].color.float32[1]:=((FBackground shr 8) and $FF)/255;
  Clear[0].color.float32[2]:=(FBackground and $FF)/255;
  { a window is opaque, and Pixels has 0 in the highest byte }
  Clear[0].color.float32[3]:=Ord(FSurface<>VK_NULL_HANDLE);
  Info:=TVkRenderPassBeginInfo.Make;
  Info.renderPass:=FRenderPass;
  Info.framebuffer:=FTargets[FTarget].Framebuffer;
  Info.renderArea.extent.width:=FWidth;
  Info.renderArea.extent.height:=FHeight;
  Info.clearValueCount:=2;
  Info.pClearValues:=@Clear;
  vkCmdBeginRenderPass(List,@Info,VK_SUBPASS_CONTENTS_INLINE);
  Viewport:=Default(TVkViewport);
  Viewport.width:=FWidth;
  Viewport.height:=FHeight;
  Viewport.maxDepth:=1;
  vkCmdSetViewport(List,0,1,@Viewport);
  vkCmdSetScissor(List,0,1,@Info.renderArea);
  T:=Sin(FieldOfView/2)/Cos(FieldOfView/2);
  for J:=0 to 2 do
    begin
      for K:=0 to 3 do
        Constants.View[J,K]:=View.data[J,K];
      Constants.Light[J]:=View.data[J,0]*Light.data[0]+View.data[J,1]*Light.data[1]+View.data[J,2]*Light.data[2];
    end;
  Constants.Light[3]:=0;
  Constants.ScaleX:=FHeight/(T*FWidth);
  { the Y axis of Vulkan points downwards }
  Constants.ScaleY:=-1/T;
  Constants.NearPlane:=NearPlane;
  Constants.Ambient:=Ambient;
  vkCmdPushConstants(List,FLayout,VK_SHADER_STAGE_VERTEX_BIT,0,SizeOf(Constants),@Constants);
  Mesh:=nil;
  Texture:=nil;
  Side:=-1;
  Zero:=0;
  for I:=0 to FBatchCount-1 do
    begin
      if FBatches[I].Side<>Side then
        begin
          Side:=FBatches[I].Side;
          vkCmdBindPipeline(List,VK_PIPELINE_BIND_POINT_GRAPHICS,FPipelines[Side]);
        end;
      if FBatches[I].Texture<>Texture then
        begin
          Texture:=FBatches[I].Texture;
          vkCmdBindDescriptorSets(List,VK_PIPELINE_BIND_POINT_GRAPHICS,FLayout,0,1,@Texture.Descriptors,0,nil);
        end;
      if FBatches[I].Mesh<>Mesh then
        begin
          Mesh:=FBatches[I].Mesh;
          vkCmdBindVertexBuffers(List,0,1,@Mesh.Buffer,@Zero);
          vkCmdBindIndexBuffer(List,Mesh.Buffer,Mesh.IndexOffset,VK_INDEX_TYPE_UINT32);
        end;
      vkCmdBindVertexBuffers(List,1,1,@FBatches[I].Buffer,@FBatches[I].Offset);
      vkCmdDrawIndexed(List,Mesh.IndexCount,FBatches[I].Count,0,0,0);
    end;
  FDrawCalls:=FBatchCount;
  vkCmdEndRenderPass(List);
end;


procedure TVulkanRenderer.EndFrame;
var
  Submit : TVkSubmitInfo;
  Present : TVkPresentInfoKHR;
  Stage : TVkPipelineStageFlags;
  R : TVkResult;
  Visible : Boolean;
begin
  NeedFrame;
  { also after an exception }
  FInFrame:=False;
  Visible:=FTargets<>nil;
  FTarget:=0;
  with FFrames[FFrame] do
    begin
      if Visible and (FSurface<>VK_NULL_HANDLE) then
        begin
          R:=vkAcquireNextImageKHR(FDevice,FSwapchain,High(QWord),ImageReady,VK_NULL_HANDLE,@FTarget);
          if R=VK_ERROR_OUT_OF_DATE_KHR then
            begin
              { the window has another size now }
              Wait;
              DestroyTargets;
              CreateTargets;
              Visible:=FTargets<>nil;
              if Visible then
                R:=vkAcquireNextImageKHR(FDevice,FSwapchain,High(QWord),ImageReady,VK_NULL_HANDLE,@FTarget);
            end;
          if R=VK_ERROR_OUT_OF_DATE_KHR then
            begin
              Visible:=False;
              FNewSize:=True;
            end
          else
            Check(R,'Next picture of the window');
          if R=VK_SUBOPTIMAL_KHR then
            FNewSize:=True;
        end;
      if Visible then
        RecordPicture;
      Check(vkEndCommandBuffer(Commands),'List of commands');
      Submit:=TVkSubmitInfo.Make;
      Submit.commandBufferCount:=1;
      Submit.pCommandBuffers:=@Commands;
      if Visible and (FSurface<>VK_NULL_HANDLE) then
        begin
          Stage:=VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT;
          Submit.waitSemaphoreCount:=1;
          Submit.pWaitSemaphores:=@ImageReady;
          Submit.pWaitDstStageMask:=@Stage;
          Submit.signalSemaphoreCount:=1;
          Submit.pSignalSemaphores:=@FTargets[FTarget].Finished;
        end;
      Check(vkResetFences(FDevice,1,@Done),'Fence');
      Check(vkQueueSubmit(FQueue,1,@Submit,Done),'Drawing');
    end;
  FPictureRead:=False;
  if Visible and (FSurface<>VK_NULL_HANDLE) then
    begin
      Present:=TVkPresentInfoKHR.Make;
      Present.waitSemaphoreCount:=1;
      Present.pWaitSemaphores:=@FTargets[FTarget].Finished;
      Present.swapchainCount:=1;
      Present.pSwapchains:=@FSwapchain;
      Present.pImageIndices:=@FTarget;
      R:=vkQueuePresentKHR(FQueue,@Present);
      if (R=VK_ERROR_OUT_OF_DATE_KHR) or (R=VK_SUBOPTIMAL_KHR) then
        FNewSize:=True
      else
        Check(R,'Showing the picture');
    end;
end;


function TVulkanRenderer.GetPixels : PLongWord;
var
  Chunk : TArenaChunk;
  Info : TVkCommandBufferBeginInfo;
  Region : TVkBufferImageCopy;
  Barrier : TVkMemoryBarrier;
  Submit : TVkSubmitInfo;
  PoolInfo : TVkCommandPoolCreateInfo;
  BufferInfo : TVkCommandBufferAllocateInfo;
  Pool : TVkCommandPool;
  List : TVkCommandBuffer;
begin
  if FSurface<>VK_NULL_HANDLE then
    raise EVulkan.Create('The pixels of a window cannot be read');
  if FPicture=nil then
    SetLength(FPicture,SizeInt(FWidth)*FHeight);
  Result:=@FPicture[0];
  if FPictureRead or (FFrameNumber=0) or ((FFrameNumber=1) and FInFrame) then
    exit;
  CreateBuffer(Length(FPicture)*SizeOf(LongWord),VK_BUFFER_USAGE_TRANSFER_DST_BIT,
    VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT or VK_MEMORY_PROPERTY_HOST_COHERENT_BIT,VK_MEMORY_PROPERTY_HOST_CACHED_BIT,Chunk);
  Pool:=VK_NULL_HANDLE;
  try
    PoolInfo:=TVkCommandPoolCreateInfo.Make;
    PoolInfo.queueFamilyIndex:=FFamily;
    Check(vkCreateCommandPool(FDevice,@PoolInfo,nil,@Pool),'List of commands');
    BufferInfo:=TVkCommandBufferAllocateInfo.Make;
    BufferInfo.commandPool:=Pool;
    BufferInfo.level:=VK_COMMAND_BUFFER_LEVEL_PRIMARY;
    BufferInfo.commandBufferCount:=1;
    Check(vkAllocateCommandBuffers(FDevice,@BufferInfo,@List),'List of commands');
    Info:=TVkCommandBufferBeginInfo.Make;
    Info.flags:=VK_COMMAND_BUFFER_USAGE_ONE_TIME_SUBMIT_BIT;
    Check(vkBeginCommandBuffer(List,@Info),'List of commands');
    Region:=Default(TVkBufferImageCopy);
    Region.imageSubresource.aspectMask:=VK_IMAGE_ASPECT_COLOR_BIT;
    Region.imageSubresource.layerCount:=1;
    Region.imageExtent.width:=FWidth;
    Region.imageExtent.height:=FHeight;
    Region.imageExtent.depth:=1;
    vkCmdCopyImageToBuffer(List,FTargets[0].Image,VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL,Chunk.Buffer,1,@Region);
    Barrier:=TVkMemoryBarrier.Make;
    Barrier.srcAccessMask:=VK_ACCESS_TRANSFER_WRITE_BIT;
    Barrier.dstAccessMask:=VK_ACCESS_HOST_READ_BIT;
    vkCmdPipelineBarrier(List,VK_PIPELINE_STAGE_TRANSFER_BIT,VK_PIPELINE_STAGE_HOST_BIT,0,1,@Barrier,0,nil,0,nil);
    Check(vkEndCommandBuffer(List),'List of commands');
    Submit:=TVkSubmitInfo.Make;
    Submit.commandBufferCount:=1;
    Submit.pCommandBuffers:=@List;
    Check(vkQueueSubmit(FQueue,1,@Submit,VK_NULL_HANDLE),'Reading the picture');
    Wait;
    Move(Chunk.Data^,FPicture[0],Length(FPicture)*SizeOf(LongWord));
    FPictureRead:=True;
  finally
    vkDestroyCommandPool(FDevice,Pool,nil);
    DestroyBuffer(Chunk);
  end;
end;

end.
