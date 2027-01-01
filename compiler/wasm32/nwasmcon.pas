{
    Copyright (c) 2027 by the Free Pascal development team

    Generate code for WebAssembly constants

    This program is free software; you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation; either version 2 of the License, or
    (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with this program; if not, write to the Free Software
    Foundation, Inc., 675 Mass Ave, Cambridge, MA 02139, USA.

 ****************************************************************************
}
unit nwasmcon;

{$i fpcdefs.inc}

interface

    uses
      node,ncgcon;

    type
      { floating point constants are part of the instructions instead of in memory }

      twasmrealconstnode = class(tcgrealconstnode)
       private
        function is_immediate: boolean;
       public
        function pass_1: tnode; override;
        procedure pass_generate_code; override;
      end;

implementation

    uses
      globtype,
      aasmdata,
      symconst,symdef,defutil,
      cgbase,cgutils,
      hlcgobj,hlcgcpu,
      ncon;

    function twasmrealconstnode.is_immediate: boolean;
      begin
        result:=
          (tfloatdef(resultdef).floattype in [s32real,s64real]) and
          not(nf_address_taken in flags);
      end;


    function twasmrealconstnode.pass_1: tnode;
      begin
        result:=inherited pass_1;
        if is_immediate then
          expectloc:=LOC_FPUREGISTER;
      end;


    procedure twasmrealconstnode.pass_generate_code;
      begin
        if not is_immediate then
          begin
            inherited pass_generate_code;
            exit;
          end;
        location_reset(location,LOC_FPUREGISTER,def_cgsize(resultdef));
        location.register:=hlcg.getfpuregister(current_asmdata.CurrAsmList,resultdef);
        thlcgwasm(hlcg).a_loadfpu_const_stack(current_asmdata.CurrAsmList,resultdef,value_real);
        thlcgwasm(hlcg).a_load_stack_reg(current_asmdata.CurrAsmList,resultdef,location.register);
      end;

begin
  crealconstnode:=twasmrealconstnode;
end.
