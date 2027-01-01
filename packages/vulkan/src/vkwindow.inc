{
    This file is part of the Free Component Library.
    Copyright (c) 2027 by the PARMA developers

    A window for vulkanrender, where there is an X server.

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

 **********************************************************************}

{$if defined(unix) and not defined(darwin) and not defined(android)}
{$define VKWINDOW}

{ libX11 is loaded when a window is opened, so that programs without a window don't
  need it. That's why this doesn't use the unit xlib, which links it. }

type
  TXEvent = record
    case Integer of
      0: (EventType : LongInt);
      { the largest event }
      1: (Space : array[0..23] of PtrInt);
      2: (Configure : record
            EventType : LongInt;
            Serial : PtrUInt;
            SendEvent : LongInt;
            Display : Pointer;
            Event,Window : PtrUInt;
            X,Y,Width,Height : LongInt;
          end);
      3: (Message : record
            EventType : LongInt;
            Serial : PtrUInt;
            SendEvent : LongInt;
            Display : Pointer;
            Window,MessageType : PtrUInt;
            Format : LongInt;
            Data : array[0..4] of PtrInt;
          end);
  end;

  TX11Window = class
  private
    FLibrary : TLibHandle;
    FDisplay : Pointer;
    FHandle : PtrUInt;
    FDeleteMessage : PtrUInt;
    FClosed : Boolean;
    FWidth,FHeight : Integer;
    { functions of libX11 }
    XPending : function(Display : Pointer) : LongInt;cdecl;
    XNextEvent : function(Display : Pointer;out Event : TXEvent) : LongInt;cdecl;
    XLookupKeysym : function(var Event : TXEvent;Index : LongInt) : PtrUInt;cdecl;
    XDestroyWindow : function(Display : Pointer;Window : PtrUInt) : LongInt;cdecl;
    XCloseDisplay : function(Display : Pointer) : LongInt;cdecl;
    function Load(const Name : String) : CodePointer;
  public
    constructor Create(const Title : String;AWidth,AHeight : Integer);
    destructor Destroy;override;
    function CreateSurface(AInstance : TVkInstance) : TVkSurfaceKHR;
    function HandleEvents : Boolean;
    property Width : Integer read FWidth;
    property Height : Integer read FHeight;
  end;

function TX11Window.Load(const Name : String) : CodePointer;
begin
  Result:=GetProcedureAddress(FLibrary,Name);
  if Result=nil then
    raise EVulkan.Create('libX11 has no '+Name);
end;


constructor TX11Window.Create(const Title : String;AWidth,AHeight : Integer);
const
  KeyPressMask = 1;
  StructureNotifyMask = 1 shl 17;
var
  XOpenDisplay : function(Name : PAnsiChar) : Pointer;cdecl;
  XDefaultRootWindow : function(Display : Pointer) : PtrUInt;cdecl;
  XCreateSimpleWindow : function(Display : Pointer;Parent : PtrUInt;X,Y : LongInt;Width,Height,Border : LongWord;
    BorderColor,Background : PtrUInt) : PtrUInt;cdecl;
  XStoreName : function(Display : Pointer;Window : PtrUInt;Name : PAnsiChar) : LongInt;cdecl;
  XSelectInput : function(Display : Pointer;Window : PtrUInt;Mask : PtrInt) : LongInt;cdecl;
  XInternAtom : function(Display : Pointer;Name : PAnsiChar;OnlyIfExists : LongInt) : PtrUInt;cdecl;
  XSetWMProtocols : function(Display : Pointer;Window : PtrUInt;Protocols : PPtrUInt;Count : LongInt) : LongInt;cdecl;
  XMapWindow : function(Display : Pointer;Window : PtrUInt) : LongInt;cdecl;
begin
  FLibrary:=LoadLibrary('libX11.so.6');
  if FLibrary=NilHandle then
    FLibrary:=LoadLibrary('libX11.so');
  if FLibrary=NilHandle then
    raise EVulkan.Create('libX11 is not installed');
  CodePointer(XOpenDisplay):=Load('XOpenDisplay');
  CodePointer(XDefaultRootWindow):=Load('XDefaultRootWindow');
  CodePointer(XCreateSimpleWindow):=Load('XCreateSimpleWindow');
  CodePointer(XStoreName):=Load('XStoreName');
  CodePointer(XSelectInput):=Load('XSelectInput');
  CodePointer(XInternAtom):=Load('XInternAtom');
  CodePointer(XSetWMProtocols):=Load('XSetWMProtocols');
  CodePointer(XMapWindow):=Load('XMapWindow');
  CodePointer(XPending):=Load('XPending');
  CodePointer(XNextEvent):=Load('XNextEvent');
  CodePointer(XLookupKeysym):=Load('XLookupKeysym');
  CodePointer(XDestroyWindow):=Load('XDestroyWindow');
  CodePointer(XCloseDisplay):=Load('XCloseDisplay');
  FDisplay:=XOpenDisplay(nil);
  if FDisplay=nil then
    raise EVulkan.Create('There is no X server');
  FWidth:=AWidth;
  FHeight:=AHeight;
  FHandle:=XCreateSimpleWindow(FDisplay,XDefaultRootWindow(FDisplay),0,0,AWidth,AHeight,0,0,0);
  XStoreName(FDisplay,FHandle,PAnsiChar(Title));
  XSelectInput(FDisplay,FHandle,KeyPressMask or StructureNotifyMask);
  { the window manager asks the program to close the window, instead of ending it }
  FDeleteMessage:=XInternAtom(FDisplay,'WM_DELETE_WINDOW',0);
  XSetWMProtocols(FDisplay,FHandle,@FDeleteMessage,1);
  XMapWindow(FDisplay,FHandle);
end;


destructor TX11Window.Destroy;
begin
  if FHandle<>0 then
    XDestroyWindow(FDisplay,FHandle);
  if Assigned(FDisplay) then
    XCloseDisplay(FDisplay);
  { libX11 itself stays loaded: drivers have registered functions in it }
  inherited Destroy;
end;


function TX11Window.CreateSurface(AInstance : TVkInstance) : TVkSurfaceKHR;
var
  Info : TVkXlibSurfaceCreateInfoKHR;
begin
  Result:=VK_NULL_HANDLE;
  if not Assigned(vkCreateXlibSurfaceKHR) then
    raise EVulkan.Create('This Vulkan cannot draw into windows of an X server');
  Info:=TVkXlibSurfaceCreateInfoKHR.Make;
  Info.dpy:=FDisplay;
  Info.window:=FHandle;
  if vkCreateXlibSurfaceKHR(AInstance,@Info,nil,@Result)<>VK_SUCCESS then
    Result:=VK_NULL_HANDLE;
end;


{ False: closed, or the Escape key was pressed }
function TX11Window.HandleEvents : Boolean;
const
  KeyPress = 2;
  ConfigureNotify = 22;
  ClientMessage = 33;
  EscapeKey = $FF1B;
var
  Event : TXEvent;
begin
  while XPending(FDisplay)>0 do
    begin
      XNextEvent(FDisplay,Event);
      case Event.EventType of
        KeyPress:
          if XLookupKeysym(Event,0)=EscapeKey then
            FClosed:=True;
        ConfigureNotify:
          begin
            FWidth:=Event.Configure.Width;
            FHeight:=Event.Configure.Height;
          end;
        ClientMessage:
          if PtrUInt(Event.Message.Data[0])=FDeleteMessage then
            FClosed:=True;
      end;
    end;
  Result:=not FClosed;
end;

{$endif}
