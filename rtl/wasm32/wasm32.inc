{%MainUnit system.pp}
{

    This file is part of the Free Pascal run time library.
    Copyright (c) 2017 by the Free Pascal development team.

    Processor dependent implementation for the system unit for
    WebAssembly 32-bit

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

 **********************************************************************}

{$ifdef FPC_WASM_THREADS}
procedure fpc_wasm32_init_tls(memory: Pointer);external name '__wasm_init_tls';
{$endif FPC_WASM_THREADS}

procedure fpc_wasm_invoke_helper(CodeAddress: CodePointer; Args: Pointer; Result: Pointer);assembler;nostackframe;
asm
  unreachable
end;

{$define FPC_SYSTEM_HAS_FPC_CPUINIT}
procedure fpc_cpuinit;
  begin
  end;


{$define FPC_SYSTEM_HAS_FILLCHAR}
Procedure FillChar(var x;count:SizeInt;value:byte);
  begin
    { the engines call a function for memory.fill, which takes longer than this }
    if SizeUInt(count-1)<16 then
      begin
        { two stores that may overlap }
        if count>=8 then
          begin
            unaligned(PQWord(@x)^):=value*qword($0101010101010101);
            unaligned(PQWord(@x+count-8)^):=value*qword($0101010101010101);
          end
        else if count>=4 then
          begin
            unaligned(PDWord(@x)^):=value*dword($01010101);
            unaligned(PDWord(@x+count-4)^):=value*dword($01010101);
          end
        else
          begin
            PByte(@x)^:=value;
            PByte(@x+count shr 1)^:=value;
            PByte(@x+count-1)^:=value;
          end;
      end
    else if count>0 then
      fpc_wasm32_memory_fill(PtrUInt(@x),value,count);
  end;


{$define FPC_SYSTEM_HAS_MOVE}
procedure Move(const source;var dest;count:SizeInt);[public, alias: 'FPC_MOVE'];
  var
    q1,q2,q3,q4: qword;
    d: dword;
    b: byte;
  begin
    { The engines call a function for memory.copy, which takes longer than this. The first and the
      last bytes are copied with accesses that may overlap; everything is loaded before storing. }
    if SizeUInt(count-1)<32 then
      begin
        if count>16 then
          begin
            q1:=unaligned(PQWord(@source)^);
            q2:=unaligned(PQWord(@source+8)^);
            q3:=unaligned(PQWord(@source+count-16)^);
            q4:=unaligned(PQWord(@source+count-8)^);
            unaligned(PQWord(@dest)^):=q1;
            unaligned(PQWord(@dest+8)^):=q2;
            unaligned(PQWord(@dest+count-16)^):=q3;
            unaligned(PQWord(@dest+count-8)^):=q4;
          end
        else if count>=8 then
          begin
            q1:=unaligned(PQWord(@source+count-8)^);
            unaligned(PQWord(@dest)^):=unaligned(PQWord(@source)^);
            unaligned(PQWord(@dest+count-8)^):=q1;
          end
        else if count>=4 then
          begin
            d:=unaligned(PDWord(@source+count-4)^);
            unaligned(PDWord(@dest)^):=unaligned(PDWord(@source)^);
            unaligned(PDWord(@dest+count-4)^):=d;
          end
        else
          begin
            d:=PByte(@source+count shr 1)^;
            b:=PByte(@source+count-1)^;
            PByte(@dest)^:=PByte(@source)^;
            PByte(@dest+count shr 1)^:=d;
            PByte(@dest+count-1)^:=b;
          end;
      end
    else if count>0 then
      fpc_wasm32_memory_copy(PtrUInt(@dest),PtrUInt(@source),count);
  end;


{$define FPC_SYSTEM_HAS_GET_PC_ADDR}
Function Get_pc_addr : CodePointer;
  begin
    { dummy, produces a small, fake backtrace, otherwise programs terminate
      with no output at all, in case of a runtime error }
    result:=CodePointer($eeeeeeef);
  end;


{$define FPC_SYSTEM_HAS_GET_CALLER_ADDR}
function get_caller_addr(framebp:pointer;addr:codepointer=nil):pointer;
  begin
    { dummy, produces a small, fake backtrace, otherwise programs terminate
      with no output at all, in case of a runtime error }
    if addr=CodePointer($eeeeeeef) then
      result:=CodePointer($eeeeeeee)
    else
      result:=nil;
  end;


{$define FPC_SYSTEM_HAS_GET_CALLER_FRAME}
function get_caller_frame(framebp:pointer;addr:pointer=nil):pointer;
  begin
    result:=nil;
  end;


{$define FPC_SYSTEM_HAS_SPTR}
function Sptr : pointer; assembler; nostackframe;
  asm
    global.get $__stack_pointer
  end;


{$ifdef VER3_2}
function InterLockedDecrement (var Target: longint) : longint;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_DEC_32}
function fpc_atomic_dec_32 (var Target: longint) : longint;
{$endif VER3_2}
  begin
{$ifdef FPC_WASM_THREADS}
{$push}{$R-,Q-}
    Result:=fpc_wasm32_i32_atomic_rmw_sub(@Target,1)-1;
{$pop}
{$else FPC_WASM_THREADS}
    dec(Target);
    Result:=Target;
{$endif FPC_WASM_THREADS}
  end;


{$ifdef VER3_2}
function InterLockedIncrement (var Target: longint) : longint;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_INC_32}
function fpc_atomic_inc_32 (var Target: longint) : longint;
{$endif VER3_2}
  begin
{$ifdef FPC_WASM_THREADS}
{$push}{$R-,Q-}
    Result:=fpc_wasm32_i32_atomic_rmw_add(@Target,1)+1;
{$pop}
{$else FPC_WASM_THREADS}
    inc(Target);
    Result:=Target;
{$endif FPC_WASM_THREADS}
  end;


{$ifdef VER3_2}
function InterLockedExchange (var Target: longint;Source : longint) : longint;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_XCHG_32}
function fpc_atomic_xchg_32 (var Target: longint;Source : longint) : longint;
{$endif VER3_2}
  begin
{$ifdef FPC_WASM_THREADS}
    Result:=LongInt(fpc_wasm32_i32_atomic_rmw_xchg(@Target,LongWord(Source)));
{$else FPC_WASM_THREADS}
    Result:=Target;
    Target:=Source;
{$endif FPC_WASM_THREADS}
  end;


{$ifdef VER3_2}
function InterlockedCompareExchange(var Target: longint; NewValue: longint; Comperand: longint): longint;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_CMP_XCHG_32}
function fpc_atomic_cmp_xchg_32 (var Target: longint; NewValue: longint; Comparand: longint) : longint; [public,alias:'FPC_ATOMIC_CMP_XCHG_32'];
{$endif VER3_2}
  begin
{$ifdef FPC_WASM_THREADS}
    Result:=LongInt(fpc_wasm32_i32_atomic_rmw_cmpxchg_u(@Target,LongWord({$ifdef VER3_2}Comperand{$else}Comparand{$endif}),LongWord(NewValue)));
{$else FPC_WASM_THREADS}
    Result:=Target;
    if Target={$ifdef VER3_2}Comperand{$else}Comparand{$endif} then
      Target:=NewValue;
{$endif FPC_WASM_THREADS}
  end;

{$ifndef VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_CMP_XCHG_64}
function fpc_atomic_cmp_xchg_64 (var Target: Int64; NewValue: Int64; Comparand: Int64) : Int64; [public,alias:'FPC_ATOMIC_CMP_XCHG_64'];
  begin
{$ifdef FPC_WASM_THREADS}
    Result:=Int64(fpc_wasm32_i64_atomic_rmw_cmpxchg_u(@Target,QWord(Comparand),QWord(NewValue)));
{$else FPC_WASM_THREADS}
    Result:=Target;
    if Target=Comparand then
      Target:=NewValue;
{$endif FPC_WASM_THREADS}
  end;
{$endif VER3_2}

{$ifdef VER3_2}
function InterLockedExchangeAdd (var Target: longint;Source : longint) : longint;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_ADD_32}
function fpc_atomic_add_32 (var Target: longint;Value : longint) : longint;
{$endif VER3_2}
  begin
{$ifdef FPC_WASM_THREADS}
    Result:=LongInt(fpc_wasm32_i32_atomic_rmw_add(@Target,LongWord({$ifdef VER3_2}Source{$else}Value{$endif})));
{$else FPC_WASM_THREADS}
    Result:=Target;
    inc(Target,{$ifdef VER3_2}Source{$else}Value{$endif});
{$endif FPC_WASM_THREADS}
  end;


{$ifdef FPC_WASM_THREADS}
{ Thread-safe reference-count helpers used by the compiler-managed lifetime of
  AnsiString/UnicodeString/WideString and dynamic arrays (see fpc_ansistr_decr_ref
  in astrings.inc and fpc_dynarray_* in dynarr.inc), as well as
  TInterfacedObject.AfterConstruction. Without these, wasm32 falls back to the
  non-atomic generic versions in generic.inc, so a refcounted value shared and
  released concurrently by several wasip1threads workers is double-freed, which
  corrupts the cross-thread heap free list (HeapInc.ThreadState.FreeToFreeList).
  Gated on IsMultiThread so the single-threaded case keeps the cheap plain
  inc/dec, mirroring the IsMultithread check the x86/x86_64 backends do. }

{$define FPC_SYSTEM_HAS_DECLOCKED_LONGINT}
function declocked(var l : longint) : boolean;
  begin
    if IsMultiThread then
      declocked:=InterlockedDecrement(l)=0
    else
      begin
        Dec(l);
        declocked:=(l=0);
      end;
  end;

{$define FPC_SYSTEM_HAS_INCLOCKED_LONGINT}
procedure inclocked(var l : longint);
  begin
    if IsMultiThread then
      InterlockedIncrement(l)
    else
      Inc(l);
  end;
{$endif FPC_WASM_THREADS}


{$ifdef VER3_2}
function InterLockedDecrement (var Target: smallint) : smallint;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_DEC_16}
function fpc_atomic_dec_16 (var Target: smallint) : smallint;
{$endif VER3_2}
  begin
{$ifdef FPC_WASM_THREADS}
{$push}{$R-,Q-}
    Result:=smallint(fpc_wasm32_i32_atomic_rmw16_sub_u(@Target,1)-1);
{$pop}
{$else FPC_WASM_THREADS}
    dec(Target);
    Result:=Target;
{$endif FPC_WASM_THREADS}
  end;


{$ifdef VER3_2}
function InterLockedIncrement (var Target: smallint) : smallint;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_INC_16}
function fpc_atomic_inc_16 (var Target: smallint) : smallint;
{$endif VER3_2}
  begin
{$ifdef FPC_WASM_THREADS}
{$push}{$R-,Q-}
    Result:=smallint(fpc_wasm32_i32_atomic_rmw16_add_u(@Target,1)+1);
{$pop}
{$else FPC_WASM_THREADS}
    inc(Target);
    Result:=Target;
{$endif FPC_WASM_THREADS}
  end;


{$ifdef VER3_2}
function InterLockedExchange (var Target: smallint;Source : smallint) : smallint;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_XCHG_16}
function fpc_atomic_xchg_16 (var Target: smallint;Source : smallint) : smallint;
{$endif VER3_2}
  begin
{$ifdef FPC_WASM_THREADS}
    Result:=SmallInt(fpc_wasm32_i32_atomic_rmw16_xchg_u(@Target,Word(Source)));
{$else FPC_WASM_THREADS}
    Result:=Target;
    Target:=Source;
{$endif FPC_WASM_THREADS}
  end;


{$ifdef VER3_2}
function InterlockedCompareExchange(var Target: smallint; NewValue: smallint; Comperand: smallint): smallint;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_CMP_XCHG_16}
function fpc_atomic_cmp_xchg_16 (var Target: smallint; NewValue: smallint; Comparand: smallint) : smallint;
{$endif VER3_2}
  begin
{$ifdef FPC_WASM_THREADS}
    Result:=SmallInt(fpc_wasm32_i32_atomic_rmw16_cmpxchg_u(@Target,Word({$ifdef VER3_2}Comperand{$else}Comparand{$endif}),Word(NewValue)));
{$else FPC_WASM_THREADS}
    Result:=Target;
    if Target={$ifdef VER3_2}Comperand{$else}Comparand{$endif} then
      Target:=NewValue;
{$endif FPC_WASM_THREADS}
  end;


{$ifdef VER3_2}
function InterLockedExchangeAdd (var Target: smallint;Source : smallint) : smallint;
{$else VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_ADD_16}
function fpc_atomic_add_16 (var Target: smallint;Value : smallint) : smallint;
{$endif VER3_2}
  begin
{$ifdef FPC_WASM_THREADS}
    Result:=SmallInt(fpc_wasm32_i32_atomic_rmw16_add_u(@Target,Word({$ifdef VER3_2}Source{$else}Value{$endif})));
{$else FPC_WASM_THREADS}
    Result:=Target;
    inc(Target,{$ifdef VER3_2}Source{$else}Value{$endif});
{$endif FPC_WASM_THREADS}
  end;

{$ifndef VER3_2}
{$define FPC_SYSTEM_HAS_ATOMIC_CMP_XCHG_8}
function fpc_atomic_cmp_xchg_8 (var Target : shortint; NewValue : shortint; Comparand : shortint) : shortint;
  begin
{$ifdef FPC_WASM_THREADS}
    Result:=ShortInt(fpc_wasm32_i32_atomic_rmw8_cmpxchg_u(@Target, Byte(Comparand), Byte(NewValue)));
{$else FPC_WASM_THREADS}
    Result:=Target;
    if Target=Comparand then
      Target:=NewValue;
{$endif FPC_WASM_THREADS}
  end;
{$endif VER3_2}
