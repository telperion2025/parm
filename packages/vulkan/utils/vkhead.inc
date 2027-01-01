{
    This file is part of the Free Component Library.

    Vulkan, the interface to graphics chips of the Khronos Group.

    Made by utils/vkgen from Vulkan's official description, vk.xml:
    change that program, not this file.

    Copyright 2015-2026 The Khronos Group Inc.
    SPDX-License-Identifier: Apache-2.0 OR MIT

 **********************************************************************}
{
  The names are those of vulkan.h, with a T in front of types and a P in front of
  pointers to them: VkDevice is TVkDevice here, VkDevice* is PVkDevice. Differences:

  - Nothing is linked. The functions are variables, and nil until they are loaded:
      LoadVulkan               finds the library, then vkCreateInstance works
      LoadVulkanInstance(I)    loads everything else
      LoadVulkanDevice(D)      optional: loads the functions of the only device
                               again, without the detour through the loader
  - Members and parameters with the name of a Pascal keyword have a _ at the end: type_
  - Enumerations are enumerations. Flags are numbers: combine them with "or".
  - TVkSomething.Make returns a structure that is empty except for sType.
  - Bit fields that share 32 bits are one member; a comment says where they are.
  - Handles and structures of other libraries (Display*, HWND, ...) are Pointer.
  - Provisional extensions are missing, and the structures of the video headers
    (StdVideo...) are Pointer.
}
{$IFNDEF FPC_DOTTEDUNITS}
unit vulkan;
{$ENDIF FPC_DOTTEDUNITS}

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$macro on}
{$ifdef windows}
  {$define VKAPI:=stdcall}
{$else}
  {$define VKAPI:=cdecl}
{$endif}
{ as in C }
{$packenum 4}
{$packrecords C}

interface

