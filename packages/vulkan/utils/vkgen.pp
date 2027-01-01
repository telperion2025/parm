{
    This file is part of the Free Component Library.
    Copyright (c) 2027 by the PARMA developers

    Writes the unit vulkan from Vulkan's official description, vk.xml.

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

 **********************************************************************}
{
  usage: vkgen vk.xml vulkan.pp

  vk.xml is in https://github.com/KhronosGroup/Vulkan-Headers, and in the Vulkan
  packages of most systems (/usr/share/vulkan/registry/vk.xml).

  Everything that vulkan.h has is written, for all systems, but no provisional
  extensions and not Vulkan SC. Program text that isn't generated is in the files
  vkhead.inc and vkcode.inc, next to this program's source.
}
program vkgen;

{$mode objfpc}{$H+}

uses
  SysUtils, Classes, contnrs, DOM, XMLRead;

type
  { a type, constant or command, by its name }
  TItem = class
    Name : String;
    Node : TDOMElement;
    { the same under another name }
    Alias : String;
    Category : String;
    Needed,Written : Boolean;
  end;

  TEnumValue = class
    Name,Alias : String;
    Value : Int64;
  end;

  TEnum = class
    Bits,Wide : Boolean;
    { of TEnumValue }
    Values : TFPHashObjectList;
    constructor Create;
  end;

  { one member of a structure or parameter of a function }
  TDeclaration = record
    Name,CType : String;
    { * after the type }
    Stars : Integer;
    { the part between [ and ], with a comma between several }
    Dimensions : String;
    { of a bit field, otherwise 0 }
    Bits : Integer;
  end;

var
  Types,Commands,Enums,Constants : TFPHashObjectList;
  { for constants of extensions }
  ExtensionLines : TStringList;
  PointerPointers : TStringList;
  Output : TStringList;
  CommandOrder : TStringList;
  HeaderVersion : String;

constructor TEnum.Create;
begin
  Values:=TFPHashObjectList.Create;
end;


procedure Fail(const Message : String);
begin
  WriteLn(StdErr,'vkgen: ',Message);
  Halt(1);
end;


procedure Put(const S : String = '');
begin
  Output.Add(S);
end;

{ ---------------------------------------------------------------------
  Reading
  ---------------------------------------------------------------------}

function Attribute(Node : TDOMElement;const Name : String) : String;
begin
  Result:=String(Node.GetAttribute(DOMString(Name)));
end;


function Text(Node : TDOMNode) : String;
begin
  Result:=String(Node.TextContent);
end;


function HasWord(const List,AWord : String) : Boolean;
begin
  Result:=Pos(','+AWord+',',','+List+',')>0;
end;


{ not only for Vulkan SC }
function ForVulkan(Node : TDOMElement) : Boolean;
begin
  Result:=(Attribute(Node,'api')='') or HasWord(Attribute(Node,'api'),'vulkan');
end;


function Child(Node : TDOMNode;const Name : String) : TDOMElement;
begin
  Result:=TDOMElement(Node.FindNode(DOMString(Name)));
end;


{ The next element after Node, or the first one in Parent }
function NextElement(Parent,Node : TDOMNode) : TDOMElement;
begin
  if Node=nil then
    Node:=Parent.FirstChild
  else
    Node:=Node.NextSibling;
  while Assigned(Node) and not (Node is TDOMElement) do
    Node:=Node.NextSibling;
  Result:=TDOMElement(Node);
end;


function FindItem(List : TFPHashObjectList;const Name : String) : TItem;
begin
  Result:=TItem(List.Find(Name));
end;


procedure AddItem(List : TFPHashObjectList;const Name : String;Node : TDOMElement);
var
  Item : TItem;
begin
  if FindItem(List,Name)<>nil then
    Fail(Name+' is there twice');
  Item:=TItem.Create;
  Item.Name:=Name;
  Item.Node:=Node;
  Item.Alias:=Attribute(Node,'alias');
  Item.Category:=Attribute(Node,'category');
  List.Add(Name,Item);
end;


procedure ReadTypes(Parent : TDOMElement);
var
  Node,Name : TDOMElement;
  S : String;
begin
  Node:=NextElement(Parent,nil);
  while Assigned(Node) do
    begin
      if (Node.TagName='type') and ForVulkan(Node) then
        begin
          S:=Attribute(Node,'name');
          Name:=Child(Node,'name');
          if (S='') and Assigned(Name) then
            S:=Text(Name);
          if (S='') and Assigned(Child(Node,'proto')) then
            S:=Text(Child(Child(Node,'proto'),'name'));
          if S='VK_HEADER_VERSION' then
            HeaderVersion:=Trim(Copy(Text(Node),Pos(S,Text(Node))+Length(S),MaxInt));
          if S<>'' then
            AddItem(Types,S,Node);
        end;
      Node:=NextElement(Parent,Node);
    end;
end;


procedure ReadCommands(Parent : TDOMElement);
var
  Node : TDOMElement;
  S : String;
begin
  Node:=NextElement(Parent,nil);
  while Assigned(Node) do
    begin
      if (Node.TagName='command') and ForVulkan(Node) then
        begin
          S:=Attribute(Node,'name');
          if S='' then
            S:=Text(Child(Child(Node,'proto'),'name'));
          AddItem(Commands,S,Node);
        end;
      Node:=NextElement(Parent,Node);
    end;
end;


function GetEnum(const Name : String) : TEnum;
begin
  Result:=TEnum(Enums.Find(Name));
  if Result=nil then
    begin
      Result:=TEnum.Create;
      Result.Bits:=Pos('FlagBits',Name)>0;
      Enums.Add(Name,Result);
    end;
end;


procedure AddEnumValue(Enum : TEnum;Node : TDOMElement;ExtensionNumber : Integer);
var
  V : TEnumValue;
  S : String;
begin
  if not ForVulkan(Node) or Assigned(Enum.Values.Find(Attribute(Node,'name'))) then
    exit;
  V:=TEnumValue.Create;
  V.Name:=Attribute(Node,'name');
  V.Alias:=Attribute(Node,'alias');
  if V.Alias='' then
    if Attribute(Node,'bitpos')<>'' then
      V.Value:=Int64(QWord(1) shl StrToInt(Attribute(Node,'bitpos')))
    else if Attribute(Node,'offset')<>'' then
      begin
        if Attribute(Node,'extnumber')<>'' then
          ExtensionNumber:=StrToInt(Attribute(Node,'extnumber'));
        V.Value:=1000000000+(ExtensionNumber-1)*1000+StrToInt(Attribute(Node,'offset'));
        if Attribute(Node,'dir')='-' then
          V.Value:=-V.Value;
      end
    else
      begin
        S:=UpperCase(Attribute(Node,'value'));
        while (S<>'') and (S[Length(S)] in ['U','L']) do
          SetLength(S,Length(S)-1);
        V.Value:=StrToInt64(StringReplace(S,'0X','$',[]));
      end;
  Enum.Values.Add(V.Name,V);
end;


procedure ReadEnums(Parent : TDOMElement);
var
  Node : TDOMElement;
  Enum : TEnum;
begin
  Enum:=nil;
  if Attribute(Parent,'type')<>'constants' then
    begin
      Enum:=GetEnum(Attribute(Parent,'name'));
      Enum.Bits:=Attribute(Parent,'type')='bitmask';
      Enum.Wide:=Attribute(Parent,'bitwidth')='64';
    end;
  Node:=NextElement(Parent,nil);
  while Assigned(Node) do
    begin
      if Node.TagName='enum' then
        if Assigned(Enum) then
          AddEnumValue(Enum,Node,0)
        else if ForVulkan(Node) then
          AddItem(Constants,Attribute(Node,'name'),Node);
      Node:=NextElement(Parent,Node);
    end;
end;


function ReadDeclaration(Node : TDOMElement) : TDeclaration;
var
  Part : TDOMNode;
  S : String;
  P : Integer;
begin
  Result:=Default(TDeclaration);
  Part:=Node.FirstChild;
  while Assigned(Part) do
    begin
      if Part is TDOMElement then
        begin
          if TDOMElement(Part).TagName='type' then
            Result.CType:=Text(Part)
          else if TDOMElement(Part).TagName='name' then
            Result.Name:=Text(Part);
        end;
      if (Part.NodeType=TEXT_NODE) or ((Part is TDOMElement) and (TDOMElement(Part).TagName='enum')) then
        begin
          S:=Text(Part);
          if Result.Name='' then
            begin
              for P:=1 to Length(S) do
                if S[P]='*' then
                  Inc(Result.Stars);
            end
          else
            Result.Dimensions:=Result.Dimensions+Trim(S);
        end;
      Part:=Part.NextSibling;
    end;
  S:=Result.Dimensions;
  if Copy(S,1,1)=':' then
    begin
      Result.Bits:=StrToInt(Copy(S,2,MaxInt));
      Result.Dimensions:='';
    end
  else if S<>'' then
    Result.Dimensions:=StringReplace(Copy(S,2,Length(S)-2),'][',',',[rfReplaceAll]);
end;

{ ---------------------------------------------------------------------
  What is needed
  ---------------------------------------------------------------------}

procedure NeedType(const Name : String);forward;

procedure NeedDeclarations(Parent : TDOMElement);
var
  Node : TDOMElement;
begin
  Node:=NextElement(Parent,nil);
  while Assigned(Node) do
    begin
      if ForVulkan(Node) then
        if (Node.TagName='member') or (Node.TagName='param') or (Node.TagName='proto') then
          NeedType(ReadDeclaration(Node).CType)
        { the other types of bitmask }
        else if Node.TagName='type' then
          NeedType(Text(Node));
      Node:=NextElement(Parent,Node);
    end;
end;


procedure NeedType(const Name : String);
var
  Item : TItem;
begin
  Item:=FindItem(Types,Name);
  if (Item=nil) or Item.Needed then
    exit;
  Item.Needed:=True;
  if Item.Alias<>'' then
    NeedType(Item.Alias)
  else if Item.Category<>'define' then
    begin
      NeedDeclarations(Item.Node);
      if Item.Category='bitmask' then
        begin
          NeedType(Attribute(Item.Node,'requires'));
          NeedType(Attribute(Item.Node,'bitvalues'));
        end;
    end;
end;


procedure NeedCommand(const Name : String);
var
  Item : TItem;
begin
  Item:=FindItem(Commands,Name);
  if Item=nil then
    Fail('unknown command '+Name);
  if Item.Needed then
    exit;
  Item.Needed:=True;
  if Item.Alias<>'' then
    { its type is used }
    NeedCommand(Item.Alias)
  else
    NeedDeclarations(Item.Node);
  CommandOrder.Add(Name);
end;


procedure ReadRequirements(Parent : TDOMElement;ExtensionNumber : Integer);
var
  Group,Node : TDOMElement;
  S,Name : String;
begin
  Group:=NextElement(Parent,nil);
  while Assigned(Group) do
    begin
      if (Group.TagName='require') and ForVulkan(Group) then
        begin
          Node:=NextElement(Group,nil);
          while Assigned(Node) do
            begin
              Name:=Attribute(Node,'name');
              if Node.TagName='type' then
                NeedType(Name)
              else if Node.TagName='command' then
                NeedCommand(Name)
              else if (Node.TagName='enum') and ForVulkan(Node) then
                if Attribute(Node,'extends')<>'' then
                  AddEnumValue(GetEnum(Attribute(Node,'extends')),Node,ExtensionNumber)
                else
                  begin
                    S:=Attribute(Node,'value');
                    if S='' then
                      S:=Attribute(Node,'alias');
                    if (S<>'') and (FindItem(Constants,Name)=nil) and
                       (ExtensionLines.IndexOfName(Name)<0) then
                      begin
                        if S[1]='"' then
                          S:=''''+Copy(S,2,Length(S)-2)+'''';
                        ExtensionLines.Add(Name+'='+S);
                      end;
                  end;
              Node:=NextElement(Group,Node);
            end;
        end;
      Group:=NextElement(Parent,Group);
    end;
end;


procedure ReadExtensions(Parent : TDOMElement);
var
  Node : TDOMElement;
begin
  Node:=NextElement(Parent,nil);
  while Assigned(Node) do
    begin
      if (Node.TagName='extension') and HasWord(Attribute(Node,'supported'),'vulkan') and
         (Attribute(Node,'provisional')<>'true') and (Attribute(Node,'platform')<>'provisional') then
        ReadRequirements(Node,StrToInt(Attribute(Node,'number')));
      Node:=NextElement(Parent,Node);
    end;
end;

{ ---------------------------------------------------------------------
  Names
  ---------------------------------------------------------------------}

type
  TTypeName = record
    { a pointer to it is called Pointer, and a pointer to that PointerPointer }
    C,Pascal,Pointer,PointerPointer : String;
  end;

const
  { Handles of other libraries are only passed on, so Pointer is enough for them.
    Types that aren't here and not in vk.xml's own ones are only used through pointers }
  TypeNames : array[0..36] of TTypeName = (
    (C:'void';Pascal:'';Pointer:'Pointer';PointerPointer:'PPointer'),
    (C:'char';Pascal:'AnsiChar';Pointer:'PAnsiChar';PointerPointer:'PPAnsiChar'),
    (C:'float';Pascal:'Single';Pointer:'PSingle';PointerPointer:'PPSingle'),
    (C:'double';Pascal:'Double';Pointer:'PDouble';PointerPointer:''),
    (C:'int8_t';Pascal:'ShortInt';Pointer:'PShortInt';PointerPointer:''),
    (C:'uint8_t';Pascal:'Byte';Pointer:'PByte';PointerPointer:'PPByte'),
    (C:'int16_t';Pascal:'SmallInt';Pointer:'PSmallInt';PointerPointer:''),
    (C:'uint16_t';Pascal:'Word';Pointer:'PWord';PointerPointer:''),
    (C:'int32_t';Pascal:'LongInt';Pointer:'PLongInt';PointerPointer:''),
    (C:'uint32_t';Pascal:'LongWord';Pointer:'PLongWord';PointerPointer:'PPLongWord'),
    (C:'int64_t';Pascal:'Int64';Pointer:'PInt64';PointerPointer:''),
    (C:'uint64_t';Pascal:'QWord';Pointer:'PQWord';PointerPointer:''),
    (C:'int';Pascal:'LongInt';Pointer:'PLongInt';PointerPointer:''),
    (C:'size_t';Pascal:'SizeUInt';Pointer:'PSizeUInt';PointerPointer:''),
    { unsigned long where there is an X server }
    (C:'Window';Pascal:'PtrUInt';Pointer:'PPtrUInt';PointerPointer:''),
    (C:'VisualID';Pascal:'PtrUInt';Pointer:'PPtrUInt';PointerPointer:''),
    (C:'RROutput';Pascal:'PtrUInt';Pointer:'PPtrUInt';PointerPointer:''),
    (C:'xcb_window_t';Pascal:'LongWord';Pointer:'PLongWord';PointerPointer:''),
    (C:'xcb_visualid_t';Pascal:'LongWord';Pointer:'PLongWord';PointerPointer:''),
    (C:'HINSTANCE';Pascal:'Pointer';Pointer:'PPointer';PointerPointer:''),
    (C:'HWND';Pascal:'Pointer';Pointer:'PPointer';PointerPointer:''),
    (C:'HMONITOR';Pascal:'Pointer';Pointer:'PPointer';PointerPointer:''),
    (C:'HANDLE';Pascal:'Pointer';Pointer:'PPointer';PointerPointer:''),
    (C:'DWORD';Pascal:'LongWord';Pointer:'PLongWord';PointerPointer:''),
    (C:'LPCWSTR';Pascal:'PWideChar';Pointer:'PPWideChar';PointerPointer:''),
    (C:'zx_handle_t';Pascal:'LongWord';Pointer:'PLongWord';PointerPointer:''),
    (C:'GgpStreamDescriptor';Pascal:'LongWord';Pointer:'PLongWord';PointerPointer:''),
    (C:'GgpFrameToken';Pascal:'QWord';Pointer:'PQWord';PointerPointer:''),
    (C:'IOSurfaceRef';Pascal:'Pointer';Pointer:'PPointer';PointerPointer:''),
    (C:'MTLDevice_id';Pascal:'Pointer';Pointer:'PPointer';PointerPointer:''),
    (C:'MTLCommandQueue_id';Pascal:'Pointer';Pointer:'PPointer';PointerPointer:''),
    (C:'MTLBuffer_id';Pascal:'Pointer';Pointer:'PPointer';PointerPointer:''),
    (C:'MTLTexture_id';Pascal:'Pointer';Pointer:'PPointer';PointerPointer:''),
    (C:'MTLSharedEvent_id';Pascal:'Pointer';Pointer:'PPointer';PointerPointer:''),
    { the C type is a structure, but it's always used through a pointer }
    (C:'OHNativeWindow';Pascal:'';Pointer:'Pointer';PointerPointer:'PPointer'),
    { enumerations of the video headers }
    (C:'StdVideo*Idc';Pascal:'LongInt';Pointer:'PLongInt';PointerPointer:''),
    (C:'StdVideo*';Pascal:'LongInt';Pointer:'Pointer';PointerPointer:'PPointer')
  );

  Reserved : array[0..73] of String = (
    'and','array','as','asm','begin','case','class','const','constructor','destructor','dispinterface',
    'div','do','downto','else','end','except','exports','file','finalization','finally','for','function',
    'goto','if','implementation','in','inherited','initialization','inline','interface','is','label',
    'library','mod','nil','not','object','of','on','operator','or','out','packed','procedure','program',
    'property','raise','record','repeat','resourcestring','set','shl','shr','string','then','threadvar',
    'to','try','type','unit','until','uses','var','while','with','xor','true','false','self','result',
    'exit','break','continue');

function FieldName(const Name : String) : String;
var
  I : Integer;
begin
  for I:=0 to High(Reserved) do
    if SameText(Name,Reserved[I]) then
      exit(Name+'_');
  Result:=Name;
end;


function IsVulkanType(const Name : String) : Boolean;
begin
  Result:=(Copy(Name,1,2)='Vk') or (Copy(Name,1,4)='PFN_');
end;


function TypeName(const CType : String;Stars : Integer) : String;
var
  I : Integer;
  N : TTypeName;
begin
  Result:='';
  N:=Default(TTypeName);
  if Copy(CType,1,4)='PFN_' then
    begin
      N.Pascal:=CType;
      N.Pointer:='P'+CType;
    end
  else if Copy(CType,1,2)='Vk' then
    begin
      N.Pascal:='T'+CType;
      N.Pointer:='P'+CType;
      N.PointerPointer:='PP'+CType;
      if Stars=2 then
        PointerPointers.Add(CType);
    end
  else
    begin
      { other structures }
      N.Pointer:='Pointer';
      N.PointerPointer:='PPointer';
      for I:=0 to High(TypeNames) do
        if (TypeNames[I].C=CType) or
           ((TypeNames[I].C='StdVideo*Idc') and (Copy(CType,1,8)='StdVideo') and (Copy(CType,Length(CType)-2,3)='Idc')) or
           ((TypeNames[I].C='StdVideo*') and (Copy(CType,1,8)='StdVideo')) then
          begin
            N:=TypeNames[I];
            break;
          end;
    end;
  case Stars of
    0: Result:=N.Pascal;
    1: Result:=N.Pointer;
    2: Result:=N.PointerPointer;
  end;
  if Result='' then
    Fail('no name for '+CType+StringOfChar('*',Stars));
end;


function FieldType(const D : TDeclaration) : String;
var
  S : String;
  List : TStringArray;
begin
  Result:=TypeName(D.CType,D.Stars);
  if D.Dimensions='' then
    exit;
  S:='';
  List:=D.Dimensions.Split([',']);
  for S in List do
    if S[1] in ['0'..'9'] then
      Result:=Result+',0..'+IntToStr(StrToInt(S)-1)
    else
      Result:=Result+',0..'+S+'-1';
  Result:='array['+Copy(Result,Pos(',',Result)+1,MaxInt)+'] of '+Copy(Result,1,Pos(',',Result)-1);
end;


{ The whole type of a function, without the semicolon }
function FunctionType(Node : TDOMElement) : String;
var
  Param : TDOMElement;
  D : TDeclaration;
  S : String;
begin
  S:='';
  Param:=NextElement(Node,nil);
  while Assigned(Param) do
    begin
      if (Param.TagName='param') and ForVulkan(Param) then
        begin
          D:=ReadDeclaration(Param);
          { arrays are passed by their address }
          if D.Dimensions<>'' then
            Inc(D.Stars);
          if S<>'' then
            S:=S+';';
          S:=S+FieldName(D.Name)+' : '+TypeName(D.CType,D.Stars);
        end;
      Param:=NextElement(Node,Param);
    end;
  if S<>'' then
    S:='('+S+')';
  D:=ReadDeclaration(Child(Node,'proto'));
  if (D.CType='void') and (D.Stars=0) then
    Result:='procedure'+S
  else
    Result:='function'+S+' : '+TypeName(D.CType,D.Stars);
  Result:=Result+';VKAPI';
end;

{ ---------------------------------------------------------------------
  Writing
  ---------------------------------------------------------------------}

function CompareValues(A,B : Pointer) : Integer;
begin
  Result:=0;
  if TEnumValue(A).Value<TEnumValue(B).Value then
    Result:=-1
  else if TEnumValue(A).Value>TEnumValue(B).Value then
    Result:=1
  else
    Result:=CompareStr(TEnumValue(A).Name,TEnumValue(B).Name);
end;


function ConstantValue(S : String) : String;
begin
  Result:=S;
  if S='(~0U)' then
    Result:='$FFFFFFFF'
  else if S='(~1U)' then
    Result:='$FFFFFFFE'
  else if S='(~2U)' then
    Result:='$FFFFFFFD'
  else if S='(~0ULL)' then
    Result:='QWord($FFFFFFFFFFFFFFFF)'
  else if (S<>'') and (UpCase(S[Length(S)])='F') and (Pos('.',S)>0) then
    Result:=Copy(S,1,Length(S)-1)
  else if Pos('~',S)>0 then
    Fail('unknown constant '+S);
end;


procedure WriteConstants;
var
  I,J : Integer;
  Enum : TEnum;
  V : TEnumValue;
  Item : TItem;
  Name : String;
begin
  Put('const');
  Put('  { Version of the description that this unit was made from }');
  Put('  VK_HEADER_VERSION = '+HeaderVersion+';');
  Put;
  for I:=0 to Constants.Count-1 do
    begin
      Item:=TItem(Constants[I]);
      Name:=Item.Alias;
      if Name='' then
        Name:=ConstantValue(Attribute(Item.Node,'value'));
      Put('  '+Item.Name+' = '+Name+';');
    end;
  Put;
  for I:=0 to ExtensionLines.Count-1 do
    Put('  '+ExtensionLines.Names[I]+' = '+ExtensionLines.ValueFromIndex[I]+';');
  for I:=0 to Enums.Count-1 do
    begin
      Enum:=TEnum(Enums[I]);
      Name:=Enums.NameOfIndex(I);
      if not Enum.Bits or (FindItem(Types,Name)=nil) or not FindItem(Types,Name).Needed or (Enum.Values.Count=0) then
        continue;
      Put;
      Put('  { T'+Name+' }');
      for J:=0 to Enum.Values.Count-1 do
        begin
          V:=TEnumValue(Enum.Values[J]);
          if V.Alias='' then
            Put('  '+V.Name+' = $'+HexStr(V.Value,8+8*Ord(Enum.Wide))+';');
        end;
      for J:=0 to Enum.Values.Count-1 do
        begin
          V:=TEnumValue(Enum.Values[J]);
          if V.Alias<>'' then
            Put('  '+V.Name+' = '+V.Alias+';');
        end;
    end;
  Put;
end;


procedure WriteEnum(const Name : String);
var
  Enum : TEnum;
  Sorted : TList;
  I : Integer;
  V : TEnumValue;
  Last : Int64;
  S : String;
begin
  Enum:=TEnum(Enums.Find(Name));
  if Pos('FlagBits',Name)>0 then
    begin
      if Assigned(Enum) and Enum.Wide then
        Put('  T'+Name+' = TVkFlags64;')
      else
        Put('  T'+Name+' = TVkFlags;');
      exit;
    end;
  if (Enum=nil) or (Enum.Values.Count=0) then
    begin
      Put('  T'+Name+' = LongInt;');
      exit;
    end;
  Sorted:=TList.Create;
  for I:=0 to Enum.Values.Count-1 do
    if TEnumValue(Enum.Values[I]).Alias='' then
      Sorted.Add(Enum.Values[I]);
  Sorted.Sort(@CompareValues);
  Put('  T'+Name+' = (');
  S:='';
  Last:=Low(Int64);
  for I:=0 to Sorted.Count-1 do
    begin
      V:=TEnumValue(Sorted[I]);
      if V.Value=Last then
        { another name for the same one }
        V.Alias:=TEnumValue(Sorted[I-1]).Name
      else
        begin
          if S<>'' then
            Put(S+',');
          S:='    '+V.Name+' = '+IntToStr(V.Value);
        end;
      Last:=V.Value;
    end;
  Put(S+');');
  Sorted.Free;
end;


procedure WriteType(const Name : String);forward;

procedure WriteRecord(Item : TItem);
var
  Node : TDOMElement;
  D : TDeclaration;
  Indent,BitNames,BitComment,SType : String;
  Number,Bits : Integer;

  procedure EndBits;
  begin
    if Bits=0 then
      exit;
    if Bits<>32 then
      Fail('bit fields of '+Item.Name+' have '+IntToStr(Bits)+' bits');
    Put(Indent+'{ from the lowest bit on: '+BitComment+' }');
    Put(Indent+BitNames+' : LongWord;');
    Bits:=0;
    BitNames:='';
    BitComment:='';
  end;

begin
  { the ones inside come first }
  Node:=NextElement(Item.Node,nil);
  while Assigned(Node) do
    begin
      if (Node.TagName='member') and ForVulkan(Node) then
        begin
          D:=ReadDeclaration(Node);
          if (D.Stars=0) and IsVulkanType(D.CType) then
            WriteType(D.CType);
        end;
      Node:=NextElement(Item.Node,Node);
    end;
  Put('  T'+Item.Name+' = record');
  Indent:='    ';
  if Item.Category='union' then
    Put('    case Integer of');
  SType:='';
  Number:=0;
  Bits:=0;
  BitNames:='';
  BitComment:='';
  Node:=NextElement(Item.Node,nil);
  while Assigned(Node) do
    begin
      if (Node.TagName='member') and ForVulkan(Node) then
        begin
          D:=ReadDeclaration(Node);
          if Item.Category='union' then
            Put('      '+IntToStr(Number)+': ('+FieldName(D.Name)+' : '+FieldType(D)+');')
          else if D.Bits>0 then
            begin
              if BitNames<>'' then
                begin
                  BitNames:=BitNames+'_';
                  BitComment:=BitComment+', ';
                end;
              BitNames:=BitNames+D.Name;
              BitComment:=BitComment+D.Name+' '+IntToStr(D.Bits);
              Inc(Bits,D.Bits);
              if Bits>=32 then
                EndBits;
            end
          else
            begin
              EndBits;
              Put(Indent+FieldName(D.Name)+' : '+FieldType(D)+';');
              if D.Name='sType' then
                SType:=Attribute(Node,'values');
            end;
          Inc(Number);
        end;
      Node:=NextElement(Item.Node,Node);
    end;
  EndBits;
  if SType<>'' then
    Put('    class function Make : T'+Item.Name+';static;');
  Put('  end;');
end;


procedure WriteType(const Name : String);
var
  Item : TItem;
begin
  Item:=FindItem(Types,Name);
  if (Item=nil) or not Item.Needed or Item.Written or not IsVulkanType(Name) then
    exit;
  Item.Written:=True;
  if Item.Alias<>'' then
    begin
      WriteType(Item.Alias);
      Put('  T'+Name+' = T'+Item.Alias+';');
      exit;
    end;
  if Item.Category='basetype' then
    { they are in vkhead.inc }
  else if Item.Category='bitmask' then
    Put('  T'+Name+' = T'+Text(Child(Item.Node,'type'))+';')
  else if Item.Category='handle' then
    if Text(Child(Item.Node,'type'))='VK_DEFINE_HANDLE' then
      begin
        Put('  T'+Name+'_T = record end;');
        Put('  T'+Name+' = ^T'+Name+'_T;');
      end
    else
      Put('  T'+Name+' = type QWord;')
  else if Item.Category='enum' then
    WriteEnum(Name)
  else if Item.Category='funcpointer' then
    Put('  '+Name+' = '+FunctionType(Item.Node)+';')
  else if (Item.Category='struct') or (Item.Category='union') then
    WriteRecord(Item)
  else
    Fail('unknown kind of type '+Name);
end;


procedure WriteTypes;
const
  Order : array[0..6] of String = ('basetype','bitmask','handle','enum','funcpointer','struct','union');
var
  I,J,Start : Integer;
  Item : TItem;
  Types1 : TStringList;
begin
  Start:=Output.Count;
  for I:=0 to High(Order) do
    begin
      Put;
      for J:=0 to Types.Count-1 do
        if TItem(Types[J]).Category=Order[I] then
          WriteType(TItem(Types[J]).Name);
    end;
  Put;
  for I:=0 to CommandOrder.Count-1 do
    begin
      Item:=FindItem(Commands,CommandOrder[I]);
      if Item.Alias='' then
        Put('  PFN_'+Item.Name+' = '+FunctionType(Item.Node)+';');
    end;
  for I:=0 to CommandOrder.Count-1 do
    begin
      Item:=FindItem(Commands,CommandOrder[I]);
      if Item.Alias<>'' then
        Put('  PFN_'+Item.Name+' = PFN_'+Item.Alias+';');
    end;
  Put;
  { now it is known which pointers are needed; they come first }
  Types1:=TStringList.Create;
  for J:=0 to Types.Count-1 do
    begin
      Item:=TItem(Types[J]);
      if Item.Needed and (Copy(Item.Name,1,2)='Vk') and (Item.Category<>'define') and (Item.Category<>'include') then
        begin
          Types1.Add('  P'+Item.Name+' = ^T'+Item.Name+';');
          if PointerPointers.IndexOf(Item.Name)>=0 then
            Types1.Add('  PP'+Item.Name+' = ^P'+Item.Name+';');
        end;
    end;
  for I:=Types1.Count-1 downto 0 do
    Output.Insert(Start,Types1[I]);
  Types1.Free;
end;


procedure WriteAliases;
var
  I,J : Integer;
  Enum : TEnum;
  V,Root : TEnumValue;
  Name : String;
begin
  Put('const');
  Put('  { Other names for the same values }');
  for I:=0 to Enums.Count-1 do
    begin
      Enum:=TEnum(Enums[I]);
      Name:=Enums.NameOfIndex(I);
      if Enum.Bits or (FindItem(Types,Name)=nil) or not FindItem(Types,Name).Needed then
        continue;
      for J:=0 to Enum.Values.Count-1 do
        begin
          V:=TEnumValue(Enum.Values[J]);
          if V.Alias='' then
            continue;
          Root:=V;
          while Assigned(Root) and (Root.Alias<>'') do
            Root:=TEnumValue(Enum.Values.Find(Root.Alias));
          { else it belongs to something that was left out }
          if Assigned(Root) then
            Put('  '+V.Name+' = '+Root.Name+';');
        end;
    end;
  Put;
end;


{ 0: without an instance, 1: with an instance, 2: with a device }
function CommandLevel(Item : TItem) : Integer;
var
  S : String;
begin
  while Item.Alias<>'' do
    Item:=FindItem(Commands,Item.Alias);
  S:=ReadDeclaration(Child(Item.Node,'param')).CType;
  if (S='VkDevice') or (S='VkQueue') or (S='VkCommandBuffer') or (S='VkExternalComputeQueueNV') then
    Result:=2
  else if (S='VkInstance') or (S='VkPhysicalDevice') then
    Result:=1
  else
    Result:=0;
  if Item.Name='vkGetDeviceProcAddr' then
    Result:=1;
end;


procedure WriteCommands;
var
  I : Integer;
begin
  Put('var');
  for I:=0 to CommandOrder.Count-1 do
    Put('  '+CommandOrder[I]+' : PFN_'+CommandOrder[I]+';');
  Put;
end;


procedure WriteTable;
var
  I : Integer;
  S : String;
begin
  Put('const');
  Put('  Commands : array[0..'+IntToStr(CommandOrder.Count-1)+'] of TCommand = (');
  for I:=0 to CommandOrder.Count-1 do
    if CommandOrder[I]<>'vkGetInstanceProcAddr' then
      begin
        S:='    (Name:'''+CommandOrder[I]+''';Address:@'+CommandOrder[I]+';Level:'+
          IntToStr(CommandLevel(FindItem(Commands,CommandOrder[I])))+')';
        Put(S+',');
      end;
  { this one is special: all others come from it }
  Put('    (Name:''vkGetInstanceProcAddr'';Address:@vkGetInstanceProcAddr;Level:0)');
  Put('  );');
  Put;
end;


procedure WriteMakers;
var
  I : Integer;
  Item : TItem;
  Member : TDOMElement;
  S : String;
begin
  for I:=0 to Types.Count-1 do
    begin
      Item:=TItem(Types[I]);
      if not Item.Written or (Item.Category<>'struct') or (Item.Alias<>'') then
        continue;
      Member:=Child(Item.Node,'member');
      S:=Attribute(Member,'values');
      if (ReadDeclaration(Member).Name<>'sType') or (S='') then
        continue;
      Put('class function T'+Item.Name+'.Make : T'+Item.Name+';');
      Put('begin');
      Put('  FillChar(Result,SizeOf(Result),0);');
      Put('  Result.sType:='+S+';');
      Put('end;');
      Put;
    end;
end;


{ Copies a part of a file: everything up to the line with Stop }
procedure CopyText(const FileName,Start,Stop : String);
var
  F : TStringList;
  I : Integer;
begin
  F:=TStringList.Create;
  F.LoadFromFile(ExtractFilePath(ParamStr(0))+FileName);
  I:=0;
  if Start<>'' then
    I:=F.IndexOf(Start)+1;
  while (I<F.Count) and ((Stop='') or (F[I]<>Stop)) do
    begin
      Put(F[I]);
      Inc(I);
    end;
  F.Free;
end;

var
  Doc : TXMLDocument;
  Node : TDOMElement;

begin
  if ParamCount<>2 then
    Fail('usage: vkgen vk.xml vulkan.pp');
  Types:=TFPHashObjectList.Create;
  Commands:=TFPHashObjectList.Create;
  Enums:=TFPHashObjectList.Create;
  Constants:=TFPHashObjectList.Create;
  ExtensionLines:=TStringList.Create;
  CommandOrder:=TStringList.Create;
  PointerPointers:=TStringList.Create;
  PointerPointers.Sorted:=True;
  PointerPointers.Duplicates:=dupIgnore;
  Output:=TStringList.Create;
  ReadXMLFile(Doc,ParamStr(1));
  Node:=NextElement(Doc.DocumentElement,nil);
  while Assigned(Node) do
    begin
      if Node.TagName='types' then
        ReadTypes(Node)
      else if Node.TagName='enums' then
        ReadEnums(Node)
      else if Node.TagName='commands' then
        ReadCommands(Node)
      else if (Node.TagName='feature') and ForVulkan(Node) then
        ReadRequirements(Node,0)
      else if Node.TagName='extensions' then
        ReadExtensions(Node);
      Node:=NextElement(Doc.DocumentElement,Node);
    end;
  CopyText('vkhead.inc','','');
  WriteConstants;
  CopyText('vkcode.inc','{ types }','{ loading }');
  WriteTypes;
  WriteAliases;
  WriteCommands;
  CopyText('vkcode.inc','{ loading }','{ implementation }');
  WriteTable;
  WriteMakers;
  CopyText('vkcode.inc','{ implementation }','');
  Output.SaveToFile(ParamStr(2));
  WriteLn(ParamStr(2),': version 1.x.',HeaderVersion,', ',CommandOrder.Count,' commands');
end.
