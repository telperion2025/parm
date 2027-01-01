{
    Links with PARMA's own linker (see the folder pasld) instead of calling ld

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
unit ownlink;

{$i fpcdefs.inc}

interface

    uses
      globtype;

    { para is what the GNU linker would get on its command line }
    function LinkWithOwnLinker(const para: TCmdStr): boolean;
    { the same for macOS; para is for Apple's linker }
    function LinkWithOwnMacLinker(const para: TCmdStr): boolean;

implementation

    uses
      globals,verbose,
      linkcore,linkelf,linkmac;

    procedure ShowLinkError(const s: ansistring);
      begin
        Comment(V_Error,s);
      end;


    { splits the parameters like a shell does }
    function SplitParameters(const para: TCmdStr): TNames;
      var
        i: longint;
        quote: char;
        current: ansistring;
        inside: boolean;

      procedure AddCurrent;
        begin
          if inside then
            begin
              setlength(result,length(result)+1);
              result[high(result)]:=current;
            end;
          current:='';
          inside:=false;
        end;

      begin
        result:=nil;
        current:='';
        inside:=false;
        quote:=#0;
        i:=1;
        while i<=length(para) do
          begin
            if quote<>#0 then
              begin
                if para[i]=quote then
                  quote:=#0
                else
                  begin
                    if (quote='"') and (para[i]='\') and (i<length(para)) and (para[i+1] in ['"','\','$','`']) then
                      inc(i);
                    current:=current+para[i];
                  end;
              end
            else
              case para[i] of
                ' ',#9:
                  AddCurrent;
                '''','"':
                  begin
                    quote:=para[i];
                    inside:=true;
                  end;
                else
                  begin
                    if (para[i]='\') and (i<length(para)) then
                      inc(i);
                    current:=current+para[i];
                    inside:=true;
                  end;
              end;
            inc(i);
          end;
        AddCurrent;
      end;


    function LinkWithOwnLinker(const para: TCmdStr): boolean;
      var
        args: TNames;
      begin
        FlushOutput;
        args:=SplitParameters(para);
        if sysrootpath<>'' then
          begin
            setlength(args,length(args)+1);
            args[high(args)]:='--sysroot='+sysrootpath;
          end;
        say:=@ShowLinkError;
        result:=linklinux(args);
      end;


    function LinkWithOwnMacLinker(const para: TCmdStr): boolean;
      begin
        FlushOutput;
        say:=@ShowLinkError;
        result:=linkmacos(SplitParameters(para));
        if result and maclibrariesguessed then
          Comment(V_Hint,'There is no macOS SDK (-XR), so names in the libraries of macOS were not checked');
      end;

end.
