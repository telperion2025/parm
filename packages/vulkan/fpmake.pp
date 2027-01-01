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

    P:=AddPackage('vulkan');
    P.ShortName:='vk';
{$ifdef ALLPACKAGES}
    P.Directory:=ADirectory;
{$endif ALLPACKAGES}
    P.Version:='3.3.1';
    P.Dependencies.Add('softrender');

    P.Author := 'the PARMA developers, The Khronos Group Inc.';
    P.License := 'LGPL with modification; unit vulkan: Apache-2.0 or MIT';
    P.HomepageURL := 'www.freepascal.org';
    P.Email := '';
    P.Description := 'Interface to Vulkan, and a 3D renderer that draws with it.';
    P.NeedLibC:= true;
    P.OSes:=[linux,darwin,freebsd,netbsd,openbsd,win32,win64];

    P.SourcePath.Add('src');
    P.IncludePath.Add('src');

    T:=P.Targets.AddUnit('vulkan.pp');
    T:=P.Targets.AddUnit('vulkanrender.pp');
      with T.Dependencies do
        begin
          AddUnit('vulkan');
          AddInclude('vkshaders.inc');
          AddInclude('vkwindow.inc');
        end;

    P.ExamplePath.Add('examples');
    P.Targets.AddExampleProgram('vkdemo.pp');
    P.Targets.AddExampleProgram('vkstill.pp');
    P.Sources.AddSrc('README.md');

    P.NamespaceMap:='namespaces.lst';

{$ifndef ALLPACKAGES}
    Run;
    end;
end.
{$endif ALLPACKAGES}
