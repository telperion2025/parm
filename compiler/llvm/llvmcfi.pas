{
    Copyright (c) 2019 by Jonas Maebe, member of the Free Pascal Compiler
    development team

    LLVM CFI handling: use a dummy CFI instance, because the LLVM code generator
    takes care of CFI for all routines (including pure assembler ones)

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
unit llvmcfi;

{$i fpcdefs.inc}

  interface

  implementation

    uses
      aasmdata;

begin
  { LLVM generates the call frame information for all routines itself. This
    includes pure assembler routines: they are emitted as naked functions rather
    than as module-level assembly, and LLVM also adds an FDE for those. If we
    would generate one as well, the FDEs would overlap and GNU ld refuses to
    create the .eh_frame_hdr section. }
  CAsmCFI:=TAsmCFI;
end.
