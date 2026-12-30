{ %CPU=aarch64,x86_64 }
{ %OPT=-O3 }
{ loops that are executed with vector instructions have to give the same results
  as if they are executed item by item }
{$mode objfpc}
{$macro on}
{$r-,q-}
{$pointermath on}

const
  maxitems = 300;

type
  tresults = array[0..14] of qword;

{$optimization novectorize}
{$define ITEM:=shortint}
{$define RUNNAME:=scalar_shortint}
{$i tvect1.inc}
{$define ITEM:=byte}
{$define RUNNAME:=scalar_byte}
{$i tvect1.inc}
{$define ITEM:=smallint}
{$define RUNNAME:=scalar_smallint}
{$i tvect1.inc}
{$define ITEM:=word}
{$define RUNNAME:=scalar_word}
{$i tvect1.inc}
{$define ITEM:=longint}
{$define RUNNAME:=scalar_longint}
{$i tvect1.inc}
{$define ITEM:=dword}
{$define RUNNAME:=scalar_dword}
{$i tvect1.inc}
{$define ITEM:=int64}
{$define RUNNAME:=scalar_int64}
{$i tvect1.inc}
{$define ITEM:=qword}
{$define RUNNAME:=scalar_qword}
{$i tvect1.inc}

{$optimization vectorize}
{$define ITEM:=shortint}
{$define RUNNAME:=vector_shortint}
{$i tvect1.inc}
{$define ITEM:=byte}
{$define RUNNAME:=vector_byte}
{$i tvect1.inc}
{$define ITEM:=smallint}
{$define RUNNAME:=vector_smallint}
{$i tvect1.inc}
{$define ITEM:=word}
{$define RUNNAME:=vector_word}
{$i tvect1.inc}
{$define ITEM:=longint}
{$define RUNNAME:=vector_longint}
{$i tvect1.inc}
{$define ITEM:=dword}
{$define RUNNAME:=vector_dword}
{$i tvect1.inc}
{$define ITEM:=int64}
{$define RUNNAME:=vector_int64}
{$i tvect1.inc}
{$define ITEM:=qword}
{$define RUNNAME:=vector_qword}
{$i tvect1.inc}

var
  errors : longint;

procedure compare(const name : string;const v,s : tresults);
  var
    i : longint;
  begin
    for i:=low(v) to high(v) do
      if v[i]<>s[i] then
        begin
          writeln('difference in loop ',i,' for ',name);
          inc(errors);
        end;
  end;

var
  v,s : tresults;
begin
  vector_shortint(v);
  scalar_shortint(s);
  compare('shortint',v,s);
  vector_byte(v);
  scalar_byte(s);
  compare('byte',v,s);
  vector_smallint(v);
  scalar_smallint(s);
  compare('smallint',v,s);
  vector_word(v);
  scalar_word(s);
  compare('word',v,s);
  vector_longint(v);
  scalar_longint(s);
  compare('longint',v,s);
  vector_dword(v);
  scalar_dword(s);
  compare('dword',v,s);
  vector_int64(v);
  scalar_int64(s);
  compare('int64',v,s);
  vector_qword(v);
  scalar_qword(s);
  compare('qword',v,s);
  if errors<>0 then
    halt(1);
end.
