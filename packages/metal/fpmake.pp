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

    P:=AddPackage('metal');
    P.ShortName:='mtl';
{$ifdef ALLPACKAGES}
    P.Directory:=ADirectory;
{$endif ALLPACKAGES}
    P.Version:='3.3.1';
    P.Dependencies.Add('rtl-extra');
    P.Dependencies.Add('rtl-objpas');
    P.Dependencies.Add('univint');
    P.Dependencies.Add('cocoaint');
    P.Dependencies.Add('softrender');

    P.Author := 'the PARMA developers';
    P.License := 'LGPL with modification, ';
    P.HomepageURL := 'www.freepascal.org';
    P.Email := '';
    P.Description := 'Apple''s Metal, and a 3D renderer that uses it.';
    P.CPUs:=[x86_64,aarch64];
    P.OSes:=[darwin];

    P.SourcePath.Add('src');
    P.IncludePath.Add('src');

    T:=P.Targets.AddUnit('metal.pas');
      T.Dependencies.AddInclude('metalinline.inc');
    T:=P.Targets.AddUnit('metalrender.pas');
      T.Dependencies.AddUnit('metal');

    P.ExamplePath.Add('examples');
    P.Targets.AddExampleProgram('metalobjects.pp');
    P.Targets.AddExampleProgram('metalcompute.pp');

    P.NamespaceMap:='namespaces.lst';

{$ifndef ALLPACKAGES}
    Run;
    end;
end.
{$endif ALLPACKAGES}
