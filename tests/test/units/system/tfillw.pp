{ FillWord, FillDWord and FillQWord with all small lengths and alignments }
{$mode objfpc}
const
  Guard=32;
  MaxCount=150;
var
  Buf: array[0..2*Guard+8*MaxCount+16] of byte;
  Value: qword;

procedure Check(Size,Count,Start: longint);
var
  i,Len: longint;
  Expected: byte;
begin
  Len:=0;
  if Count>0 then
    Len:=Count*Size;
  for i:=0 to high(Buf) do
    begin
      Expected:=$EE;
      if (i>=Start) and (i<Start+Len) then
        Expected:=byte(Value shr (((i-Start) mod Size)*8));
{$ifdef ENDIAN_BIG}
      if (i>=Start) and (i<Start+Len) then
        Expected:=byte(Value shr ((Size-1-(i-Start) mod Size)*8));
{$endif}
      if Buf[i]<>Expected then
        begin
          writeln('size ',Size,' count ',Count,' start ',Start,' wrong at ',i);
          halt(1);
        end;
    end;
  FillChar(Buf,sizeof(Buf),$EE);
end;

var
  Count,Start,Step: longint;
begin
  Value:=qword($8123456789ABCDEF);
  FillChar(Buf,sizeof(Buf),$EE);
  for Count:=-2 to MaxCount do
    for Step:=0 to 15 do
      begin
        Start:=Guard+Step;
{$ifdef FPC_REQUIRES_PROPER_ALIGNMENT}
        if Step and 7<>0 then
          continue;
{$endif}
        FillWord(Buf[Start],Count,word(Value));
        Check(2,Count,Start);
        FillDWord(Buf[Start],Count,dword(Value));
        Check(4,Count,Start);
        FillQWord(Buf[Start],Count,Value);
        Check(8,Count,Start);
      end;
  writeln('ok');
end.
