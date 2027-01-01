{$ifndef ALLPACKAGES}
{$mode objfpc}{$H+}
program fpmake;

uses {$ifdef unix}cthreads,{$endif} fpmkunit;

Var
  T : TTarget;
  P : TPackage;
begin
  With Installer do
    begin
{$endif ALLPACKAGES}

    P:=AddPackage('softrender');
    P.ShortName:='srnd';
{$ifdef ALLPACKAGES}
    P.Directory:=ADirectory;
{$endif ALLPACKAGES}
    P.Version:='3.3.1';
    P.Dependencies.Add('rtl-extra');
    P.Dependencies.Add('fcl-image');

    P.Author := 'the PARMA developers';
    P.License := 'LGPL with modification, ';
    P.HomepageURL := 'www.freepascal.org';
    P.Email := '';
    P.Description := '3D renderer that draws with the processor only.';
    P.NeedLibC:= false;
    P.OSes:=[linux,darwin,freebsd,netbsd,openbsd,win32,win64]+[wasip1,wasip1threads];

    P.SourcePath.Add('src');

    T:=P.Targets.AddUnit('softrender.pp');
    T:=P.Targets.AddUnit('softrenderimg.pp');
      with T.Dependencies do
        begin
          AddUnit('softrender');
        end;

    P.ExamplePath.Add('examples');
    P.ExamplePath.Add('examples/web');
    P.Targets.AddExampleUnit('softscene.pp');
    P.Targets.AddExampleProgram('softdemo.pp');
    P.Targets.AddExampleProgram('softstill.pp');
    P.Targets.AddExampleProgram('softweb.pp',[wasip1]);

    P.NamespaceMap:='namespaces.lst';

{$ifndef ALLPACKAGES}
    Run;
    end;
end.
{$endif ALLPACKAGES}
