{ types }
const
  VK_NULL_HANDLE = 0;

  { major version shl 22 or minor version shl 12 or patch }
  VK_API_VERSION_1_0 = $400000;
  VK_API_VERSION_1_1 = $401000;
  VK_API_VERSION_1_2 = $402000;
  VK_API_VERSION_1_3 = $403000;
  VK_API_VERSION_1_4 = $404000;

type
  PPSingle = ^PSingle;
  PPLongWord = ^PLongWord;

  TVkBool32 = LongWord;
  TVkFlags = LongWord;
  TVkFlags64 = QWord;
  TVkDeviceSize = QWord;
  TVkDeviceAddress = QWord;
  TVkSampleMask = LongWord;
  TVkRemoteAddressNV = Pointer;

{ loading }
{ Loads the library and the functions that work without an instance. False: there is
  no Vulkan here. Also switches off the exceptions for floating point numbers in this
  thread, because drivers calculate with infinity and the like; threads that draw and
  were started before have to do the same: SetExceptionMask in the unit math. }
function LoadVulkan(const LibraryName : String = '') : Boolean;
{ After vkCreateInstance. Functions that are missing are nil }
procedure LoadVulkanInstance(Instance : TVkInstance);
{ After vkCreateDevice. Afterwards the functions only work with this device }
procedure LoadVulkanDevice(Device : TVkDevice);
{ After vkDestroyInstance }
procedure UnloadVulkan;

function VK_MAKE_API_VERSION(Variant,Major,Minor,Patch : LongWord) : LongWord;inline;
function VK_API_VERSION_VARIANT(Version : LongWord) : LongWord;inline;
function VK_API_VERSION_MAJOR(Version : LongWord) : LongWord;inline;
function VK_API_VERSION_MINOR(Version : LongWord) : LongWord;inline;
function VK_API_VERSION_PATCH(Version : LongWord) : LongWord;inline;

implementation

{$IFDEF FPC_DOTTEDUNITS}
uses
  System.DynLibs, System.Math;
{$ELSE FPC_DOTTEDUNITS}
uses
  dynlibs, math;
{$ENDIF FPC_DOTTEDUNITS}

type
  TCommand = record
    Name : PAnsiChar;
    Address : PCodePointer;
    { 0: needs nothing, 1: needs the instance, 2: needs the device }
    Level : Integer;
  end;

{ implementation }
var
  LibraryHandle : TLibHandle = NilHandle;

function LoadVulkan(const LibraryName : String) : Boolean;
const
  {$if defined(windows)}
  Names : array[0..0] of String = ('vulkan-1.dll');
  {$elseif defined(darwin)}
  { the loader of the Vulkan SDK, or MoltenVK alone, which implements Vulkan with Metal }
  Names : array[0..5] of String = ('libvulkan.1.dylib','libvulkan.dylib','libMoltenVK.dylib',
    '/opt/homebrew/lib/libvulkan.1.dylib','/opt/homebrew/lib/libMoltenVK.dylib','/usr/local/lib/libvulkan.1.dylib');
  {$else}
  Names : array[0..1] of String = ('libvulkan.so.1','libvulkan.so');
  {$endif}
var
  I : Integer;
begin
  if LibraryHandle<>NilHandle then
    exit(True);
  if LibraryName<>'' then
    LibraryHandle:=LoadLibrary(LibraryName)
  else
    for I:=0 to High(Names) do
      begin
        LibraryHandle:=LoadLibrary(Names[I]);
        if LibraryHandle<>NilHandle then
          break;
      end;
  Result:=LibraryHandle<>NilHandle;
  if not Result then
    exit;
  CodePointer(vkGetInstanceProcAddr):=GetProcedureAddress(LibraryHandle,'vkGetInstanceProcAddr');
  if not Assigned(vkGetInstanceProcAddr) then
    begin
      UnloadVulkan;
      exit(False);
    end;
  SetExceptionMask([exInvalidOp,exDenormalized,exZeroDivide,exOverflow,exUnderflow,exPrecision]);
  for I:=0 to High(Commands)-1 do
    if Commands[I].Level=0 then
      Commands[I].Address^:=CodePointer(vkGetInstanceProcAddr(nil,Commands[I].Name));
end;


procedure LoadVulkanInstance(Instance : TVkInstance);
var
  I : Integer;
begin
  for I:=0 to High(Commands)-1 do
    if Commands[I].Level>0 then
      Commands[I].Address^:=CodePointer(vkGetInstanceProcAddr(Instance,Commands[I].Name));
end;


procedure LoadVulkanDevice(Device : TVkDevice);
var
  I : Integer;
begin
  for I:=0 to High(Commands)-1 do
    if Commands[I].Level=2 then
      Commands[I].Address^:=CodePointer(vkGetDeviceProcAddr(Device,Commands[I].Name));
end;


procedure UnloadVulkan;
var
  I : Integer;
begin
  for I:=0 to High(Commands) do
    Commands[I].Address^:=nil;
  if LibraryHandle<>NilHandle then
    UnloadLibrary(LibraryHandle);
  LibraryHandle:=NilHandle;
end;


function VK_MAKE_API_VERSION(Variant,Major,Minor,Patch : LongWord) : LongWord;
begin
  Result:=Variant shl 29 or Major shl 22 or Minor shl 12 or Patch;
end;


function VK_API_VERSION_VARIANT(Version : LongWord) : LongWord;
begin
  Result:=Version shr 29;
end;


function VK_API_VERSION_MAJOR(Version : LongWord) : LongWord;
begin
  Result:=(Version shr 22) and $7F;
end;


function VK_API_VERSION_MINOR(Version : LongWord) : LongWord;
begin
  Result:=(Version shr 12) and $3FF;
end;


function VK_API_VERSION_PATCH(Version : LongWord) : LongWord;
begin
  Result:=Version and $FFF;
end;

end.
