{
    This file is part of the Free Component Library.
    Copyright (c) 2027 by the PARMA developers

    Apple's Metal, for macOS.

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

 **********************************************************************}
{
  Generated from the headers of the macOS 27.3 SDK by utils/readheaders.py and
  utils/makepas.py: change those instead of this file.

  The names follow the unit CocoaAll:

    - the protocol MTLDevice is MTLDeviceProtocol
    - newBufferWithLength:options: is newBufferWithLength_options
    - the property label is the function label_ (label is a reserved word) and
      the procedure setLabel
    - a pointer to MTLSize is MTLSizePtr
    - blocks are references to a procedure or function (modeswitch cblocks)

  Objects are not released automatically. As in Objective-C, the program owns
  what it got from a method whose name begins with new, alloc or copy, and calls
  release for it. All others belong to the autorelease pool.

  Metal calculates with infinities and the like, which the run-time library
  reports as errors. Every thread that calls Metal must mask these exceptions
  first, as the unit metalrender does (SetExceptionMask is in the unit math):

    SetExceptionMask([exInvalidOp,exDenormalized,exZeroDivide,exOverflow,
      exUnderflow,exPrecision]);

  A program that uses newer functions than the Mac has must check first, for
  example with respondsToSelector or supportsFamily.
}
{$IFNDEF FPC_DOTTEDUNITS}
unit metal;
{$ENDIF FPC_DOTTEDUNITS}

{$mode delphi}
{$modeswitch objectivec1}
{$modeswitch cvar}
{$modeswitch cblocks}
{$packrecords c}

interface

{$linkframework Metal}
{$linkframework QuartzCore}

{$IFDEF FPC_DOTTEDUNITS}
uses
  System.CTypes, MacOsApi.MacOSAll, Api.Cocoa.CocoaAll;
{$ELSE FPC_DOTTEDUNITS}
uses
  ctypes, MacOSAll, CocoaAll;
{$ENDIF FPC_DOTTEDUNITS}

type
  dispatch_queue_t = pointer;
  dispatch_data_t = pointer;
  dispatch_block_t = reference to procedure; cdecl; cblock;

  MTLGPUAddress = cuint64;
  MTLCommonCounter = NSString;
  MTLCommonCounterSet = NSString;
  MTLDeviceNotificationName = NSString;
  MTLTimestamp = cuint64;

type
  MTLContentionRelief = NSInteger;
  MTLContentionReliefPtr = ^MTLContentionRelief;

const
  MTLContentionReliefAutomatic = 0;
  MTLContentionReliefNone = 1;

type
  MTLResourceUsage = NSUInteger;
  MTLResourceUsagePtr = ^MTLResourceUsage;

const
  MTLResourceUsageRead = 1;
  MTLResourceUsageWrite = 2;
  MTLResourceUsageSample = 4;

type
  MTLBarrierScope = NSUInteger;
  MTLBarrierScopePtr = ^MTLBarrierScope;

const
  MTLBarrierScopeBuffers = 1;
  MTLBarrierScopeTextures = 2;
  MTLBarrierScopeRenderTargets = 4;

type
  MTLStages = NSUInteger;
  MTLStagesPtr = ^MTLStages;

const
  MTLStageVertex = 1;
  MTLStageFragment = 2;
  MTLStageTile = 4;
  MTLStageObject = 8;
  MTLStageMesh = 16;
  MTLStageResourceState = 67108864;
  MTLStageDispatch = 134217728;
  MTLStageBlit = 268435456;
  MTLStageAccelerationStructure = 536870912;
  MTLStageMachineLearning = 1073741824;
  MTLStageAll = 9223372036854775807;

type
  MTLPurgeableState = NSUInteger;
  MTLPurgeableStatePtr = ^MTLPurgeableState;

const
  MTLPurgeableStateKeepCurrent = 1;
  MTLPurgeableStateNonVolatile = 2;
  MTLPurgeableStateVolatile = 3;
  MTLPurgeableStateEmpty = 4;

type
  MTLCPUCacheMode = NSUInteger;
  MTLCPUCacheModePtr = ^MTLCPUCacheMode;

const
  MTLCPUCacheModeDefaultCache = 0;
  MTLCPUCacheModeWriteCombined = 1;

type
  MTLStorageMode = NSUInteger;
  MTLStorageModePtr = ^MTLStorageMode;

const
  MTLStorageModeShared = 0;
  MTLStorageModeManaged = 1;
  MTLStorageModePrivate = 2;
  MTLStorageModeMemoryless = 3;

type
  MTLHazardTrackingMode = NSUInteger;
  MTLHazardTrackingModePtr = ^MTLHazardTrackingMode;

const
  MTLHazardTrackingModeDefault = 0;
  MTLHazardTrackingModeUntracked = 1;
  MTLHazardTrackingModeTracked = 2;

type
  MTLResourceOptions = NSUInteger;
  MTLResourceOptionsPtr = ^MTLResourceOptions;

const
  MTLResourceCPUCacheModeDefaultCache = 0;
  MTLResourceCPUCacheModeWriteCombined = 1;
  MTLResourceStorageModeShared = 0;
  MTLResourceStorageModeManaged = 16;
  MTLResourceStorageModePrivate = 32;
  MTLResourceStorageModeMemoryless = 48;
  MTLResourceHazardTrackingModeDefault = 0;
  MTLResourceHazardTrackingModeUntracked = 256;
  MTLResourceHazardTrackingModeTracked = 512;
  MTLResourceOptionCPUCacheModeDefault = 0;
  MTLResourceOptionCPUCacheModeWriteCombined = 1;

type
  MTLSparsePageSize = NSInteger;
  MTLSparsePageSizePtr = ^MTLSparsePageSize;

const
  MTLSparsePageSize16 = 101;
  MTLSparsePageSize64 = 102;
  MTLSparsePageSize256 = 103;

type
  MTLBufferSparseTier = NSInteger;
  MTLBufferSparseTierPtr = ^MTLBufferSparseTier;

const
  MTLBufferSparseTierNone = 0;
  MTLBufferSparseTier1 = 1;

type
  MTLTextureSparseTier = NSInteger;
  MTLTextureSparseTierPtr = ^MTLTextureSparseTier;

const
  MTLTextureSparseTierNone = 0;
  MTLTextureSparseTier1 = 1;
  MTLTextureSparseTier2 = 2;

type
  MTLPixelFormat = NSUInteger;
  MTLPixelFormatPtr = ^MTLPixelFormat;

const
  MTLPixelFormatInvalid = 0;
  MTLPixelFormatA8Unorm = 1;
  MTLPixelFormatR8Unorm = 10;
  MTLPixelFormatR8Unorm_sRGB = 11;
  MTLPixelFormatR8Snorm = 12;
  MTLPixelFormatR8Uint = 13;
  MTLPixelFormatR8Sint = 14;
  MTLPixelFormatR16Unorm = 20;
  MTLPixelFormatR16Snorm = 22;
  MTLPixelFormatR16Uint = 23;
  MTLPixelFormatR16Sint = 24;
  MTLPixelFormatR16Float = 25;
  MTLPixelFormatRG8Unorm = 30;
  MTLPixelFormatRG8Unorm_sRGB = 31;
  MTLPixelFormatRG8Snorm = 32;
  MTLPixelFormatRG8Uint = 33;
  MTLPixelFormatRG8Sint = 34;
  MTLPixelFormatB5G6R5Unorm = 40;
  MTLPixelFormatA1BGR5Unorm = 41;
  MTLPixelFormatABGR4Unorm = 42;
  MTLPixelFormatBGR5A1Unorm = 43;
  MTLPixelFormatRGB8Unorm = 45;
  MTLPixelFormatRGB8Snorm = 46;
  MTLPixelFormatRGB8Uint = 47;
  MTLPixelFormatRGB8Sint = 48;
  MTLPixelFormatR32Uint = 53;
  MTLPixelFormatR32Sint = 54;
  MTLPixelFormatR32Float = 55;
  MTLPixelFormatRG16Unorm = 60;
  MTLPixelFormatRG16Snorm = 62;
  MTLPixelFormatRG16Uint = 63;
  MTLPixelFormatRG16Sint = 64;
  MTLPixelFormatRG16Float = 65;
  MTLPixelFormatRGBA8Unorm = 70;
  MTLPixelFormatRGBA8Unorm_sRGB = 71;
  MTLPixelFormatRGBA8Snorm = 72;
  MTLPixelFormatRGBA8Uint = 73;
  MTLPixelFormatRGBA8Sint = 74;
  MTLPixelFormatBGRA8Unorm = 80;
  MTLPixelFormatBGRA8Unorm_sRGB = 81;
  MTLPixelFormatRGB10A2Unorm = 90;
  MTLPixelFormatRGB10A2Uint = 91;
  MTLPixelFormatRG11B10Float = 92;
  MTLPixelFormatRGB9E5Float = 93;
  MTLPixelFormatBGR10A2Unorm = 94;
  MTLPixelFormatBGR10_XR = 554;
  MTLPixelFormatBGR10_XR_sRGB = 555;
  MTLPixelFormatRGB16Unorm = 95;
  MTLPixelFormatRGB16Snorm = 96;
  MTLPixelFormatRGB16Uint = 97;
  MTLPixelFormatRGB16Sint = 98;
  MTLPixelFormatRGB16Float = 99;
  MTLPixelFormatRG32Uint = 103;
  MTLPixelFormatRG32Sint = 104;
  MTLPixelFormatRG32Float = 105;
  MTLPixelFormatRGBA16Unorm = 110;
  MTLPixelFormatRGBA16Snorm = 112;
  MTLPixelFormatRGBA16Uint = 113;
  MTLPixelFormatRGBA16Sint = 114;
  MTLPixelFormatRGBA16Float = 115;
  MTLPixelFormatBGRA10_XR = 552;
  MTLPixelFormatBGRA10_XR_sRGB = 553;
  MTLPixelFormatRGB32Uint = 120;
  MTLPixelFormatRGB32Sint = 121;
  MTLPixelFormatRGB32Float = 122;
  MTLPixelFormatRGBA32Uint = 123;
  MTLPixelFormatRGBA32Sint = 124;
  MTLPixelFormatRGBA32Float = 125;
  MTLPixelFormatBC1_RGBA = 130;
  MTLPixelFormatBC1_RGBA_sRGB = 131;
  MTLPixelFormatBC2_RGBA = 132;
  MTLPixelFormatBC2_RGBA_sRGB = 133;
  MTLPixelFormatBC3_RGBA = 134;
  MTLPixelFormatBC3_RGBA_sRGB = 135;
  MTLPixelFormatBC4_RUnorm = 140;
  MTLPixelFormatBC4_RSnorm = 141;
  MTLPixelFormatBC5_RGUnorm = 142;
  MTLPixelFormatBC5_RGSnorm = 143;
  MTLPixelFormatBC6H_RGBFloat = 150;
  MTLPixelFormatBC6H_RGBUfloat = 151;
  MTLPixelFormatBC7_RGBAUnorm = 152;
  MTLPixelFormatBC7_RGBAUnorm_sRGB = 153;
  MTLPixelFormatPVRTC_RGB_2BPP = 160;
  MTLPixelFormatPVRTC_RGB_2BPP_sRGB = 161;
  MTLPixelFormatPVRTC_RGB_4BPP = 162;
  MTLPixelFormatPVRTC_RGB_4BPP_sRGB = 163;
  MTLPixelFormatPVRTC_RGBA_2BPP = 164;
  MTLPixelFormatPVRTC_RGBA_2BPP_sRGB = 165;
  MTLPixelFormatPVRTC_RGBA_4BPP = 166;
  MTLPixelFormatPVRTC_RGBA_4BPP_sRGB = 167;
  MTLPixelFormatEAC_R11Unorm = 170;
  MTLPixelFormatEAC_R11Snorm = 172;
  MTLPixelFormatEAC_RG11Unorm = 174;
  MTLPixelFormatEAC_RG11Snorm = 176;
  MTLPixelFormatEAC_RGBA8 = 178;
  MTLPixelFormatEAC_RGBA8_sRGB = 179;
  MTLPixelFormatETC2_RGB8 = 180;
  MTLPixelFormatETC2_RGB8_sRGB = 181;
  MTLPixelFormatETC2_RGB8A1 = 182;
  MTLPixelFormatETC2_RGB8A1_sRGB = 183;
  MTLPixelFormatASTC_4x4_sRGB = 186;
  MTLPixelFormatASTC_5x4_sRGB = 187;
  MTLPixelFormatASTC_5x5_sRGB = 188;
  MTLPixelFormatASTC_6x5_sRGB = 189;
  MTLPixelFormatASTC_6x6_sRGB = 190;
  MTLPixelFormatASTC_8x5_sRGB = 192;
  MTLPixelFormatASTC_8x6_sRGB = 193;
  MTLPixelFormatASTC_8x8_sRGB = 194;
  MTLPixelFormatASTC_10x5_sRGB = 195;
  MTLPixelFormatASTC_10x6_sRGB = 196;
  MTLPixelFormatASTC_10x8_sRGB = 197;
  MTLPixelFormatASTC_10x10_sRGB = 198;
  MTLPixelFormatASTC_12x10_sRGB = 199;
  MTLPixelFormatASTC_12x12_sRGB = 200;
  MTLPixelFormatASTC_4x4_LDR = 204;
  MTLPixelFormatASTC_5x4_LDR = 205;
  MTLPixelFormatASTC_5x5_LDR = 206;
  MTLPixelFormatASTC_6x5_LDR = 207;
  MTLPixelFormatASTC_6x6_LDR = 208;
  MTLPixelFormatASTC_8x5_LDR = 210;
  MTLPixelFormatASTC_8x6_LDR = 211;
  MTLPixelFormatASTC_8x8_LDR = 212;
  MTLPixelFormatASTC_10x5_LDR = 213;
  MTLPixelFormatASTC_10x6_LDR = 214;
  MTLPixelFormatASTC_10x8_LDR = 215;
  MTLPixelFormatASTC_10x10_LDR = 216;
  MTLPixelFormatASTC_12x10_LDR = 217;
  MTLPixelFormatASTC_12x12_LDR = 218;
  MTLPixelFormatASTC_4x4_HDR = 222;
  MTLPixelFormatASTC_5x4_HDR = 223;
  MTLPixelFormatASTC_5x5_HDR = 224;
  MTLPixelFormatASTC_6x5_HDR = 225;
  MTLPixelFormatASTC_6x6_HDR = 226;
  MTLPixelFormatASTC_8x5_HDR = 228;
  MTLPixelFormatASTC_8x6_HDR = 229;
  MTLPixelFormatASTC_8x8_HDR = 230;
  MTLPixelFormatASTC_10x5_HDR = 231;
  MTLPixelFormatASTC_10x6_HDR = 232;
  MTLPixelFormatASTC_10x8_HDR = 233;
  MTLPixelFormatASTC_10x10_HDR = 234;
  MTLPixelFormatASTC_12x10_HDR = 235;
  MTLPixelFormatASTC_12x12_HDR = 236;
  MTLPixelFormatGBGR422 = 240;
  MTLPixelFormatBGRG422 = 241;
  MTLPixelFormatDepth16Unorm = 250;
  MTLPixelFormatDepth32Float = 252;
  MTLPixelFormatStencil8 = 253;
  MTLPixelFormatDepth24Unorm_Stencil8 = 255;
  MTLPixelFormatDepth32Float_Stencil8 = 260;
  MTLPixelFormatX32_Stencil8 = 261;
  MTLPixelFormatX24_Stencil8 = 262;
  MTLPixelFormatUnspecialized = 263;

type
  MTLDataType = NSUInteger;
  MTLDataTypePtr = ^MTLDataType;

const
  MTLDataTypeNone = 0;
  MTLDataTypeStruct = 1;
  MTLDataTypeArray = 2;
  MTLDataTypeFloat = 3;
  MTLDataTypeFloat2 = 4;
  MTLDataTypeFloat3 = 5;
  MTLDataTypeFloat4 = 6;
  MTLDataTypeFloat2x2 = 7;
  MTLDataTypeFloat2x3 = 8;
  MTLDataTypeFloat2x4 = 9;
  MTLDataTypeFloat3x2 = 10;
  MTLDataTypeFloat3x3 = 11;
  MTLDataTypeFloat3x4 = 12;
  MTLDataTypeFloat4x2 = 13;
  MTLDataTypeFloat4x3 = 14;
  MTLDataTypeFloat4x4 = 15;
  MTLDataTypeHalf = 16;
  MTLDataTypeHalf2 = 17;
  MTLDataTypeHalf3 = 18;
  MTLDataTypeHalf4 = 19;
  MTLDataTypeHalf2x2 = 20;
  MTLDataTypeHalf2x3 = 21;
  MTLDataTypeHalf2x4 = 22;
  MTLDataTypeHalf3x2 = 23;
  MTLDataTypeHalf3x3 = 24;
  MTLDataTypeHalf3x4 = 25;
  MTLDataTypeHalf4x2 = 26;
  MTLDataTypeHalf4x3 = 27;
  MTLDataTypeHalf4x4 = 28;
  MTLDataTypeInt = 29;
  MTLDataTypeInt2 = 30;
  MTLDataTypeInt3 = 31;
  MTLDataTypeInt4 = 32;
  MTLDataTypeUInt = 33;
  MTLDataTypeUInt2 = 34;
  MTLDataTypeUInt3 = 35;
  MTLDataTypeUInt4 = 36;
  MTLDataTypeShort = 37;
  MTLDataTypeShort2 = 38;
  MTLDataTypeShort3 = 39;
  MTLDataTypeShort4 = 40;
  MTLDataTypeUShort = 41;
  MTLDataTypeUShort2 = 42;
  MTLDataTypeUShort3 = 43;
  MTLDataTypeUShort4 = 44;
  MTLDataTypeChar = 45;
  MTLDataTypeChar2 = 46;
  MTLDataTypeChar3 = 47;
  MTLDataTypeChar4 = 48;
  MTLDataTypeUChar = 49;
  MTLDataTypeUChar2 = 50;
  MTLDataTypeUChar3 = 51;
  MTLDataTypeUChar4 = 52;
  MTLDataTypeBool = 53;
  MTLDataTypeBool2 = 54;
  MTLDataTypeBool3 = 55;
  MTLDataTypeBool4 = 56;
  MTLDataTypeTexture = 58;
  MTLDataTypeSampler = 59;
  MTLDataTypePointer = 60;
  MTLDataTypeR8Unorm = 62;
  MTLDataTypeR8Snorm = 63;
  MTLDataTypeR16Unorm = 64;
  MTLDataTypeR16Snorm = 65;
  MTLDataTypeRG8Unorm = 66;
  MTLDataTypeRG8Snorm = 67;
  MTLDataTypeRG16Unorm = 68;
  MTLDataTypeRG16Snorm = 69;
  MTLDataTypeRGBA8Unorm = 70;
  MTLDataTypeRGBA8Unorm_sRGB = 71;
  MTLDataTypeRGBA8Snorm = 72;
  MTLDataTypeRGBA16Unorm = 73;
  MTLDataTypeRGBA16Snorm = 74;
  MTLDataTypeRGB10A2Unorm = 75;
  MTLDataTypeRG11B10Float = 76;
  MTLDataTypeRGB9E5Float = 77;
  MTLDataTypeRenderPipeline = 78;
  MTLDataTypeComputePipeline = 79;
  MTLDataTypeIndirectCommandBuffer = 80;
  MTLDataTypeLong = 81;
  MTLDataTypeLong2 = 82;
  MTLDataTypeLong3 = 83;
  MTLDataTypeLong4 = 84;
  MTLDataTypeULong = 85;
  MTLDataTypeULong2 = 86;
  MTLDataTypeULong3 = 87;
  MTLDataTypeULong4 = 88;
  MTLDataTypeVisibleFunctionTable = 115;
  MTLDataTypeIntersectionFunctionTable = 116;
  MTLDataTypePrimitiveAccelerationStructure = 117;
  MTLDataTypeInstanceAccelerationStructure = 118;
  MTLDataTypeBFloat = 121;
  MTLDataTypeBFloat2 = 122;
  MTLDataTypeBFloat3 = 123;
  MTLDataTypeBFloat4 = 124;
  MTLDataTypeDepthStencilState = 139;
  MTLDataTypeTensor = 140;

type
  MTLTensorDataType = NSInteger;
  MTLTensorDataTypePtr = ^MTLTensorDataType;

const
  MTLTensorDataTypeNone = 0;
  MTLTensorDataTypeFloat32 = 3;
  MTLTensorDataTypeFloat16 = 16;
  MTLTensorDataTypeBFloat16 = 121;
  MTLTensorDataTypeInt8 = 45;
  MTLTensorDataTypeUInt8 = 49;
  MTLTensorDataTypeInt16 = 37;
  MTLTensorDataTypeUInt16 = 41;
  MTLTensorDataTypeInt32 = 29;
  MTLTensorDataTypeUInt32 = 33;
  MTLTensorDataTypeInt4 = 143;
  MTLTensorDataTypeUInt4 = 144;
  MTLTensorDataTypeMetalFloat8UE8M0 = 145;
  MTLTensorDataTypeUInt2 = 149;
  MTLTensorDataTypeInt2 = 150;
  MTLTensorDataTypeMetalFloat8E5M2 = 141;
  MTLTensorDataTypeMetalFloat8E4M3 = 142;
  MTLTensorDataTypeMetalFloat4E2M1 = 148;

type
  MTLTensorError = NSInteger;
  MTLTensorErrorPtr = ^MTLTensorError;

const
  MTLTensorErrorNone = 0;
  MTLTensorErrorInternalError = 1;
  MTLTensorErrorInvalidDescriptor = 2;

type
  MTLTensorUsage = NSUInteger;
  MTLTensorUsagePtr = ^MTLTensorUsage;

const
  MTLTensorUsageCompute = 1;
  MTLTensorUsageRender = 2;
  MTLTensorUsageMachineLearning = 4;

type
  MTLTensorPlaneType = NSInteger;
  MTLTensorPlaneTypePtr = ^MTLTensorPlaneType;

const
  MTLTensorPlaneTypeData = 0;
  MTLTensorPlaneTypeScales = 1;

type
  MTLTextureType = NSUInteger;
  MTLTextureTypePtr = ^MTLTextureType;

const
  MTLTextureType1D = 0;
  MTLTextureType1DArray = 1;
  MTLTextureType2D = 2;
  MTLTextureType2DArray = 3;
  MTLTextureType2DMultisample = 4;
  MTLTextureTypeCube = 5;
  MTLTextureTypeCubeArray = 6;
  MTLTextureType3D = 7;
  MTLTextureType2DMultisampleArray = 8;
  MTLTextureTypeTextureBuffer = 9;

type
  MTLTextureSwizzle = cuint8;
  MTLTextureSwizzlePtr = ^MTLTextureSwizzle;

const
  MTLTextureSwizzleZero = 0;
  MTLTextureSwizzleOne = 1;
  MTLTextureSwizzleRed = 2;
  MTLTextureSwizzleGreen = 3;
  MTLTextureSwizzleBlue = 4;
  MTLTextureSwizzleAlpha = 5;

type
  MTLTextureUsage = NSUInteger;
  MTLTextureUsagePtr = ^MTLTextureUsage;

const
  MTLTextureUsageUnknown = 0;
  MTLTextureUsageShaderRead = 1;
  MTLTextureUsageShaderWrite = 2;
  MTLTextureUsageRenderTarget = 4;
  MTLTextureUsagePixelFormatView = 16;
  MTLTextureUsageShaderAtomic = 32;

type
  MTLTextureCompressionType = NSInteger;
  MTLTextureCompressionTypePtr = ^MTLTextureCompressionType;

const
  MTLTextureCompressionTypeLossless = 0;
  MTLTextureCompressionTypeLossy = 1;

type
  MTLIndexType = NSUInteger;
  MTLIndexTypePtr = ^MTLIndexType;

const
  MTLIndexTypeUInt16 = 0;
  MTLIndexTypeUInt32 = 1;

type
  MTLBindingType = NSInteger;
  MTLBindingTypePtr = ^MTLBindingType;

const
  MTLBindingTypeBuffer = 0;
  MTLBindingTypeThreadgroupMemory = 1;
  MTLBindingTypeTexture = 2;
  MTLBindingTypeSampler = 3;
  MTLBindingTypeImageblockData = 16;
  MTLBindingTypeImageblock = 17;
  MTLBindingTypeVisibleFunctionTable = 24;
  MTLBindingTypePrimitiveAccelerationStructure = 25;
  MTLBindingTypeInstanceAccelerationStructure = 26;
  MTLBindingTypeIntersectionFunctionTable = 27;
  MTLBindingTypeObjectPayload = 34;
  MTLBindingTypeTensor = 37;

type
  MTLArgumentType = NSUInteger;
  MTLArgumentTypePtr = ^MTLArgumentType;

const
  MTLArgumentTypeBuffer = 0;
  MTLArgumentTypeThreadgroupMemory = 1;
  MTLArgumentTypeTexture = 2;
  MTLArgumentTypeSampler = 3;
  MTLArgumentTypeImageblockData = 16;
  MTLArgumentTypeImageblock = 17;
  MTLArgumentTypeVisibleFunctionTable = 24;
  MTLArgumentTypePrimitiveAccelerationStructure = 25;
  MTLArgumentTypeInstanceAccelerationStructure = 26;
  MTLArgumentTypeIntersectionFunctionTable = 27;

type
  MTLBindingAccess = NSUInteger;
  MTLBindingAccessPtr = ^MTLBindingAccess;

const
  MTLBindingAccessReadOnly = 0;
  MTLBindingAccessReadWrite = 1;
  MTLBindingAccessWriteOnly = 2;
  MTLArgumentAccessReadOnly = 0;
  MTLArgumentAccessReadWrite = 1;
  MTLArgumentAccessWriteOnly = 2;

type
  MTLFunctionOptions = NSUInteger;
  MTLFunctionOptionsPtr = ^MTLFunctionOptions;

const
  MTLFunctionOptionNone = 0;
  MTLFunctionOptionCompileToBinary = 1;
  MTLFunctionOptionStoreFunctionInMetalPipelinesScript = 2;
  MTLFunctionOptionStoreFunctionInMetalScript = 2;
  MTLFunctionOptionFailOnBinaryArchiveMiss = 4;
  MTLFunctionOptionPipelineIndependent = 8;

type
  MTLPatchType = NSUInteger;
  MTLPatchTypePtr = ^MTLPatchType;

const
  MTLPatchTypeNone = 0;
  MTLPatchTypeTriangle = 1;
  MTLPatchTypeQuad = 2;

type
  MTLFunctionType = NSUInteger;
  MTLFunctionTypePtr = ^MTLFunctionType;

const
  MTLFunctionTypeVertex = 1;
  MTLFunctionTypeFragment = 2;
  MTLFunctionTypeKernel = 3;
  MTLFunctionTypeVisible = 5;
  MTLFunctionTypeIntersection = 6;
  MTLFunctionTypeMesh = 7;
  MTLFunctionTypeObject = 8;

type
  MTLLanguageVersion = NSUInteger;
  MTLLanguageVersionPtr = ^MTLLanguageVersion;

const
  MTLLanguageVersion1_0 = 65536;
  MTLLanguageVersion1_1 = 65537;
  MTLLanguageVersion1_2 = 65538;
  MTLLanguageVersion2_0 = 131072;
  MTLLanguageVersion2_1 = 131073;
  MTLLanguageVersion2_2 = 131074;
  MTLLanguageVersion2_3 = 131075;
  MTLLanguageVersion2_4 = 131076;
  MTLLanguageVersion3_0 = 196608;
  MTLLanguageVersion3_1 = 196609;
  MTLLanguageVersion3_2 = 196610;
  MTLLanguageVersion4_0 = 262144;
  MTLLanguageVersion4_1 = 262145;

type
  MTLLibraryType = NSInteger;
  MTLLibraryTypePtr = ^MTLLibraryType;

const
  MTLLibraryTypeExecutable = 0;
  MTLLibraryTypeDynamic = 1;

type
  MTLLibraryOptimizationLevel = NSInteger;
  MTLLibraryOptimizationLevelPtr = ^MTLLibraryOptimizationLevel;

const
  MTLLibraryOptimizationLevelDefault = 0;
  MTLLibraryOptimizationLevelSize = 1;

type
  MTLCompileSymbolVisibility = NSInteger;
  MTLCompileSymbolVisibilityPtr = ^MTLCompileSymbolVisibility;

const
  MTLCompileSymbolVisibilityDefault = 0;
  MTLCompileSymbolVisibilityHidden = 1;

type
  MTLMathMode = NSInteger;
  MTLMathModePtr = ^MTLMathMode;

const
  MTLMathModeSafe = 0;
  MTLMathModeRelaxed = 1;
  MTLMathModeFast = 2;

type
  MTLMathFloatingPointFunctions = NSInteger;
  MTLMathFloatingPointFunctionsPtr = ^MTLMathFloatingPointFunctions;

const
  MTLMathFloatingPointFunctionsFast = 0;
  MTLMathFloatingPointFunctionsPrecise = 1;

type
  MTLFloatingPointConversionRoundingMode = NSInteger;
  MTLFloatingPointConversionRoundingModePtr = ^MTLFloatingPointConversionRoundingMode;

const
  MTLFloatingPointConversionRoundingModeToNearestEven = 0;
  MTLFloatingPointConversionRoundingModeTowardZero = 1;

type
  MTLLibraryError = NSUInteger;
  MTLLibraryErrorPtr = ^MTLLibraryError;

const
  MTLLibraryErrorUnsupported = 1;
  MTLLibraryErrorInternal = 2;
  MTLLibraryErrorCompileFailure = 3;
  MTLLibraryErrorCompileWarning = 4;
  MTLLibraryErrorFunctionNotFound = 5;
  MTLLibraryErrorFileNotFound = 6;

type
  MTLCounterSampleBufferError = NSInteger;
  MTLCounterSampleBufferErrorPtr = ^MTLCounterSampleBufferError;

const
  MTLCounterSampleBufferErrorOutOfMemory = 0;
  MTLCounterSampleBufferErrorInvalid = 1;
  MTLCounterSampleBufferErrorInternal = 2;

type
  MTL4CompilerTaskStatus = NSInteger;
  MTL4CompilerTaskStatusPtr = ^MTL4CompilerTaskStatus;

const
  MTL4CompilerTaskStatusNone = 0;
  MTL4CompilerTaskStatusScheduled = 1;
  MTL4CompilerTaskStatusCompiling = 2;
  MTL4CompilerTaskStatusFinished = 3;

type
  MTL4CounterHeapType = NSInteger;
  MTL4CounterHeapTypePtr = ^MTL4CounterHeapType;

const
  MTL4CounterHeapTypeInvalid = 0;
  MTL4CounterHeapTypeTimestamp = 1;

type
  MTL4TimestampGranularity = NSInteger;
  MTL4TimestampGranularityPtr = ^MTL4TimestampGranularity;

const
  MTL4TimestampGranularityRelaxed = 0;
  MTL4TimestampGranularityPrecise = 1;

type
  MTLIOCompressionMethod = NSInteger;
  MTLIOCompressionMethodPtr = ^MTLIOCompressionMethod;

const
  MTLIOCompressionMethodZlib = 0;
  MTLIOCompressionMethodLZFSE = 1;
  MTLIOCompressionMethodLZ4 = 2;
  MTLIOCompressionMethodLZMA = 3;
  MTLIOCompressionMethodLZBitmap = 4;

type
  MTLFeatureSet = NSUInteger;
  MTLFeatureSetPtr = ^MTLFeatureSet;

const
  MTLFeatureSet_iOS_GPUFamily1_v1 = 0;
  MTLFeatureSet_iOS_GPUFamily2_v1 = 1;
  MTLFeatureSet_iOS_GPUFamily1_v2 = 2;
  MTLFeatureSet_iOS_GPUFamily2_v2 = 3;
  MTLFeatureSet_iOS_GPUFamily3_v1 = 4;
  MTLFeatureSet_iOS_GPUFamily1_v3 = 5;
  MTLFeatureSet_iOS_GPUFamily2_v3 = 6;
  MTLFeatureSet_iOS_GPUFamily3_v2 = 7;
  MTLFeatureSet_iOS_GPUFamily1_v4 = 8;
  MTLFeatureSet_iOS_GPUFamily2_v4 = 9;
  MTLFeatureSet_iOS_GPUFamily3_v3 = 10;
  MTLFeatureSet_iOS_GPUFamily4_v1 = 11;
  MTLFeatureSet_iOS_GPUFamily1_v5 = 12;
  MTLFeatureSet_iOS_GPUFamily2_v5 = 13;
  MTLFeatureSet_iOS_GPUFamily3_v4 = 14;
  MTLFeatureSet_iOS_GPUFamily4_v2 = 15;
  MTLFeatureSet_iOS_GPUFamily5_v1 = 16;
  MTLFeatureSet_macOS_GPUFamily1_v1 = 10000;
  MTLFeatureSet_OSX_GPUFamily1_v1 = 10000;
  MTLFeatureSet_macOS_GPUFamily1_v2 = 10001;
  MTLFeatureSet_OSX_GPUFamily1_v2 = 10001;
  MTLFeatureSet_macOS_ReadWriteTextureTier2 = 10002;
  MTLFeatureSet_OSX_ReadWriteTextureTier2 = 10002;
  MTLFeatureSet_macOS_GPUFamily1_v3 = 10003;
  MTLFeatureSet_macOS_GPUFamily1_v4 = 10004;
  MTLFeatureSet_macOS_GPUFamily2_v1 = 10005;
  MTLFeatureSet_tvOS_GPUFamily1_v1 = 30000;
  MTLFeatureSet_tvOS_GPUFamily1_v2 = 30001;
  MTLFeatureSet_tvOS_GPUFamily1_v3 = 30002;
  MTLFeatureSet_tvOS_GPUFamily2_v1 = 30003;
  MTLFeatureSet_tvOS_GPUFamily1_v4 = 30004;
  MTLFeatureSet_tvOS_GPUFamily2_v2 = 30005;

type
  MTLGPUFamily = NSInteger;
  MTLGPUFamilyPtr = ^MTLGPUFamily;

const
  MTLGPUFamilyApple1 = 1001;
  MTLGPUFamilyApple2 = 1002;
  MTLGPUFamilyApple3 = 1003;
  MTLGPUFamilyApple4 = 1004;
  MTLGPUFamilyApple5 = 1005;
  MTLGPUFamilyApple6 = 1006;
  MTLGPUFamilyApple7 = 1007;
  MTLGPUFamilyApple8 = 1008;
  MTLGPUFamilyApple9 = 1009;
  MTLGPUFamilyApple10 = 1010;
  MTLGPUFamilyApple11 = 1011;
  MTLGPUFamilyMac1 = 2001;
  MTLGPUFamilyMac2 = 2002;
  MTLGPUFamilyCommon1 = 3001;
  MTLGPUFamilyCommon2 = 3002;
  MTLGPUFamilyCommon3 = 3003;
  MTLGPUFamilyMacCatalyst1 = 4001;
  MTLGPUFamilyMacCatalyst2 = 4002;
  MTLGPUFamilyMetal3 = 5001;
  MTLGPUFamilyMetal4 = 5002;

type
  MTLDeviceLocation = NSUInteger;
  MTLDeviceLocationPtr = ^MTLDeviceLocation;

const
  MTLDeviceLocationBuiltIn = 0;
  MTLDeviceLocationSlot = 1;
  MTLDeviceLocationExternal = 2;
  MTLDeviceLocationUnspecified = High(NSUInteger);

type
  MTLPipelineOption = NSUInteger;
  MTLPipelineOptionPtr = ^MTLPipelineOption;

const
  MTLPipelineOptionNone = 0;
  MTLPipelineOptionArgumentInfo = 1;
  MTLPipelineOptionBindingInfo = 1;
  MTLPipelineOptionBufferTypeInfo = 2;
  MTLPipelineOptionFailOnBinaryArchiveMiss = 4;

type
  MTLReadWriteTextureTier = NSUInteger;
  MTLReadWriteTextureTierPtr = ^MTLReadWriteTextureTier;

const
  MTLReadWriteTextureTierNone = 0;
  MTLReadWriteTextureTier1 = 1;
  MTLReadWriteTextureTier2 = 2;

type
  MTLArgumentBuffersTier = NSUInteger;
  MTLArgumentBuffersTierPtr = ^MTLArgumentBuffersTier;

const
  MTLArgumentBuffersTier1 = 0;
  MTLArgumentBuffersTier2 = 1;

type
  MTLSparseTextureRegionAlignmentMode = NSUInteger;
  MTLSparseTextureRegionAlignmentModePtr = ^MTLSparseTextureRegionAlignmentMode;

const
  MTLSparseTextureRegionAlignmentModeOutward = 0;
  MTLSparseTextureRegionAlignmentModeInward = 1;

type
  MTLCounterSamplingPoint = NSUInteger;
  MTLCounterSamplingPointPtr = ^MTLCounterSamplingPoint;

const
  MTLCounterSamplingPointAtStageBoundary = 0;
  MTLCounterSamplingPointAtDrawBoundary = 1;
  MTLCounterSamplingPointAtDispatchBoundary = 2;
  MTLCounterSamplingPointAtTileDispatchBoundary = 3;
  MTLCounterSamplingPointAtBlitBoundary = 4;

type
  MTLDeviceError = NSInteger;
  MTLDeviceErrorPtr = ^MTLDeviceError;

const
  MTLDeviceErrorNone = 0;
  MTLDeviceErrorNotSupported = 1;

type
  MTLSparseTextureMappingMode = NSUInteger;
  MTLSparseTextureMappingModePtr = ^MTLSparseTextureMappingMode;

const
  MTLSparseTextureMappingModeMap = 0;
  MTLSparseTextureMappingModeUnmap = 1;

type
  MTLLoadAction = NSUInteger;
  MTLLoadActionPtr = ^MTLLoadAction;

const
  MTLLoadActionDontCare = 0;
  MTLLoadActionLoad = 1;
  MTLLoadActionClear = 2;

type
  MTLStoreAction = NSUInteger;
  MTLStoreActionPtr = ^MTLStoreAction;

const
  MTLStoreActionDontCare = 0;
  MTLStoreActionStore = 1;
  MTLStoreActionMultisampleResolve = 2;
  MTLStoreActionStoreAndMultisampleResolve = 3;
  MTLStoreActionUnknown = 4;
  MTLStoreActionCustomSampleDepthStore = 5;

type
  MTLStoreActionOptions = NSUInteger;
  MTLStoreActionOptionsPtr = ^MTLStoreActionOptions;

const
  MTLStoreActionOptionNone = 0;
  MTLStoreActionOptionCustomSamplePositions = 1;

type
  MTLVisibilityResultType = NSInteger;
  MTLVisibilityResultTypePtr = ^MTLVisibilityResultType;

const
  MTLVisibilityResultTypeReset = 0;
  MTLVisibilityResultTypeAccumulate = 1;

type
  MTLMultisampleDepthResolveFilter = NSUInteger;
  MTLMultisampleDepthResolveFilterPtr = ^MTLMultisampleDepthResolveFilter;

const
  MTLMultisampleDepthResolveFilterSample0 = 0;
  MTLMultisampleDepthResolveFilterMin = 1;
  MTLMultisampleDepthResolveFilterMax = 2;

type
  MTLMultisampleStencilResolveFilter = NSUInteger;
  MTLMultisampleStencilResolveFilterPtr = ^MTLMultisampleStencilResolveFilter;

const
  MTLMultisampleStencilResolveFilterSample0 = 0;
  MTLMultisampleStencilResolveFilterDepthResolvedSample = 1;

type
  MTLBlitOption = NSUInteger;
  MTLBlitOptionPtr = ^MTLBlitOption;

const
  MTLBlitOptionNone = 0;
  MTLBlitOptionDepthFromDepthStencil = 1;
  MTLBlitOptionStencilFromDepthStencil = 2;
  MTLBlitOptionRowLinearPVRTC = 4;

type
  MTLCommandBufferStatus = NSUInteger;
  MTLCommandBufferStatusPtr = ^MTLCommandBufferStatus;

const
  MTLCommandBufferStatusNotEnqueued = 0;
  MTLCommandBufferStatusEnqueued = 1;
  MTLCommandBufferStatusCommitted = 2;
  MTLCommandBufferStatusScheduled = 3;
  MTLCommandBufferStatusCompleted = 4;
  MTLCommandBufferStatusError = 5;

type
  MTLCommandBufferError = NSUInteger;
  MTLCommandBufferErrorPtr = ^MTLCommandBufferError;

const
  MTLCommandBufferErrorNone = 0;
  MTLCommandBufferErrorInternal = 1;
  MTLCommandBufferErrorTimeout = 2;
  MTLCommandBufferErrorPageFault = 3;
  MTLCommandBufferErrorBlacklisted = 4;
  MTLCommandBufferErrorAccessRevoked = 4;
  MTLCommandBufferErrorNotPermitted = 7;
  MTLCommandBufferErrorOutOfMemory = 8;
  MTLCommandBufferErrorInvalidResource = 9;
  MTLCommandBufferErrorMemoryless = 10;
  MTLCommandBufferErrorDeviceRemoved = 11;
  MTLCommandBufferErrorStackOverflow = 12;

type
  MTLCommandBufferErrorOption = NSUInteger;
  MTLCommandBufferErrorOptionPtr = ^MTLCommandBufferErrorOption;

const
  MTLCommandBufferErrorOptionNone = 0;
  MTLCommandBufferErrorOptionEncoderExecutionStatus = 1;

type
  MTLCommandEncoderErrorState = NSInteger;
  MTLCommandEncoderErrorStatePtr = ^MTLCommandEncoderErrorState;

const
  MTLCommandEncoderErrorStateUnknown = 0;
  MTLCommandEncoderErrorStateCompleted = 1;
  MTLCommandEncoderErrorStateAffected = 2;
  MTLCommandEncoderErrorStatePending = 3;
  MTLCommandEncoderErrorStateFaulted = 4;

type
  MTLDispatchType = NSUInteger;
  MTLDispatchTypePtr = ^MTLDispatchType;

const
  MTLDispatchTypeSerial = 0;
  MTLDispatchTypeConcurrent = 1;

type
  MTLCompareFunction = NSUInteger;
  MTLCompareFunctionPtr = ^MTLCompareFunction;

const
  MTLCompareFunctionNever = 0;
  MTLCompareFunctionLess = 1;
  MTLCompareFunctionEqual = 2;
  MTLCompareFunctionLessEqual = 3;
  MTLCompareFunctionGreater = 4;
  MTLCompareFunctionNotEqual = 5;
  MTLCompareFunctionGreaterEqual = 6;
  MTLCompareFunctionAlways = 7;

type
  MTLStencilOperation = NSUInteger;
  MTLStencilOperationPtr = ^MTLStencilOperation;

const
  MTLStencilOperationKeep = 0;
  MTLStencilOperationZero = 1;
  MTLStencilOperationReplace = 2;
  MTLStencilOperationIncrementClamp = 3;
  MTLStencilOperationDecrementClamp = 4;
  MTLStencilOperationInvert = 5;
  MTLStencilOperationIncrementWrap = 6;
  MTLStencilOperationDecrementWrap = 7;

type
  MTLVertexFormat = NSUInteger;
  MTLVertexFormatPtr = ^MTLVertexFormat;

const
  MTLVertexFormatInvalid = 0;
  MTLVertexFormatUChar2 = 1;
  MTLVertexFormatUChar3 = 2;
  MTLVertexFormatUChar4 = 3;
  MTLVertexFormatChar2 = 4;
  MTLVertexFormatChar3 = 5;
  MTLVertexFormatChar4 = 6;
  MTLVertexFormatUChar2Normalized = 7;
  MTLVertexFormatUChar3Normalized = 8;
  MTLVertexFormatUChar4Normalized = 9;
  MTLVertexFormatChar2Normalized = 10;
  MTLVertexFormatChar3Normalized = 11;
  MTLVertexFormatChar4Normalized = 12;
  MTLVertexFormatUShort2 = 13;
  MTLVertexFormatUShort3 = 14;
  MTLVertexFormatUShort4 = 15;
  MTLVertexFormatShort2 = 16;
  MTLVertexFormatShort3 = 17;
  MTLVertexFormatShort4 = 18;
  MTLVertexFormatUShort2Normalized = 19;
  MTLVertexFormatUShort3Normalized = 20;
  MTLVertexFormatUShort4Normalized = 21;
  MTLVertexFormatShort2Normalized = 22;
  MTLVertexFormatShort3Normalized = 23;
  MTLVertexFormatShort4Normalized = 24;
  MTLVertexFormatHalf2 = 25;
  MTLVertexFormatHalf3 = 26;
  MTLVertexFormatHalf4 = 27;
  MTLVertexFormatFloat = 28;
  MTLVertexFormatFloat2 = 29;
  MTLVertexFormatFloat3 = 30;
  MTLVertexFormatFloat4 = 31;
  MTLVertexFormatInt = 32;
  MTLVertexFormatInt2 = 33;
  MTLVertexFormatInt3 = 34;
  MTLVertexFormatInt4 = 35;
  MTLVertexFormatUInt = 36;
  MTLVertexFormatUInt2 = 37;
  MTLVertexFormatUInt3 = 38;
  MTLVertexFormatUInt4 = 39;
  MTLVertexFormatInt1010102Normalized = 40;
  MTLVertexFormatUInt1010102Normalized = 41;
  MTLVertexFormatUChar4Normalized_BGRA = 42;
  MTLVertexFormatUChar = 45;
  MTLVertexFormatChar = 46;
  MTLVertexFormatUCharNormalized = 47;
  MTLVertexFormatCharNormalized = 48;
  MTLVertexFormatUShort = 49;
  MTLVertexFormatShort = 50;
  MTLVertexFormatUShortNormalized = 51;
  MTLVertexFormatShortNormalized = 52;
  MTLVertexFormatHalf = 53;
  MTLVertexFormatFloatRG11B10 = 54;
  MTLVertexFormatFloatRGB9E5 = 55;

type
  MTLVertexStepFunction = NSUInteger;
  MTLVertexStepFunctionPtr = ^MTLVertexStepFunction;

const
  MTLVertexStepFunctionConstant = 0;
  MTLVertexStepFunctionPerVertex = 1;
  MTLVertexStepFunctionPerInstance = 2;
  MTLVertexStepFunctionPerPatch = 3;
  MTLVertexStepFunctionPerPatchControlPoint = 4;

type
  MTLAttributeFormat = NSUInteger;
  MTLAttributeFormatPtr = ^MTLAttributeFormat;

const
  MTLAttributeFormatInvalid = 0;
  MTLAttributeFormatUChar2 = 1;
  MTLAttributeFormatUChar3 = 2;
  MTLAttributeFormatUChar4 = 3;
  MTLAttributeFormatChar2 = 4;
  MTLAttributeFormatChar3 = 5;
  MTLAttributeFormatChar4 = 6;
  MTLAttributeFormatUChar2Normalized = 7;
  MTLAttributeFormatUChar3Normalized = 8;
  MTLAttributeFormatUChar4Normalized = 9;
  MTLAttributeFormatChar2Normalized = 10;
  MTLAttributeFormatChar3Normalized = 11;
  MTLAttributeFormatChar4Normalized = 12;
  MTLAttributeFormatUShort2 = 13;
  MTLAttributeFormatUShort3 = 14;
  MTLAttributeFormatUShort4 = 15;
  MTLAttributeFormatShort2 = 16;
  MTLAttributeFormatShort3 = 17;
  MTLAttributeFormatShort4 = 18;
  MTLAttributeFormatUShort2Normalized = 19;
  MTLAttributeFormatUShort3Normalized = 20;
  MTLAttributeFormatUShort4Normalized = 21;
  MTLAttributeFormatShort2Normalized = 22;
  MTLAttributeFormatShort3Normalized = 23;
  MTLAttributeFormatShort4Normalized = 24;
  MTLAttributeFormatHalf2 = 25;
  MTLAttributeFormatHalf3 = 26;
  MTLAttributeFormatHalf4 = 27;
  MTLAttributeFormatFloat = 28;
  MTLAttributeFormatFloat2 = 29;
  MTLAttributeFormatFloat3 = 30;
  MTLAttributeFormatFloat4 = 31;
  MTLAttributeFormatInt = 32;
  MTLAttributeFormatInt2 = 33;
  MTLAttributeFormatInt3 = 34;
  MTLAttributeFormatInt4 = 35;
  MTLAttributeFormatUInt = 36;
  MTLAttributeFormatUInt2 = 37;
  MTLAttributeFormatUInt3 = 38;
  MTLAttributeFormatUInt4 = 39;
  MTLAttributeFormatInt1010102Normalized = 40;
  MTLAttributeFormatUInt1010102Normalized = 41;
  MTLAttributeFormatUChar4Normalized_BGRA = 42;
  MTLAttributeFormatUChar = 45;
  MTLAttributeFormatChar = 46;
  MTLAttributeFormatUCharNormalized = 47;
  MTLAttributeFormatCharNormalized = 48;
  MTLAttributeFormatUShort = 49;
  MTLAttributeFormatShort = 50;
  MTLAttributeFormatUShortNormalized = 51;
  MTLAttributeFormatShortNormalized = 52;
  MTLAttributeFormatHalf = 53;
  MTLAttributeFormatFloatRG11B10 = 54;
  MTLAttributeFormatFloatRGB9E5 = 55;

type
  MTLStepFunction = NSUInteger;
  MTLStepFunctionPtr = ^MTLStepFunction;

const
  MTLStepFunctionConstant = 0;
  MTLStepFunctionPerVertex = 1;
  MTLStepFunctionPerInstance = 2;
  MTLStepFunctionPerPatch = 3;
  MTLStepFunctionPerPatchControlPoint = 4;
  MTLStepFunctionThreadPositionInGridX = 5;
  MTLStepFunctionThreadPositionInGridY = 6;
  MTLStepFunctionThreadPositionInGridXIndexed = 7;
  MTLStepFunctionThreadPositionInGridYIndexed = 8;

type
  MTLMutability = NSUInteger;
  MTLMutabilityPtr = ^MTLMutability;

const
  MTLMutabilityDefault = 0;
  MTLMutabilityMutable = 1;
  MTLMutabilityImmutable = 2;

type
  MTLShaderValidation = NSInteger;
  MTLShaderValidationPtr = ^MTLShaderValidation;

const
  MTLShaderValidationDefault = 0;
  MTLShaderValidationEnabled = 1;
  MTLShaderValidationDisabled = 2;

type
  MTLForwardProgressUsage = NSInteger;
  MTLForwardProgressUsagePtr = ^MTLForwardProgressUsage;

const
  MTLForwardProgressUsageAutomatic = 0;
  MTLForwardProgressUsageWeak = 1;
  MTLForwardProgressUsageSIMDGroupParallel = 2;

type
  MTLPrimitiveType = NSUInteger;
  MTLPrimitiveTypePtr = ^MTLPrimitiveType;

const
  MTLPrimitiveTypePoint = 0;
  MTLPrimitiveTypeLine = 1;
  MTLPrimitiveTypeLineStrip = 2;
  MTLPrimitiveTypeTriangle = 3;
  MTLPrimitiveTypeTriangleStrip = 4;

type
  MTLVisibilityResultMode = NSUInteger;
  MTLVisibilityResultModePtr = ^MTLVisibilityResultMode;

const
  MTLVisibilityResultModeDisabled = 0;
  MTLVisibilityResultModeBoolean = 1;
  MTLVisibilityResultModeCounting = 2;

type
  MTLCullMode = NSUInteger;
  MTLCullModePtr = ^MTLCullMode;

const
  MTLCullModeNone = 0;
  MTLCullModeFront = 1;
  MTLCullModeBack = 2;

type
  MTLWinding = NSUInteger;
  MTLWindingPtr = ^MTLWinding;

const
  MTLWindingClockwise = 0;
  MTLWindingCounterClockwise = 1;

type
  MTLDepthClipMode = NSUInteger;
  MTLDepthClipModePtr = ^MTLDepthClipMode;

const
  MTLDepthClipModeClip = 0;
  MTLDepthClipModeClamp = 1;

type
  MTLTriangleFillMode = NSUInteger;
  MTLTriangleFillModePtr = ^MTLTriangleFillMode;

const
  MTLTriangleFillModeFill = 0;
  MTLTriangleFillModeLines = 1;

type
  MTLRenderStages = NSUInteger;
  MTLRenderStagesPtr = ^MTLRenderStages;

const
  MTLRenderStageVertex = 1;
  MTLRenderStageFragment = 2;
  MTLRenderStageTile = 4;
  MTLRenderStageObject = 8;
  MTLRenderStageMesh = 16;

type
  MTLBlendFactor = NSUInteger;
  MTLBlendFactorPtr = ^MTLBlendFactor;

const
  MTLBlendFactorZero = 0;
  MTLBlendFactorOne = 1;
  MTLBlendFactorSourceColor = 2;
  MTLBlendFactorOneMinusSourceColor = 3;
  MTLBlendFactorSourceAlpha = 4;
  MTLBlendFactorOneMinusSourceAlpha = 5;
  MTLBlendFactorDestinationColor = 6;
  MTLBlendFactorOneMinusDestinationColor = 7;
  MTLBlendFactorDestinationAlpha = 8;
  MTLBlendFactorOneMinusDestinationAlpha = 9;
  MTLBlendFactorSourceAlphaSaturated = 10;
  MTLBlendFactorBlendColor = 11;
  MTLBlendFactorOneMinusBlendColor = 12;
  MTLBlendFactorBlendAlpha = 13;
  MTLBlendFactorOneMinusBlendAlpha = 14;
  MTLBlendFactorSource1Color = 15;
  MTLBlendFactorOneMinusSource1Color = 16;
  MTLBlendFactorSource1Alpha = 17;
  MTLBlendFactorOneMinusSource1Alpha = 18;
  MTLBlendFactorUnspecialized = 19;

type
  MTLBlendOperation = NSUInteger;
  MTLBlendOperationPtr = ^MTLBlendOperation;

const
  MTLBlendOperationAdd = 0;
  MTLBlendOperationSubtract = 1;
  MTLBlendOperationReverseSubtract = 2;
  MTLBlendOperationMin = 3;
  MTLBlendOperationMax = 4;
  MTLBlendOperationUnspecialized = 5;

type
  MTLColorWriteMask = NSUInteger;
  MTLColorWriteMaskPtr = ^MTLColorWriteMask;

const
  MTLColorWriteMaskNone = 0;
  MTLColorWriteMaskRed = 8;
  MTLColorWriteMaskGreen = 4;
  MTLColorWriteMaskBlue = 2;
  MTLColorWriteMaskAlpha = 1;
  MTLColorWriteMaskAll = 15;
  MTLColorWriteMaskUnspecialized = 16;

type
  MTLPrimitiveTopologyClass = NSUInteger;
  MTLPrimitiveTopologyClassPtr = ^MTLPrimitiveTopologyClass;

const
  MTLPrimitiveTopologyClassUnspecified = 0;
  MTLPrimitiveTopologyClassPoint = 1;
  MTLPrimitiveTopologyClassLine = 2;
  MTLPrimitiveTopologyClassTriangle = 3;

type
  MTLTessellationPartitionMode = NSUInteger;
  MTLTessellationPartitionModePtr = ^MTLTessellationPartitionMode;

const
  MTLTessellationPartitionModePow2 = 0;
  MTLTessellationPartitionModeInteger = 1;
  MTLTessellationPartitionModeFractionalOdd = 2;
  MTLTessellationPartitionModeFractionalEven = 3;

type
  MTLTessellationFactorStepFunction = NSUInteger;
  MTLTessellationFactorStepFunctionPtr = ^MTLTessellationFactorStepFunction;

const
  MTLTessellationFactorStepFunctionConstant = 0;
  MTLTessellationFactorStepFunctionPerPatch = 1;
  MTLTessellationFactorStepFunctionPerInstance = 2;
  MTLTessellationFactorStepFunctionPerPatchAndPerInstance = 3;

type
  MTLTessellationFactorFormat = NSUInteger;
  MTLTessellationFactorFormatPtr = ^MTLTessellationFactorFormat;

const
  MTLTessellationFactorFormatHalf = 0;

type
  MTLTessellationControlPointIndexType = NSUInteger;
  MTLTessellationControlPointIndexTypePtr = ^MTLTessellationControlPointIndexType;

const
  MTLTessellationControlPointIndexTypeNone = 0;
  MTLTessellationControlPointIndexTypeUInt16 = 1;
  MTLTessellationControlPointIndexTypeUInt32 = 2;

type
  MTLSamplerMinMagFilter = NSUInteger;
  MTLSamplerMinMagFilterPtr = ^MTLSamplerMinMagFilter;

const
  MTLSamplerMinMagFilterNearest = 0;
  MTLSamplerMinMagFilterLinear = 1;

type
  MTLSamplerMipFilter = NSUInteger;
  MTLSamplerMipFilterPtr = ^MTLSamplerMipFilter;

const
  MTLSamplerMipFilterNotMipmapped = 0;
  MTLSamplerMipFilterNearest = 1;
  MTLSamplerMipFilterLinear = 2;

type
  MTLSamplerAddressMode = NSUInteger;
  MTLSamplerAddressModePtr = ^MTLSamplerAddressMode;

const
  MTLSamplerAddressModeClampToEdge = 0;
  MTLSamplerAddressModeMirrorClampToEdge = 1;
  MTLSamplerAddressModeRepeat = 2;
  MTLSamplerAddressModeMirrorRepeat = 3;
  MTLSamplerAddressModeClampToZero = 4;
  MTLSamplerAddressModeClampToBorderColor = 5;

type
  MTLSamplerBorderColor = NSUInteger;
  MTLSamplerBorderColorPtr = ^MTLSamplerBorderColor;

const
  MTLSamplerBorderColorTransparentBlack = 0;
  MTLSamplerBorderColorOpaqueBlack = 1;
  MTLSamplerBorderColorOpaqueWhite = 2;

type
  MTLSamplerReductionMode = NSUInteger;
  MTLSamplerReductionModePtr = ^MTLSamplerReductionMode;

const
  MTLSamplerReductionModeWeightedAverage = 0;
  MTLSamplerReductionModeMinimum = 1;
  MTLSamplerReductionModeMaximum = 2;

type
  MTLAccelerationStructureRefitOptions = NSUInteger;
  MTLAccelerationStructureRefitOptionsPtr = ^MTLAccelerationStructureRefitOptions;

const
  MTLAccelerationStructureRefitOptionVertexData = 1;
  MTLAccelerationStructureRefitOptionPerPrimitiveData = 2;

type
  MTLAccelerationStructureUsage = NSUInteger;
  MTLAccelerationStructureUsagePtr = ^MTLAccelerationStructureUsage;

const
  MTLAccelerationStructureUsageNone = 0;
  MTLAccelerationStructureUsageRefit = 1;
  MTLAccelerationStructureUsagePreferFastBuild = 2;
  MTLAccelerationStructureUsageExtendedLimits = 4;
  MTLAccelerationStructureUsagePreferFastIntersection = 16;
  MTLAccelerationStructureUsageMinimizeMemory = 32;

type
  MTLAccelerationStructureInstanceOptions = cuint32;
  MTLAccelerationStructureInstanceOptionsPtr = ^MTLAccelerationStructureInstanceOptions;

const
  MTLAccelerationStructureInstanceOptionNone = 0;
  MTLAccelerationStructureInstanceOptionDisableTriangleCulling = 1;
  MTLAccelerationStructureInstanceOptionTriangleFrontFacingWindingCounterClockwise = 2;
  MTLAccelerationStructureInstanceOptionOpaque = 4;
  MTLAccelerationStructureInstanceOptionNonOpaque = 8;

type
  MTLMatrixLayout = NSInteger;
  MTLMatrixLayoutPtr = ^MTLMatrixLayout;

const
  MTLMatrixLayoutColumnMajor = 0;
  MTLMatrixLayoutRowMajor = 1;

type
  MTLMotionBorderMode = cuint32;
  MTLMotionBorderModePtr = ^MTLMotionBorderMode;

const
  MTLMotionBorderModeClamp = 0;
  MTLMotionBorderModeVanish = 1;

type
  MTLCurveType = NSInteger;
  MTLCurveTypePtr = ^MTLCurveType;

const
  MTLCurveTypeRound = 0;
  MTLCurveTypeFlat = 1;

type
  MTLCurveBasis = NSInteger;
  MTLCurveBasisPtr = ^MTLCurveBasis;

const
  MTLCurveBasisBSpline = 0;
  MTLCurveBasisCatmullRom = 1;
  MTLCurveBasisLinear = 2;
  MTLCurveBasisBezier = 3;

type
  MTLCurveEndCaps = NSInteger;
  MTLCurveEndCapsPtr = ^MTLCurveEndCaps;

const
  MTLCurveEndCapsNone = 0;
  MTLCurveEndCapsDisk = 1;
  MTLCurveEndCapsSphere = 2;

type
  MTLAccelerationStructureInstanceDescriptorType = NSUInteger;
  MTLAccelerationStructureInstanceDescriptorTypePtr = ^MTLAccelerationStructureInstanceDescriptorType;

const
  MTLAccelerationStructureInstanceDescriptorTypeDefault = 0;
  MTLAccelerationStructureInstanceDescriptorTypeUserID = 1;
  MTLAccelerationStructureInstanceDescriptorTypeMotion = 2;
  MTLAccelerationStructureInstanceDescriptorTypeIndirect = 3;
  MTLAccelerationStructureInstanceDescriptorTypeIndirectMotion = 4;

type
  MTLTransformType = NSInteger;
  MTLTransformTypePtr = ^MTLTransformType;

const
  MTLTransformTypePackedFloat4x3 = 0;
  MTLTransformTypeComponent = 1;

type
  MTLHeapType = NSInteger;
  MTLHeapTypePtr = ^MTLHeapType;

const
  MTLHeapTypeAutomatic = 0;
  MTLHeapTypePlacement = 1;
  MTLHeapTypeSparse = 2;

type
  MTL4VisibilityOptions = NSUInteger;
  MTL4VisibilityOptionsPtr = ^MTL4VisibilityOptions;

const
  MTL4VisibilityOptionNone = 0;
  MTL4VisibilityOptionDevice = 1;
  MTL4VisibilityOptionResourceAlias = 2;

type
  MTL4RenderEncoderOptions = NSUInteger;
  MTL4RenderEncoderOptionsPtr = ^MTL4RenderEncoderOptions;

const
  MTL4RenderEncoderOptionNone = 0;
  MTL4RenderEncoderOptionSuspending = 1;
  MTL4RenderEncoderOptionResuming = 2;

type
  MTL4CommandQueueError = NSInteger;
  MTL4CommandQueueErrorPtr = ^MTL4CommandQueueError;

const
  MTL4CommandQueueErrorNone = 0;
  MTL4CommandQueueErrorTimeout = 1;
  MTL4CommandQueueErrorNotPermitted = 2;
  MTL4CommandQueueErrorOutOfMemory = 3;
  MTL4CommandQueueErrorDeviceRemoved = 4;
  MTL4CommandQueueErrorAccessRevoked = 5;
  MTL4CommandQueueErrorInternal = 6;

type
  MTLCaptureError = NSInteger;
  MTLCaptureErrorPtr = ^MTLCaptureError;

const
  MTLCaptureErrorNotSupported = 1;
  MTLCaptureErrorAlreadyCapturing = 2;
  MTLCaptureErrorInvalidDescriptor = 3;

type
  MTLCaptureDestination = NSInteger;
  MTLCaptureDestinationPtr = ^MTLCaptureDestination;

const
  MTLCaptureDestinationDeveloperTools = 1;
  MTLCaptureDestinationGPUTraceDocument = 2;

type
  MTLIndirectCommandType = NSUInteger;
  MTLIndirectCommandTypePtr = ^MTLIndirectCommandType;

const
  MTLIndirectCommandTypeDraw = 1;
  MTLIndirectCommandTypeDrawIndexed = 2;
  MTLIndirectCommandTypeDrawPatches = 4;
  MTLIndirectCommandTypeDrawIndexedPatches = 8;
  MTLIndirectCommandTypeConcurrentDispatch = 32;
  MTLIndirectCommandTypeConcurrentDispatchThreads = 64;
  MTLIndirectCommandTypeDrawMeshThreadgroups = 128;
  MTLIndirectCommandTypeDrawMeshThreads = 256;

type
  MTLFunctionLogType = NSUInteger;
  MTLFunctionLogTypePtr = ^MTLFunctionLogType;

const
  MTLFunctionLogTypeValidation = 0;

type
  MTLDynamicLibraryError = NSUInteger;
  MTLDynamicLibraryErrorPtr = ^MTLDynamicLibraryError;

const
  MTLDynamicLibraryErrorNone = 0;
  MTLDynamicLibraryErrorInvalidFile = 1;
  MTLDynamicLibraryErrorCompilationFailure = 2;
  MTLDynamicLibraryErrorUnresolvedInstallName = 3;
  MTLDynamicLibraryErrorDependencyLoadFailure = 4;
  MTLDynamicLibraryErrorUnsupported = 5;

type
  MTLLogLevel = NSInteger;
  MTLLogLevelPtr = ^MTLLogLevel;

const
  MTLLogLevelUndefined = 0;
  MTLLogLevelDebug = 1;
  MTLLogLevelInfo = 2;
  MTLLogLevelNotice = 3;
  MTLLogLevelError = 4;
  MTLLogLevelFault = 5;

type
  MTLLogStateError = NSUInteger;
  MTLLogStateErrorPtr = ^MTLLogStateError;

const
  MTLLogStateErrorInvalidSize = 1;
  MTLLogStateErrorInvalid = 2;

type
  MTLBinaryArchiveError = NSUInteger;
  MTLBinaryArchiveErrorPtr = ^MTLBinaryArchiveError;

const
  MTLBinaryArchiveErrorNone = 0;
  MTLBinaryArchiveErrorInvalidFile = 1;
  MTLBinaryArchiveErrorUnexpectedElement = 2;
  MTLBinaryArchiveErrorCompilationFailure = 3;
  MTLBinaryArchiveErrorInternalError = 4;

type
  MTLIntersectionFunctionSignature = NSUInteger;
  MTLIntersectionFunctionSignaturePtr = ^MTLIntersectionFunctionSignature;

const
  MTLIntersectionFunctionSignatureNone = 0;
  MTLIntersectionFunctionSignatureInstancing = 1;
  MTLIntersectionFunctionSignatureTriangleData = 2;
  MTLIntersectionFunctionSignatureWorldSpaceData = 4;
  MTLIntersectionFunctionSignatureInstanceMotion = 8;
  MTLIntersectionFunctionSignaturePrimitiveMotion = 16;
  MTLIntersectionFunctionSignatureExtendedLimits = 32;
  MTLIntersectionFunctionSignatureMaxLevels = 64;
  MTLIntersectionFunctionSignatureCurveData = 128;
  MTLIntersectionFunctionSignatureIntersectionFunctionBuffer = 256;
  MTLIntersectionFunctionSignatureUserData = 512;

type
  MTLStitchedLibraryOptions = NSUInteger;
  MTLStitchedLibraryOptionsPtr = ^MTLStitchedLibraryOptions;

const
  MTLStitchedLibraryOptionNone = 0;
  MTLStitchedLibraryOptionFailOnBinaryArchiveMiss = 1;
  MTLStitchedLibraryOptionStoreLibraryInMetalPipelinesScript = 2;

type
  MTLIOPriority = NSInteger;
  MTLIOPriorityPtr = ^MTLIOPriority;

const
  MTLIOPriorityHigh = 0;
  MTLIOPriorityNormal = 1;
  MTLIOPriorityLow = 2;

type
  MTLIOCommandQueueType = NSInteger;
  MTLIOCommandQueueTypePtr = ^MTLIOCommandQueueType;

const
  MTLIOCommandQueueTypeConcurrent = 0;
  MTLIOCommandQueueTypeSerial = 1;

type
  MTLIOError = NSInteger;
  MTLIOErrorPtr = ^MTLIOError;

const
  MTLIOErrorURLInvalid = 1;
  MTLIOErrorInternal = 2;

type
  MTLIOStatus = NSInteger;
  MTLIOStatusPtr = ^MTLIOStatus;

const
  MTLIOStatusPending = 0;
  MTLIOStatusCancelled = 1;
  MTLIOStatusError = 2;
  MTLIOStatusComplete = 3;

type
  MTLIOCompressionStatus = NSInteger;
  MTLIOCompressionStatusPtr = ^MTLIOCompressionStatus;

const
  MTLIOCompressionStatusComplete = 0;
  MTLIOCompressionStatusError = 1;

type
  MTL4ShaderReflection = NSUInteger;
  MTL4ShaderReflectionPtr = ^MTL4ShaderReflection;

const
  MTL4ShaderReflectionNone = 0;
  MTL4ShaderReflectionBindingInfo = 1;
  MTL4ShaderReflectionBufferTypeInfo = 2;

type
  MTL4AlphaToOneState = NSInteger;
  MTL4AlphaToOneStatePtr = ^MTL4AlphaToOneState;

const
  MTL4AlphaToOneStateDisabled = 0;
  MTL4AlphaToOneStateEnabled = 1;

type
  MTL4AlphaToCoverageState = NSInteger;
  MTL4AlphaToCoverageStatePtr = ^MTL4AlphaToCoverageState;

const
  MTL4AlphaToCoverageStateDisabled = 0;
  MTL4AlphaToCoverageStateEnabled = 1;

type
  MTL4BlendState = NSInteger;
  MTL4BlendStatePtr = ^MTL4BlendState;

const
  MTL4BlendStateDisabled = 0;
  MTL4BlendStateEnabled = 1;
  MTL4BlendStateUnspecialized = 2;

type
  MTL4IndirectCommandBufferSupportState = NSInteger;
  MTL4IndirectCommandBufferSupportStatePtr = ^MTL4IndirectCommandBufferSupportState;

const
  MTL4IndirectCommandBufferSupportStateDisabled = 0;
  MTL4IndirectCommandBufferSupportStateEnabled = 1;

type
  MTL4LogicalToPhysicalColorAttachmentMappingState = NSInteger;
  MTL4LogicalToPhysicalColorAttachmentMappingStatePtr = ^MTL4LogicalToPhysicalColorAttachmentMappingState;

const
  MTL4LogicalToPhysicalColorAttachmentMappingStateIdentity = 0;
  MTL4LogicalToPhysicalColorAttachmentMappingStateInherited = 1;

type
  MTL4PipelineDataSetSerializerConfiguration = NSUInteger;
  MTL4PipelineDataSetSerializerConfigurationPtr = ^MTL4PipelineDataSetSerializerConfiguration;

const
  MTL4PipelineDataSetSerializerConfigurationCaptureDescriptors = 1;
  MTL4PipelineDataSetSerializerConfigurationCaptureBinaries = 2;

type
  MTL4BinaryFunctionOptions = NSUInteger;
  MTL4BinaryFunctionOptionsPtr = ^MTL4BinaryFunctionOptions;

const
  MTL4BinaryFunctionOptionNone = 0;
  MTL4BinaryFunctionOptionPipelineIndependent = 2;

type
  MTLOrigin = record
    x: NSUInteger;
    y: NSUInteger;
    z: NSUInteger;
  end;
  MTLOriginPtr = ^MTLOrigin;

  MTLSize = record
    width: NSUInteger;
    height: NSUInteger;
    depth: NSUInteger;
  end;
  MTLSizePtr = ^MTLSize;

  MTLRegion = record
    origin: MTLOrigin;
    size: MTLSize;
  end;
  MTLRegionPtr = ^MTLRegion;

  MTLSamplePosition = record
    x: single;
    y: single;
  end;
  MTLSamplePositionPtr = ^MTLSamplePosition;

  MTLResourceID = record
    _impl: cuint64;
  end;
  MTLResourceIDPtr = ^MTLResourceID;

  MTLTextureSwizzleChannels = record
    red: MTLTextureSwizzle;
    green: MTLTextureSwizzle;
    blue: MTLTextureSwizzle;
    alpha: MTLTextureSwizzle;
  end;
  MTLTextureSwizzleChannelsPtr = ^MTLTextureSwizzleChannels;

  MTLCounterResultTimestamp = record
    timestamp: cuint64;
  end;
  MTLCounterResultTimestampPtr = ^MTLCounterResultTimestamp;

  MTLCounterResultStageUtilization = record
    totalCycles: cuint64;
    vertexCycles: cuint64;
    tessellationCycles: cuint64;
    postTessellationVertexCycles: cuint64;
    fragmentCycles: cuint64;
    renderTargetCycles: cuint64;
  end;
  MTLCounterResultStageUtilizationPtr = ^MTLCounterResultStageUtilization;

  MTLCounterResultStatistic = record
    tessellationInputPatches: cuint64;
    vertexInvocations: cuint64;
    postTessellationVertexInvocations: cuint64;
    clipperInvocations: cuint64;
    clipperPrimitivesOut: cuint64;
    fragmentInvocations: cuint64;
    fragmentsPassed: cuint64;
    computeKernelInvocations: cuint64;
  end;
  MTLCounterResultStatisticPtr = ^MTLCounterResultStatistic;

  MTL4TimestampHeapEntry = record
    timestamp: cuint64;
  end;
  MTL4TimestampHeapEntryPtr = ^MTL4TimestampHeapEntry;

  MTLAccelerationStructureSizes = record
    accelerationStructureSize: NSUInteger;
    buildScratchBufferSize: NSUInteger;
    refitScratchBufferSize: NSUInteger;
  end;
  MTLAccelerationStructureSizesPtr = ^MTLAccelerationStructureSizes;

  MTLSizeAndAlign = record
    size: NSUInteger;
    align: NSUInteger;
  end;
  MTLSizeAndAlignPtr = ^MTLSizeAndAlign;

  MTLMapIndirectArguments = record
    regionOriginX: cuint32;
    regionOriginY: cuint32;
    regionOriginZ: cuint32;
    regionSizeWidth: cuint32;
    regionSizeHeight: cuint32;
    regionSizeDepth: cuint32;
    mipMapLevel: cuint32;
    sliceId: cuint32;
  end;
  MTLMapIndirectArgumentsPtr = ^MTLMapIndirectArguments;

  MTLClearColor = record
    red: double;
    green: double;
    blue: double;
    alpha: double;
  end;
  MTLClearColorPtr = ^MTLClearColor;

  MTLDispatchThreadgroupsIndirectArguments = record
    threadgroupsPerGrid: array[0..2] of cuint32;
  end;
  MTLDispatchThreadgroupsIndirectArgumentsPtr = ^MTLDispatchThreadgroupsIndirectArguments;

  MTLDispatchThreadsIndirectArguments = record
    threadsPerGrid: array[0..2] of cuint32;
    threadsPerThreadgroup: array[0..2] of cuint32;
  end;
  MTLDispatchThreadsIndirectArgumentsPtr = ^MTLDispatchThreadsIndirectArguments;

  MTLStageInRegionIndirectArguments = record
    stageInOrigin: array[0..2] of cuint32;
    stageInSize: array[0..2] of cuint32;
  end;
  MTLStageInRegionIndirectArgumentsPtr = ^MTLStageInRegionIndirectArguments;

  MTLScissorRect = record
    x: NSUInteger;
    y: NSUInteger;
    width: NSUInteger;
    height: NSUInteger;
  end;
  MTLScissorRectPtr = ^MTLScissorRect;

  MTLViewport = record
    originX: double;
    originY: double;
    width: double;
    height: double;
    znear: double;
    zfar: double;
  end;
  MTLViewportPtr = ^MTLViewport;

  MTLDrawPrimitivesIndirectArguments = record
    vertexCount: cuint32;
    instanceCount: cuint32;
    vertexStart: cuint32;
    baseInstance: cuint32;
  end;
  MTLDrawPrimitivesIndirectArgumentsPtr = ^MTLDrawPrimitivesIndirectArguments;

  MTLDrawIndexedPrimitivesIndirectArguments = record
    indexCount: cuint32;
    instanceCount: cuint32;
    indexStart: cuint32;
    baseVertex: cint32;
    baseInstance: cuint32;
  end;
  MTLDrawIndexedPrimitivesIndirectArgumentsPtr = ^MTLDrawIndexedPrimitivesIndirectArguments;

  MTLVertexAmplificationViewMapping = record
    viewportArrayIndexOffset: cuint32;
    renderTargetArrayIndexOffset: cuint32;
  end;
  MTLVertexAmplificationViewMappingPtr = ^MTLVertexAmplificationViewMapping;

  MTLDrawPatchIndirectArguments = record
    patchCount: cuint32;
    instanceCount: cuint32;
    patchStart: cuint32;
    baseInstance: cuint32;
  end;
  MTLDrawPatchIndirectArgumentsPtr = ^MTLDrawPatchIndirectArguments;

  MTLQuadTessellationFactorsHalf = record
    edgeTessellationFactor: array[0..3] of cuint16;
    insideTessellationFactor: array[0..1] of cuint16;
  end;
  MTLQuadTessellationFactorsHalfPtr = ^MTLQuadTessellationFactorsHalf;

  MTLTriangleTessellationFactorsHalf = record
    edgeTessellationFactor: array[0..2] of cuint16;
    insideTessellationFactor: cuint16;
  end;
  MTLTriangleTessellationFactorsHalfPtr = ^MTLTriangleTessellationFactorsHalf;

  MTL4BufferRange = record
    bufferAddress: MTLGPUAddress;
    length: cuint64;
  end;
  MTL4BufferRangePtr = ^MTL4BufferRange;

  MTLPackedFloat3 = record
    case longint of
      0: (x: single; y: single; z: single);
      1: (elements: array[0..2] of single);
  end;
  MTLPackedFloat3Ptr = ^MTLPackedFloat3;

  MTLPackedFloatQuaternion = record
    x: single;
    y: single;
    z: single;
    w: single;
  end;
  MTLPackedFloatQuaternionPtr = ^MTLPackedFloatQuaternion;

  MTLPackedFloat4x3 = record
    columns: array[0..3] of MTLPackedFloat3;
  end;
  MTLPackedFloat4x3Ptr = ^MTLPackedFloat4x3;

  MTLAxisAlignedBoundingBox = record
    min: MTLPackedFloat3;
    max: MTLPackedFloat3;
  end;
  MTLAxisAlignedBoundingBoxPtr = ^MTLAxisAlignedBoundingBox;

  MTLComponentTransform = record
    scale: MTLPackedFloat3;
    shear: MTLPackedFloat3;
    pivot: MTLPackedFloat3;
    rotation: MTLPackedFloatQuaternion;
    translation: MTLPackedFloat3;
  end;
  MTLComponentTransformPtr = ^MTLComponentTransform;

  MTLAccelerationStructureInstanceDescriptor = record
    transformationMatrix: MTLPackedFloat4x3;
    options: MTLAccelerationStructureInstanceOptions;
    mask: cuint32;
    intersectionFunctionTableOffset: cuint32;
    accelerationStructureIndex: cuint32;
  end;
  MTLAccelerationStructureInstanceDescriptorPtr = ^MTLAccelerationStructureInstanceDescriptor;

  MTLAccelerationStructureUserIDInstanceDescriptor = record
    transformationMatrix: MTLPackedFloat4x3;
    options: MTLAccelerationStructureInstanceOptions;
    mask: cuint32;
    intersectionFunctionTableOffset: cuint32;
    accelerationStructureIndex: cuint32;
    userID: cuint32;
  end;
  MTLAccelerationStructureUserIDInstanceDescriptorPtr = ^MTLAccelerationStructureUserIDInstanceDescriptor;

  MTLAccelerationStructureMotionInstanceDescriptor = record
    options: MTLAccelerationStructureInstanceOptions;
    mask: cuint32;
    intersectionFunctionTableOffset: cuint32;
    accelerationStructureIndex: cuint32;
    userID: cuint32;
    motionTransformsStartIndex: cuint32;
    motionTransformsCount: cuint32;
    motionStartBorderMode: MTLMotionBorderMode;
    motionEndBorderMode: MTLMotionBorderMode;
    motionStartTime: single;
    motionEndTime: single;
  end;
  MTLAccelerationStructureMotionInstanceDescriptorPtr = ^MTLAccelerationStructureMotionInstanceDescriptor;

  MTLIndirectAccelerationStructureInstanceDescriptor = record
    transformationMatrix: MTLPackedFloat4x3;
    options: MTLAccelerationStructureInstanceOptions;
    mask: cuint32;
    intersectionFunctionTableOffset: cuint32;
    userID: cuint32;
    accelerationStructureID: MTLResourceID;
  end;
  MTLIndirectAccelerationStructureInstanceDescriptorPtr = ^MTLIndirectAccelerationStructureInstanceDescriptor;

  MTLIndirectAccelerationStructureMotionInstanceDescriptor = record
    options: MTLAccelerationStructureInstanceOptions;
    mask: cuint32;
    intersectionFunctionTableOffset: cuint32;
    userID: cuint32;
    accelerationStructureID: MTLResourceID;
    motionTransformsStartIndex: cuint32;
    motionTransformsCount: cuint32;
    motionStartBorderMode: MTLMotionBorderMode;
    motionEndBorderMode: MTLMotionBorderMode;
    motionStartTime: single;
    motionEndTime: single;
  end;
  MTLIndirectAccelerationStructureMotionInstanceDescriptorPtr = ^MTLIndirectAccelerationStructureMotionInstanceDescriptor;

  MTL4UpdateSparseTextureMappingOperation = record
    mode: MTLSparseTextureMappingMode;
    textureRegion: MTLRegion;
    textureLevel: NSUInteger;
    textureSlice: NSUInteger;
    heapOffset: NSUInteger;
  end;
  MTL4UpdateSparseTextureMappingOperationPtr = ^MTL4UpdateSparseTextureMappingOperation;

  MTL4CopySparseTextureMappingOperation = record
    sourceRegion: MTLRegion;
    sourceLevel: NSUInteger;
    sourceSlice: NSUInteger;
    destinationOrigin: MTLOrigin;
    destinationLevel: NSUInteger;
    destinationSlice: NSUInteger;
  end;
  MTL4CopySparseTextureMappingOperationPtr = ^MTL4CopySparseTextureMappingOperation;

  MTL4UpdateSparseBufferMappingOperation = record
    mode: MTLSparseTextureMappingMode;
    bufferRange: NSRange;
    heapOffset: NSUInteger;
  end;
  MTL4UpdateSparseBufferMappingOperationPtr = ^MTL4UpdateSparseBufferMappingOperation;

  MTL4CopySparseBufferMappingOperation = record
    sourceRange: NSRange;
    destinationOffset: NSUInteger;
  end;
  MTL4CopySparseBufferMappingOperationPtr = ^MTL4CopySparseBufferMappingOperation;

  MTLIndirectCommandBufferExecutionRange = record
    location: cuint32;
    length: cuint32;
  end;
  MTLIndirectCommandBufferExecutionRangePtr = ^MTLIndirectCommandBufferExecutionRange;

  MTLIntersectionFunctionBufferArguments = record
    intersectionFunctionBuffer: cuint64;
    intersectionFunctionBufferSize: cuint64;
    intersectionFunctionStride: cuint64;
  end;
  MTLIntersectionFunctionBufferArgumentsPtr = ^MTLIntersectionFunctionBufferArguments;

  CAFrameRateRange = record
    minimum: single;
    maximum: single;
    preferred: single;
  end;
  CAFrameRateRangePtr = ^CAFrameRateRange;

const
  MTLBufferLayoutStrideDynamic = NSUInteger(18446744073709551615);
  MTLAttributeStrideStatic = NSUInteger(18446744073709551615);

type
  MTLDeviceProtocol = objcprotocol;
  MTLCommandEncoderProtocol = objcprotocol;
  MTLAllocationProtocol = objcprotocol;
  MTLHeapProtocol = objcprotocol;
  MTLResourceProtocol = objcprotocol;
  MTLBufferProtocol = objcprotocol;
  MTLTensorAuxiliaryPlaneProtocol = objcprotocol;
  MTLTensorProtocol = objcprotocol;
  MTLTextureProtocol = objcprotocol;
  MTLBindingProtocol = objcprotocol;
  MTLBufferBindingProtocol = objcprotocol;
  MTLThreadgroupBindingProtocol = objcprotocol;
  MTLTextureBindingProtocol = objcprotocol;
  MTLObjectPayloadBindingProtocol = objcprotocol;
  MTLTensorBindingProtocol = objcprotocol;
  MTLBinaryArchiveProtocol = objcprotocol;
  MTLFunctionProtocol = objcprotocol;
  MTLLibraryProtocol = objcprotocol;
  MTLDynamicLibraryProtocol = objcprotocol;
  MTLRenderPipelineStateProtocol = objcprotocol;
  MTLComputePipelineStateProtocol = objcprotocol;
  MTLArgumentEncoderProtocol = objcprotocol;
  MTLCounterProtocol = objcprotocol;
  MTLCounterSetProtocol = objcprotocol;
  MTLCounterSampleBufferProtocol = objcprotocol;
  MTL4CompilerProtocol = objcprotocol;
  MTL4CompilerTaskProtocol = objcprotocol;
  MTL4BinaryFunctionProtocol = objcprotocol;
  MTL4MachineLearningPipelineStateProtocol = objcprotocol;
  MTL4ArchiveProtocol = objcprotocol;
  MTL4PipelineDataSetSerializerProtocol = objcprotocol;
  MTL4CounterHeapProtocol = objcprotocol;
  MTLCommandQueueProtocol = objcprotocol;
  MTLDepthStencilStateProtocol = objcprotocol;
  MTLSamplerStateProtocol = objcprotocol;
  MTLFenceProtocol = objcprotocol;
  MTLRasterizationRateMapProtocol = objcprotocol;
  MTLIndirectRenderCommandEncoderProtocol = objcprotocol;
  MTLIndirectComputeCommandEncoderProtocol = objcprotocol;
  MTLIndirectCommandBufferProtocol = objcprotocol;
  MTLEventProtocol = objcprotocol;
  MTLSharedEventProtocol = objcprotocol;
  MTLAccelerationStructureProtocol = objcprotocol;
  MTLFunctionHandleProtocol = objcprotocol;
  MTLVisibleFunctionTableProtocol = objcprotocol;
  MTLIntersectionFunctionTableProtocol = objcprotocol;
  MTLLogStateProtocol = objcprotocol;
  MTLResidencySetProtocol = objcprotocol;
  MTL4CommandQueueProtocol = objcprotocol;
  MTL4CommandBufferProtocol = objcprotocol;
  MTL4CommandAllocatorProtocol = objcprotocol;
  MTL4ArgumentTableProtocol = objcprotocol;
  MTLTextureViewPoolProtocol = objcprotocol;
  MTLIOFileHandleProtocol = objcprotocol;
  MTLIOCommandQueueProtocol = objcprotocol;
  MTLResourceStateCommandEncoderProtocol = objcprotocol;
  MTLBlitCommandEncoderProtocol = objcprotocol;
  MTLRenderCommandEncoderProtocol = objcprotocol;
  MTLParallelRenderCommandEncoderProtocol = objcprotocol;
  MTLComputeCommandEncoderProtocol = objcprotocol;
  MTLDrawableProtocol = objcprotocol;
  MTLCommandBufferProtocol = objcprotocol;
  MTLLogContainerProtocol = objcprotocol;
  MTLAccelerationStructureCommandEncoderProtocol = objcprotocol;
  MTLCommandBufferEncoderInfoProtocol = objcprotocol;
  MTL4CommandEncoderProtocol = objcprotocol;
  MTL4RenderCommandEncoderProtocol = objcprotocol;
  MTL4ComputeCommandEncoderProtocol = objcprotocol;
  MTL4MachineLearningCommandEncoderProtocol = objcprotocol;
  MTL4CommitFeedbackProtocol = objcprotocol;
  MTLCaptureScopeProtocol = objcprotocol;
  MTLIndirectRenderCommandProtocol = objcprotocol;
  MTLIndirectComputeCommandProtocol = objcprotocol;
  MTLFunctionLogDebugLocationProtocol = objcprotocol;
  MTLFunctionLogProtocol = objcprotocol;
  MTLFunctionStitchingAttributeProtocol = objcprotocol;
  MTLFunctionStitchingNodeProtocol = objcprotocol;
  MTLIOCommandBufferProtocol = objcprotocol;
  MTLIOScratchBufferProtocol = objcprotocol;
  MTLIOScratchBufferAllocatorProtocol = objcprotocol;
  MTLResourceViewPoolProtocol = objcprotocol;
  CAMetalDrawableProtocol = objcprotocol;
  CAMetalDisplayLinkDelegateProtocol = objcprotocol;
  MTLTensorExtents = objcclass;
  MTLTensorAuxiliaryPlaneDescriptor = objcclass;
  MTLTensorAuxiliaryPlaneDescriptorMap = objcclass;
  MTLTensorDescriptor = objcclass;
  MTLTensorBufferAttachments = objcclass;
  MTLTextureDescriptor = objcclass;
  MTLSharedTextureHandle = objcclass;
  MTLTextureViewDescriptor = objcclass;
  MTLArgument = objcclass;
  MTLStructType = objcclass;
  MTLArrayType = objcclass;
  MTLTextureReferenceType = objcclass;
  MTLPointerType = objcclass;
  MTLTensorReferenceType = objcclass;
  MTLType = objcclass;
  MTLStructMember = objcclass;
  MTLTensorAuxiliaryPlaneType = objcclass;
  MTLFunctionConstantValues = objcclass;
  MTLFunctionDescriptor = objcclass;
  MTLIntersectionFunctionDescriptor = objcclass;
  MTLCompileOptions = objcclass;
  MTLRenderPipelineReflection = objcclass;
  MTLComputePipelineReflection = objcclass;
  MTLVertexAttribute = objcclass;
  MTLAttribute = objcclass;
  MTLFunctionConstant = objcclass;
  MTLFunctionReflection = objcclass;
  MTLCounterSampleBufferDescriptor = objcclass;
  MTL4LibraryDescriptor = objcclass;
  MTL4FunctionDescriptor = objcclass;
  MTL4RenderPipelineDescriptor = objcclass;
  MTL4ComputePipelineDescriptor = objcclass;
  MTL4PipelineDescriptor = objcclass;
  MTL4MachineLearningPipelineDescriptor = objcclass;
  MTL4BinaryFunctionDescriptor = objcclass;
  MTL4PipelineStageDynamicLinkingDescriptor = objcclass;
  MTL4RenderPipelineDynamicLinkingDescriptor = objcclass;
  MTL4CompilerDescriptor = objcclass;
  MTL4CompilerTaskOptions = objcclass;
  MTL4CounterHeapDescriptor = objcclass;
  MTLRasterizationRateLayerDescriptor = objcclass;
  MTLRasterizationRateMapDescriptor = objcclass;
  MTLTileRenderPipelineDescriptor = objcclass;
  MTLMeshRenderPipelineDescriptor = objcclass;
  MTLSamplerDescriptor = objcclass;
  MTLRenderPipelineColorAttachmentDescriptor = objcclass;
  MTLDepthStencilDescriptor = objcclass;
  MTLRenderPipelineDescriptor = objcclass;
  MTLRenderPassDescriptor = objcclass;
  MTLComputePassDescriptor = objcclass;
  MTLBlitPassDescriptor = objcclass;
  MTLComputePipelineDescriptor = objcclass;
  MTLCommandQueueDescriptor = objcclass;
  MTLHeapDescriptor = objcclass;
  MTLIndirectCommandBufferDescriptor = objcclass;
  MTLSharedEventHandle = objcclass;
  MTLBinaryArchiveDescriptor = objcclass;
  MTLAccelerationStructureDescriptor = objcclass;
  MTLVisibleFunctionTableDescriptor = objcclass;
  MTLIntersectionFunctionTableDescriptor = objcclass;
  MTLStitchedLibraryDescriptor = objcclass;
  MTLLogStateDescriptor = objcclass;
  MTLResidencySetDescriptor = objcclass;
  MTL4CommandQueueDescriptor = objcclass;
  MTL4CommandAllocatorDescriptor = objcclass;
  MTL4ArgumentTableDescriptor = objcclass;
  MTLResourceViewPoolDescriptor = objcclass;
  MTL4PipelineDataSetSerializerDescriptor = objcclass;
  MTLIOCommandQueueDescriptor = objcclass;
  MTLArgumentDescriptor = objcclass;
  MTLArchitecture = objcclass;
  MTLResourceStatePassSampleBufferAttachmentDescriptor = objcclass;
  MTLResourceStatePassSampleBufferAttachmentDescriptorArray = objcclass;
  MTLResourceStatePassDescriptor = objcclass;
  MTLRenderPassAttachmentDescriptor = objcclass;
  MTLRenderPassColorAttachmentDescriptor = objcclass;
  MTLRenderPassDepthAttachmentDescriptor = objcclass;
  MTLRenderPassStencilAttachmentDescriptor = objcclass;
  MTLRenderPassColorAttachmentDescriptorArray = objcclass;
  MTLRenderPassSampleBufferAttachmentDescriptor = objcclass;
  MTLRenderPassSampleBufferAttachmentDescriptorArray = objcclass;
  MTLBlitPassSampleBufferAttachmentDescriptor = objcclass;
  MTLBlitPassSampleBufferAttachmentDescriptorArray = objcclass;
  MTLAccelerationStructurePassDescriptor = objcclass;
  MTLCommandBufferDescriptor = objcclass;
  MTLComputePassSampleBufferAttachmentDescriptor = objcclass;
  MTLComputePassSampleBufferAttachmentDescriptorArray = objcclass;
  MTLStencilDescriptor = objcclass;
  MTLVertexBufferLayoutDescriptor = objcclass;
  MTLVertexBufferLayoutDescriptorArray = objcclass;
  MTLVertexAttributeDescriptor = objcclass;
  MTLVertexAttributeDescriptorArray = objcclass;
  MTLVertexDescriptor = objcclass;
  MTLBufferLayoutDescriptor = objcclass;
  MTLBufferLayoutDescriptorArray = objcclass;
  MTLAttributeDescriptor = objcclass;
  MTLAttributeDescriptorArray = objcclass;
  MTLStageInputOutputDescriptor = objcclass;
  MTLPipelineBufferDescriptor = objcclass;
  MTLPipelineBufferDescriptorArray = objcclass;
  MTLLinkedFunctions = objcclass;
  MTLLogicalToPhysicalColorAttachmentMap = objcclass;
  MTLRenderPipelineColorAttachmentDescriptorArray = objcclass;
  MTLRenderPipelineFunctionsDescriptor = objcclass;
  MTL4RenderPipelineBinaryFunctionsDescriptor = objcclass;
  MTLTileRenderPipelineColorAttachmentDescriptor = objcclass;
  MTLTileRenderPipelineColorAttachmentDescriptorArray = objcclass;
  MTLAccelerationStructureGeometryDescriptor = objcclass;
  MTLPrimitiveAccelerationStructureDescriptor = objcclass;
  MTLAccelerationStructureTriangleGeometryDescriptor = objcclass;
  MTLAccelerationStructureBoundingBoxGeometryDescriptor = objcclass;
  MTLMotionKeyframeData = objcclass;
  MTLAccelerationStructureMotionTriangleGeometryDescriptor = objcclass;
  MTLAccelerationStructureMotionBoundingBoxGeometryDescriptor = objcclass;
  MTLAccelerationStructureCurveGeometryDescriptor = objcclass;
  MTLAccelerationStructureMotionCurveGeometryDescriptor = objcclass;
  MTLInstanceAccelerationStructureDescriptor = objcclass;
  MTLIndirectInstanceAccelerationStructureDescriptor = objcclass;
  MTL4RenderPassDescriptor = objcclass;
  MTL4CommandBufferOptions = objcclass;
  MTLSharedEventListener = objcclass;
  MTL4CommitOptions = objcclass;
  MTLCaptureDescriptor = objcclass;
  MTLCaptureManager = objcclass;
  MTLAccelerationStructurePassSampleBufferAttachmentDescriptor = objcclass;
  MTLAccelerationStructurePassSampleBufferAttachmentDescriptorArray = objcclass;
  MTLRasterizationRateSampleArray = objcclass;
  MTLRasterizationRateLayerArray = objcclass;
  MTLFunctionStitchingAttributeAlwaysInline = objcclass;
  MTLFunctionStitchingInputNode = objcclass;
  MTLFunctionStitchingFunctionNode = objcclass;
  MTLFunctionStitchingGraph = objcclass;
  MTL4AccelerationStructureDescriptor = objcclass;
  MTL4AccelerationStructureGeometryDescriptor = objcclass;
  MTL4PrimitiveAccelerationStructureDescriptor = objcclass;
  MTL4AccelerationStructureTriangleGeometryDescriptor = objcclass;
  MTL4AccelerationStructureBoundingBoxGeometryDescriptor = objcclass;
  MTL4AccelerationStructureMotionTriangleGeometryDescriptor = objcclass;
  MTL4AccelerationStructureMotionBoundingBoxGeometryDescriptor = objcclass;
  MTL4AccelerationStructureCurveGeometryDescriptor = objcclass;
  MTL4AccelerationStructureMotionCurveGeometryDescriptor = objcclass;
  MTL4InstanceAccelerationStructureDescriptor = objcclass;
  MTL4IndirectInstanceAccelerationStructureDescriptor = objcclass;
  MTL4LibraryFunctionDescriptor = objcclass;
  MTL4SpecializedFunctionDescriptor = objcclass;
  MTL4StitchedFunctionDescriptor = objcclass;
  MTL4PipelineOptions = objcclass;
  MTL4StaticLinkingDescriptor = objcclass;
  MTL4RenderPipelineColorAttachmentDescriptor = objcclass;
  MTL4RenderPipelineColorAttachmentDescriptorArray = objcclass;
  MTL4MachineLearningPipelineReflection = objcclass;
  MTL4TileRenderPipelineDescriptor = objcclass;
  MTL4MeshRenderPipelineDescriptor = objcclass;
  CAMetalLayer = objcclass;
  CAMetalDisplayLink = objcclass;
  CAMetalDisplayLinkUpdate = objcclass;
  CAEDRMetadata = objcclass;

  MTLAutoreleasedRenderPipelineReflectionPtr = ^MTLAutoreleasedRenderPipelineReflection;
  MTLAutoreleasedComputePipelineReflectionPtr = ^MTLAutoreleasedComputePipelineReflection;
  MTLTimestampPtr = ^MTLTimestamp;
  MTLAutoreleasedArgumentPtr = ^MTLAutoreleasedArgument;
  MTLBufferProtocolPtr = ^MTLBufferProtocol;
  MTLTextureProtocolPtr = ^MTLTextureProtocol;
  MTLSamplerStateProtocolPtr = ^MTLSamplerStateProtocol;
  MTLRenderPipelineStateProtocolPtr = ^MTLRenderPipelineStateProtocol;
  MTLComputePipelineStateProtocolPtr = ^MTLComputePipelineStateProtocol;
  MTLIndirectCommandBufferProtocolPtr = ^MTLIndirectCommandBufferProtocol;
  MTLVisibleFunctionTableProtocolPtr = ^MTLVisibleFunctionTableProtocol;
  MTLIntersectionFunctionTableProtocolPtr = ^MTLIntersectionFunctionTableProtocol;
  MTLDepthStencilStateProtocolPtr = ^MTLDepthStencilStateProtocol;
  MTLResidencySetProtocolPtr = ^MTLResidencySetProtocol;
  MTLFunctionHandleProtocolPtr = ^MTLFunctionHandleProtocol;
  MTLAllocationProtocolPtr = ^MTLAllocationProtocol;
  MTL4CommandBufferProtocolPtr = ^MTL4CommandBufferProtocol;
  MTLResourceProtocolPtr = ^MTLResourceProtocol;
  MTLHeapProtocolPtr = ^MTLHeapProtocol;
  MTLRasterizationRateLayerDescriptorPtr = ^MTLRasterizationRateLayerDescriptor;

  MTLCoordinate2D = MTLSamplePosition;
  MTLArgumentAccess = MTLBindingAccess;
  MTLAutoreleasedRenderPipelineReflection = MTLRenderPipelineReflection;
  MTLAutoreleasedComputePipelineReflection = MTLComputePipelineReflection;
  MTLAutoreleasedArgument = MTLArgument;
  MTLIOCompressionContext = pointer;

  MTLNewLibraryCompletionHandler = reference to procedure(arg1: MTLLibraryProtocol; arg2: NSError); cdecl; cblock;
  MTLNewRenderPipelineStateCompletionHandler = reference to procedure(arg1: MTLRenderPipelineStateProtocol; arg2: NSError); cdecl; cblock;
  MTLNewRenderPipelineStateWithReflectionCompletionHandler = reference to procedure(arg1: MTLRenderPipelineStateProtocol; arg2: MTLRenderPipelineReflection; arg3: NSError); cdecl; cblock;
  MTLNewComputePipelineStateCompletionHandler = reference to procedure(arg1: MTLComputePipelineStateProtocol; arg2: NSError); cdecl; cblock;
  MTLNewComputePipelineStateWithReflectionCompletionHandler = reference to procedure(arg1: MTLComputePipelineStateProtocol; arg2: MTLComputePipelineReflection; arg3: NSError); cdecl; cblock;
  MTLNewDynamicLibraryCompletionHandler = reference to procedure(arg1: MTLDynamicLibraryProtocol; arg2: NSError); cdecl; cblock;
  MTL4NewBinaryFunctionCompletionHandler = reference to procedure(arg1: MTL4BinaryFunctionProtocol; arg2: NSError); cdecl; cblock;
  MTL4NewMachineLearningPipelineStateCompletionHandler = reference to procedure(arg1: MTL4MachineLearningPipelineStateProtocol; arg2: NSError); cdecl; cblock;
  MTLDeviceNotificationHandler = reference to procedure(arg1: MTLDeviceProtocol; arg2: MTLDeviceNotificationName); cdecl; cblock;
  MTLCommandBufferHandler = reference to procedure(arg1: MTLCommandBufferProtocol); cdecl; cblock;
  MTLDrawablePresentedHandler = reference to procedure(arg1: MTLDrawableProtocol); cdecl; cblock;
  MTLSharedEventNotificationBlock = reference to procedure(arg1: MTLSharedEventProtocol; arg2: cuint64); cdecl; cblock;
  MTL4CommitFeedbackHandler = reference to procedure(arg1: MTL4CommitFeedbackProtocol); cdecl; cblock;
  MTLIOCommandBufferHandler = reference to procedure(arg1: MTLIOCommandBufferProtocol); cdecl; cblock;
  MTLDevice_newBufferWithBytesNoCopy_length_options_deallocator_Block = reference to procedure(arg1: pointer; arg2: NSUInteger); cdecl; cblock;
  MTLLibrary_newFunctionWithName_constantValues_completionHandler_Block = reference to procedure(arg1: MTLFunctionProtocol; arg2: NSError); cdecl; cblock;
  MTLLibrary_newFunctionWithDescriptor_completionHandler_Block = reference to procedure(arg1: MTLFunctionProtocol; arg2: NSError); cdecl; cblock;
  MTLLibrary_newIntersectionFunctionWithDescriptor_completionHandler_Block = reference to procedure(arg1: MTLFunctionProtocol; arg2: NSError); cdecl; cblock;
  MTLLogState_addLogHandler_Block = reference to procedure(arg1: NSString; arg2: NSString; arg3: MTLLogLevel; arg4: NSString); cdecl; cblock;

  MTLDeviceProtocol = objcprotocol external name 'MTLDevice' (NSObjectProtocol)
    function newLogStateWithDescriptor_error(descriptor: MTLLogStateDescriptor; error: NSErrorPtr): MTLLogStateProtocol; message 'newLogStateWithDescriptor:error:';
    function newCommandQueue: MTLCommandQueueProtocol; message 'newCommandQueue';
    function newCommandQueueWithMaxCommandBufferCount(maxCommandBufferCount: NSUInteger): MTLCommandQueueProtocol; message 'newCommandQueueWithMaxCommandBufferCount:';
    function newCommandQueueWithDescriptor(descriptor: MTLCommandQueueDescriptor): MTLCommandQueueProtocol; message 'newCommandQueueWithDescriptor:';
    function heapTextureSizeAndAlignWithDescriptor(desc: MTLTextureDescriptor): MTLSizeAndAlign; message 'heapTextureSizeAndAlignWithDescriptor:';
    function heapBufferSizeAndAlignWithLength_options(length: NSUInteger; options: MTLResourceOptions): MTLSizeAndAlign; message 'heapBufferSizeAndAlignWithLength:options:';
    function newHeapWithDescriptor(descriptor: MTLHeapDescriptor): MTLHeapProtocol; message 'newHeapWithDescriptor:';
    function newBufferWithLength_options(length: NSUInteger; options: MTLResourceOptions): MTLBufferProtocol; message 'newBufferWithLength:options:';
    function newBufferWithBytes_length_options(pointer: pointer; length: NSUInteger; options: MTLResourceOptions): MTLBufferProtocol; message 'newBufferWithBytes:length:options:';
    function newBufferWithBytesNoCopy_length_options_deallocator(pointer: pointer; length: NSUInteger; options: MTLResourceOptions; deallocator: MTLDevice_newBufferWithBytesNoCopy_length_options_deallocator_Block): MTLBufferProtocol; message 'newBufferWithBytesNoCopy:length:options:deallocator:';
    function newDepthStencilStateWithDescriptor(descriptor: MTLDepthStencilDescriptor): MTLDepthStencilStateProtocol; message 'newDepthStencilStateWithDescriptor:';
    function newTextureWithDescriptor(descriptor: MTLTextureDescriptor): MTLTextureProtocol; message 'newTextureWithDescriptor:';
    function newTextureWithDescriptor_iosurface_plane(descriptor: MTLTextureDescriptor; iosurface: IOSurfaceRef; plane: NSUInteger): MTLTextureProtocol; message 'newTextureWithDescriptor:iosurface:plane:';
    function newSharedTextureWithDescriptor(descriptor: MTLTextureDescriptor): MTLTextureProtocol; message 'newSharedTextureWithDescriptor:';
    function newSharedTextureWithHandle(sharedHandle: MTLSharedTextureHandle): MTLTextureProtocol; message 'newSharedTextureWithHandle:';
    function newSamplerStateWithDescriptor(descriptor: MTLSamplerDescriptor): MTLSamplerStateProtocol; message 'newSamplerStateWithDescriptor:';
    function newDefaultLibrary: MTLLibraryProtocol; message 'newDefaultLibrary';
    function newDefaultLibraryWithBundle_error(bundle: NSBundle; error: NSErrorPtr): MTLLibraryProtocol; message 'newDefaultLibraryWithBundle:error:';
    function newLibraryWithFile_error(filepath: NSString; error: NSErrorPtr): MTLLibraryProtocol; message 'newLibraryWithFile:error:';
    function newLibraryWithURL_error(url: NSURL; error: NSErrorPtr): MTLLibraryProtocol; message 'newLibraryWithURL:error:';
    function newLibraryWithData_error(data: dispatch_data_t; error: NSErrorPtr): MTLLibraryProtocol; message 'newLibraryWithData:error:';
    function newLibraryWithSource_options_error(source: NSString; options: MTLCompileOptions; error: NSErrorPtr): MTLLibraryProtocol; message 'newLibraryWithSource:options:error:';
    procedure newLibraryWithSource_options_completionHandler(source: NSString; options: MTLCompileOptions; completionHandler: MTLNewLibraryCompletionHandler); message 'newLibraryWithSource:options:completionHandler:';
    function newLibraryWithStitchedDescriptor_error(descriptor: MTLStitchedLibraryDescriptor; error: NSErrorPtr): MTLLibraryProtocol; message 'newLibraryWithStitchedDescriptor:error:';
    procedure newLibraryWithStitchedDescriptor_completionHandler(descriptor: MTLStitchedLibraryDescriptor; completionHandler: MTLNewLibraryCompletionHandler); message 'newLibraryWithStitchedDescriptor:completionHandler:';
    function newRenderPipelineStateWithDescriptor_error(descriptor: MTLRenderPipelineDescriptor; error: NSErrorPtr): MTLRenderPipelineStateProtocol; message 'newRenderPipelineStateWithDescriptor:error:';
    function newRenderPipelineStateWithDescriptor_options_reflection_error(descriptor: MTLRenderPipelineDescriptor; options: MTLPipelineOption; reflection: MTLAutoreleasedRenderPipelineReflectionPtr; error: NSErrorPtr): MTLRenderPipelineStateProtocol; message 'newRenderPipelineStateWithDescriptor:options:reflection:error:';
    procedure newRenderPipelineStateWithDescriptor_completionHandler(descriptor: MTLRenderPipelineDescriptor; completionHandler: MTLNewRenderPipelineStateCompletionHandler); message 'newRenderPipelineStateWithDescriptor:completionHandler:';
    procedure newRenderPipelineStateWithDescriptor_options_completionHandler(descriptor: MTLRenderPipelineDescriptor; options: MTLPipelineOption; completionHandler: MTLNewRenderPipelineStateWithReflectionCompletionHandler); message 'newRenderPipelineStateWithDescriptor:options:completionHandler:';
    function newComputePipelineStateWithFunction_error(computeFunction: MTLFunctionProtocol; error: NSErrorPtr): MTLComputePipelineStateProtocol; message 'newComputePipelineStateWithFunction:error:';
    function newComputePipelineStateWithFunction_options_reflection_error(computeFunction: MTLFunctionProtocol; options: MTLPipelineOption; reflection: MTLAutoreleasedComputePipelineReflectionPtr; error: NSErrorPtr): MTLComputePipelineStateProtocol; message 'newComputePipelineStateWithFunction:options:reflection:error:';
    procedure newComputePipelineStateWithFunction_completionHandler(computeFunction: MTLFunctionProtocol; completionHandler: MTLNewComputePipelineStateCompletionHandler); message 'newComputePipelineStateWithFunction:completionHandler:';
    procedure newComputePipelineStateWithFunction_options_completionHandler(computeFunction: MTLFunctionProtocol; options: MTLPipelineOption; completionHandler: MTLNewComputePipelineStateWithReflectionCompletionHandler); message 'newComputePipelineStateWithFunction:options:completionHandler:';
    function newComputePipelineStateWithDescriptor_options_reflection_error(descriptor: MTLComputePipelineDescriptor; options: MTLPipelineOption; reflection: MTLAutoreleasedComputePipelineReflectionPtr; error: NSErrorPtr): MTLComputePipelineStateProtocol; message 'newComputePipelineStateWithDescriptor:options:reflection:error:';
    procedure newComputePipelineStateWithDescriptor_options_completionHandler(descriptor: MTLComputePipelineDescriptor; options: MTLPipelineOption; completionHandler: MTLNewComputePipelineStateWithReflectionCompletionHandler); message 'newComputePipelineStateWithDescriptor:options:completionHandler:';
    function newFence: MTLFenceProtocol; message 'newFence';
    function supportsFeatureSet(featureSet: MTLFeatureSet): ObjCBOOL; message 'supportsFeatureSet:';
    function supportsFamily(gpuFamily: MTLGPUFamily): ObjCBOOL; message 'supportsFamily:';
    function supportsTextureSampleCount(sampleCount: NSUInteger): ObjCBOOL; message 'supportsTextureSampleCount:';
    function minimumLinearTextureAlignmentForPixelFormat(format: MTLPixelFormat): NSUInteger; message 'minimumLinearTextureAlignmentForPixelFormat:';
    function minimumTextureBufferAlignmentForPixelFormat(format: MTLPixelFormat): NSUInteger; message 'minimumTextureBufferAlignmentForPixelFormat:';
    function newRenderPipelineStateWithTileDescriptor_options_reflection_error(descriptor: MTLTileRenderPipelineDescriptor; options: MTLPipelineOption; reflection: MTLAutoreleasedRenderPipelineReflectionPtr; error: NSErrorPtr): MTLRenderPipelineStateProtocol; message 'newRenderPipelineStateWithTileDescriptor:options:reflection:error:';
    procedure newRenderPipelineStateWithTileDescriptor_options_completionHandler(descriptor: MTLTileRenderPipelineDescriptor; options: MTLPipelineOption; completionHandler: MTLNewRenderPipelineStateWithReflectionCompletionHandler); message 'newRenderPipelineStateWithTileDescriptor:options:completionHandler:';
    function newRenderPipelineStateWithMeshDescriptor_options_reflection_error(descriptor: MTLMeshRenderPipelineDescriptor; options: MTLPipelineOption; reflection: MTLAutoreleasedRenderPipelineReflectionPtr; error: NSErrorPtr): MTLRenderPipelineStateProtocol; message 'newRenderPipelineStateWithMeshDescriptor:options:reflection:error:';
    procedure newRenderPipelineStateWithMeshDescriptor_options_completionHandler(descriptor: MTLMeshRenderPipelineDescriptor; options: MTLPipelineOption; completionHandler: MTLNewRenderPipelineStateWithReflectionCompletionHandler); message 'newRenderPipelineStateWithMeshDescriptor:options:completionHandler:';
    procedure getDefaultSamplePositions_count(positions: MTLSamplePositionPtr; count: NSUInteger); message 'getDefaultSamplePositions:count:';
    function newArgumentEncoderWithArguments(arguments: NSArray): MTLArgumentEncoderProtocol; message 'newArgumentEncoderWithArguments:';
    function supportsRasterizationRateMapWithLayerCount(layerCount: NSUInteger): ObjCBOOL; message 'supportsRasterizationRateMapWithLayerCount:';
    function newRasterizationRateMapWithDescriptor(descriptor: MTLRasterizationRateMapDescriptor): MTLRasterizationRateMapProtocol; message 'newRasterizationRateMapWithDescriptor:';
    function newIndirectCommandBufferWithDescriptor_maxCommandCount_options(descriptor: MTLIndirectCommandBufferDescriptor; maxCount: NSUInteger; options: MTLResourceOptions): MTLIndirectCommandBufferProtocol; message 'newIndirectCommandBufferWithDescriptor:maxCommandCount:options:';
    function newEvent: MTLEventProtocol; message 'newEvent';
    function newSharedEvent: MTLSharedEventProtocol; message 'newSharedEvent';
    function newSharedEventWithHandle(sharedEventHandle: MTLSharedEventHandle): MTLSharedEventProtocol; message 'newSharedEventWithHandle:';
    function newIOHandleWithURL_error(url: NSURL; error: NSErrorPtr): MTLIOFileHandleProtocol; message 'newIOHandleWithURL:error:';
    function newIOCommandQueueWithDescriptor_error(descriptor: MTLIOCommandQueueDescriptor; error: NSErrorPtr): MTLIOCommandQueueProtocol; message 'newIOCommandQueueWithDescriptor:error:';
    function newIOHandleWithURL_compressionMethod_error(url: NSURL; compressionMethod: MTLIOCompressionMethod; error: NSErrorPtr): MTLIOFileHandleProtocol; message 'newIOHandleWithURL:compressionMethod:error:';
    function newIOFileHandleWithURL_error(url: NSURL; error: NSErrorPtr): MTLIOFileHandleProtocol; message 'newIOFileHandleWithURL:error:';
    function newIOFileHandleWithURL_compressionMethod_error(url: NSURL; compressionMethod: MTLIOCompressionMethod; error: NSErrorPtr): MTLIOFileHandleProtocol; message 'newIOFileHandleWithURL:compressionMethod:error:';
    function sparseTileSizeWithTextureType_pixelFormat_sampleCount(textureType: MTLTextureType; pixelFormat: MTLPixelFormat; sampleCount: NSUInteger): MTLSize; message 'sparseTileSizeWithTextureType:pixelFormat:sampleCount:';
    procedure convertSparsePixelRegions_toTileRegions_withTileSize_alignmentMode_numRegions(pixelRegions: MTLRegionPtr; tileRegions: MTLRegionPtr; tileSize: MTLSize; mode: MTLSparseTextureRegionAlignmentMode; numRegions: NSUInteger); message 'convertSparsePixelRegions:toTileRegions:withTileSize:alignmentMode:numRegions:';
    procedure convertSparseTileRegions_toPixelRegions_withTileSize_numRegions(tileRegions: MTLRegionPtr; pixelRegions: MTLRegionPtr; tileSize: MTLSize; numRegions: NSUInteger); message 'convertSparseTileRegions:toPixelRegions:withTileSize:numRegions:';
    function sparseTileSizeInBytesForSparsePageSize(sparsePageSize: MTLSparsePageSize): NSUInteger; message 'sparseTileSizeInBytesForSparsePageSize:';
    function sparseTileSizeWithTextureType_pixelFormat_sampleCount_sparsePageSize(textureType: MTLTextureType; pixelFormat: MTLPixelFormat; sampleCount: NSUInteger; sparsePageSize: MTLSparsePageSize): MTLSize; message 'sparseTileSizeWithTextureType:pixelFormat:sampleCount:sparsePageSize:';
    function newCounterSampleBufferWithDescriptor_error(descriptor: MTLCounterSampleBufferDescriptor; error: NSErrorPtr): MTLCounterSampleBufferProtocol; message 'newCounterSampleBufferWithDescriptor:error:';
    procedure sampleTimestamps_gpuTimestamp(cpuTimestamp: MTLTimestampPtr; gpuTimestamp: MTLTimestampPtr); message 'sampleTimestamps:gpuTimestamp:';
    function newArgumentEncoderWithBufferBinding(bufferBinding: MTLBufferBindingProtocol): MTLArgumentEncoderProtocol; message 'newArgumentEncoderWithBufferBinding:';
    function supportsCounterSampling(samplingPoint: MTLCounterSamplingPoint): ObjCBOOL; message 'supportsCounterSampling:';
    function supportsVertexAmplificationCount(count: NSUInteger): ObjCBOOL; message 'supportsVertexAmplificationCount:';
    function newDynamicLibrary_error(library_: MTLLibraryProtocol; error: NSErrorPtr): MTLDynamicLibraryProtocol; message 'newDynamicLibrary:error:';
    function newDynamicLibraryWithURL_error(url: NSURL; error: NSErrorPtr): MTLDynamicLibraryProtocol; message 'newDynamicLibraryWithURL:error:';
    function newBinaryArchiveWithDescriptor_error(descriptor: MTLBinaryArchiveDescriptor; error: NSErrorPtr): MTLBinaryArchiveProtocol; message 'newBinaryArchiveWithDescriptor:error:';
    function accelerationStructureSizesWithDescriptor(descriptor: MTLAccelerationStructureDescriptor): MTLAccelerationStructureSizes; message 'accelerationStructureSizesWithDescriptor:';
    function newAccelerationStructureWithSize(size: NSUInteger): MTLAccelerationStructureProtocol; message 'newAccelerationStructureWithSize:';
    function newAccelerationStructureWithDescriptor(descriptor: MTLAccelerationStructureDescriptor): MTLAccelerationStructureProtocol; message 'newAccelerationStructureWithDescriptor:';
    function heapAccelerationStructureSizeAndAlignWithSize(size: NSUInteger): MTLSizeAndAlign; message 'heapAccelerationStructureSizeAndAlignWithSize:';
    function heapAccelerationStructureSizeAndAlignWithDescriptor(descriptor: MTLAccelerationStructureDescriptor): MTLSizeAndAlign; message 'heapAccelerationStructureSizeAndAlignWithDescriptor:';
    function newResidencySetWithDescriptor_error(desc: MTLResidencySetDescriptor; error: NSErrorPtr): MTLResidencySetProtocol; message 'newResidencySetWithDescriptor:error:';
    function tensorSizeAndAlignWithDescriptor(descriptor: MTLTensorDescriptor): MTLSizeAndAlign; message 'tensorSizeAndAlignWithDescriptor:';
    function newTensorWithDescriptor_error(descriptor: MTLTensorDescriptor; error: NSErrorPtr): MTLTensorProtocol; message 'newTensorWithDescriptor:error:';
    function newTensorWithDescriptor_attachments_error(descriptor: MTLTensorDescriptor; attachments: MTLTensorBufferAttachments; error: NSErrorPtr): MTLTensorProtocol; message 'newTensorWithDescriptor:attachments:error:';
    function functionHandleWithFunction(function_: MTLFunctionProtocol): MTLFunctionHandleProtocol; message 'functionHandleWithFunction:';
    function newCommandAllocator: MTL4CommandAllocatorProtocol; message 'newCommandAllocator';
    function newCommandAllocatorWithDescriptor_error(descriptor: MTL4CommandAllocatorDescriptor; error: NSErrorPtr): MTL4CommandAllocatorProtocol; message 'newCommandAllocatorWithDescriptor:error:';
    function newMTL4CommandQueue: MTL4CommandQueueProtocol; message 'newMTL4CommandQueue';
    function newMTL4CommandQueueWithDescriptor_error(descriptor: MTL4CommandQueueDescriptor; error: NSErrorPtr): MTL4CommandQueueProtocol; message 'newMTL4CommandQueueWithDescriptor:error:';
    function newCommandBuffer: MTL4CommandBufferProtocol; message 'newCommandBuffer';
    function newArgumentTableWithDescriptor_error(descriptor: MTL4ArgumentTableDescriptor; error: NSErrorPtr): MTL4ArgumentTableProtocol; message 'newArgumentTableWithDescriptor:error:';
    function newTextureViewPoolWithDescriptor_error(descriptor: MTLResourceViewPoolDescriptor; error: NSErrorPtr): MTLTextureViewPoolProtocol; message 'newTextureViewPoolWithDescriptor:error:';
    function newCompilerWithDescriptor_error(descriptor: MTL4CompilerDescriptor; error: NSErrorPtr): MTL4CompilerProtocol; message 'newCompilerWithDescriptor:error:';
    function newArchiveWithURL_error(url: NSURL; error: NSErrorPtr): MTL4ArchiveProtocol; message 'newArchiveWithURL:error:';
    function newPipelineDataSetSerializerWithDescriptor(descriptor: MTL4PipelineDataSetSerializerDescriptor): MTL4PipelineDataSetSerializerProtocol; message 'newPipelineDataSetSerializerWithDescriptor:';
    function newBufferWithLength_options_placementSparsePageSize(length: NSUInteger; options: MTLResourceOptions; placementSparsePageSize: MTLSparsePageSize): MTLBufferProtocol; message 'newBufferWithLength:options:placementSparsePageSize:';
    function newCounterHeapWithDescriptor_error(descriptor: MTL4CounterHeapDescriptor; error: NSErrorPtr): MTL4CounterHeapProtocol; message 'newCounterHeapWithDescriptor:error:';
    function sizeOfCounterHeapEntry(type_: MTL4CounterHeapType): NSUInteger; message 'sizeOfCounterHeapEntry:';
    function queryTimestampFrequency: cuint64; message 'queryTimestampFrequency';
    function functionHandleWithBinaryFunction(function_: MTL4BinaryFunctionProtocol): MTLFunctionHandleProtocol; message 'functionHandleWithBinaryFunction:';
    function name: NSString; message 'name';
    function registryID: cuint64; message 'registryID';
    function architecture: MTLArchitecture; message 'architecture';
    function maxThreadsPerThreadgroup: MTLSize; message 'maxThreadsPerThreadgroup';
    function isLowPower: ObjCBOOL; message 'isLowPower';
    function isHeadless: ObjCBOOL; message 'isHeadless';
    function isRemovable: ObjCBOOL; message 'isRemovable';
    function hasUnifiedMemory: ObjCBOOL; message 'hasUnifiedMemory';
    function recommendedMaxWorkingSetSize: cuint64; message 'recommendedMaxWorkingSetSize';
    function location: MTLDeviceLocation; message 'location';
    function locationNumber: NSUInteger; message 'locationNumber';
    function maxTransferRate: cuint64; message 'maxTransferRate';
    function isDepth24Stencil8PixelFormatSupported: ObjCBOOL; message 'isDepth24Stencil8PixelFormatSupported';
    function readWriteTextureSupport: MTLReadWriteTextureTier; message 'readWriteTextureSupport';
    function argumentBuffersSupport: MTLArgumentBuffersTier; message 'argumentBuffersSupport';
    function areRasterOrderGroupsSupported: ObjCBOOL; message 'areRasterOrderGroupsSupported';
    function supports32BitFloatFiltering: ObjCBOOL; message 'supports32BitFloatFiltering';
    function supports32BitMSAA: ObjCBOOL; message 'supports32BitMSAA';
    function supportsQueryTextureLOD: ObjCBOOL; message 'supportsQueryTextureLOD';
    function supportsBCTextureCompression: ObjCBOOL; message 'supportsBCTextureCompression';
    function supportsPullModelInterpolation: ObjCBOOL; message 'supportsPullModelInterpolation';
    function areBarycentricCoordsSupported: ObjCBOOL; message 'areBarycentricCoordsSupported';
    function supportsShaderBarycentricCoordinates: ObjCBOOL; message 'supportsShaderBarycentricCoordinates';
    function currentAllocatedSize: NSUInteger; message 'currentAllocatedSize';
    function maxThreadgroupMemoryLength: NSUInteger; message 'maxThreadgroupMemoryLength';
    function maxArgumentBufferSamplerCount: NSUInteger; message 'maxArgumentBufferSamplerCount';
    function areProgrammableSamplePositionsSupported: ObjCBOOL; message 'areProgrammableSamplePositionsSupported';
    function peerGroupID: cuint64; message 'peerGroupID';
    function peerIndex: cuint32; message 'peerIndex';
    function peerCount: cuint32; message 'peerCount';
    function sparseTileSizeInBytes: NSUInteger; message 'sparseTileSizeInBytes';
    function maxBufferLength: NSUInteger; message 'maxBufferLength';
    function counterSets: NSArray; message 'counterSets';
    function supportsDynamicLibraries: ObjCBOOL; message 'supportsDynamicLibraries';
    function supportsRenderDynamicLibraries: ObjCBOOL; message 'supportsRenderDynamicLibraries';
    function supportsPlacementSparse: ObjCBOOL; message 'supportsPlacementSparse';
    function supportsRaytracing: ObjCBOOL; message 'supportsRaytracing';
    function supportsFunctionPointers: ObjCBOOL; message 'supportsFunctionPointers';
    function supportsFunctionPointersFromRender: ObjCBOOL; message 'supportsFunctionPointersFromRender';
    function supportsRaytracingFromRender: ObjCBOOL; message 'supportsRaytracingFromRender';
    function supportsPrimitiveMotionBlur: ObjCBOOL; message 'supportsPrimitiveMotionBlur';
    function shouldMaximizeConcurrentCompilation: ObjCBOOL; message 'shouldMaximizeConcurrentCompilation';
    procedure setShouldMaximizeConcurrentCompilation(newValue: ObjCBOOL); message 'setShouldMaximizeConcurrentCompilation:';
    function maximumConcurrentCompilationTaskCount: NSUInteger; message 'maximumConcurrentCompilationTaskCount';
  end;

  MTLCommandEncoderProtocol = objcprotocol external name 'MTLCommandEncoder' (NSObjectProtocol)
    procedure endEncoding; message 'endEncoding';
    procedure barrierAfterQueueStages_beforeStages(afterQueueStages: MTLStages; beforeStages: MTLStages); message 'barrierAfterQueueStages:beforeStages:';
    procedure insertDebugSignpost(string_: NSString); message 'insertDebugSignpost:';
    procedure pushDebugGroup(string_: NSString); message 'pushDebugGroup:';
    procedure popDebugGroup; message 'popDebugGroup';
    function device: MTLDeviceProtocol; message 'device';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
  end;

  MTLAllocationProtocol = objcprotocol external name 'MTLAllocation' (NSObjectProtocol)
    function allocatedSize: NSUInteger; message 'allocatedSize';
  end;

  MTLHeapProtocol = objcprotocol external name 'MTLHeap' (MTLAllocationProtocol)
    function maxAvailableSizeWithAlignment(alignment: NSUInteger): NSUInteger; message 'maxAvailableSizeWithAlignment:';
    function newBufferWithLength_options(length: NSUInteger; options: MTLResourceOptions): MTLBufferProtocol; message 'newBufferWithLength:options:';
    function newTextureWithDescriptor(descriptor: MTLTextureDescriptor): MTLTextureProtocol; message 'newTextureWithDescriptor:';
    function setPurgeableState(state: MTLPurgeableState): MTLPurgeableState; message 'setPurgeableState:';
    function newBufferWithLength_options_offset(length: NSUInteger; options: MTLResourceOptions; offset: NSUInteger): MTLBufferProtocol; message 'newBufferWithLength:options:offset:';
    function newTextureWithDescriptor_offset(descriptor: MTLTextureDescriptor; offset: NSUInteger): MTLTextureProtocol; message 'newTextureWithDescriptor:offset:';
    function newAccelerationStructureWithSize(size_: NSUInteger): MTLAccelerationStructureProtocol; message 'newAccelerationStructureWithSize:';
    function newAccelerationStructureWithDescriptor(descriptor: MTLAccelerationStructureDescriptor): MTLAccelerationStructureProtocol; message 'newAccelerationStructureWithDescriptor:';
    function newAccelerationStructureWithSize_offset(size_: NSUInteger; offset: NSUInteger): MTLAccelerationStructureProtocol; message 'newAccelerationStructureWithSize:offset:';
    function newAccelerationStructureWithDescriptor_offset(descriptor: MTLAccelerationStructureDescriptor; offset: NSUInteger): MTLAccelerationStructureProtocol; message 'newAccelerationStructureWithDescriptor:offset:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function device: MTLDeviceProtocol; message 'device';
    function storageMode: MTLStorageMode; message 'storageMode';
    function cpuCacheMode: MTLCPUCacheMode; message 'cpuCacheMode';
    function hazardTrackingMode: MTLHazardTrackingMode; message 'hazardTrackingMode';
    function resourceOptions: MTLResourceOptions; message 'resourceOptions';
    function size: NSUInteger; message 'size';
    function usedSize: NSUInteger; message 'usedSize';
    function currentAllocatedSize: NSUInteger; message 'currentAllocatedSize';
    function type_: MTLHeapType; message 'type';
  end;

  MTLResourceProtocol = objcprotocol external name 'MTLResource' (MTLAllocationProtocol)
    function setPurgeableState(state: MTLPurgeableState): MTLPurgeableState; message 'setPurgeableState:';
    procedure makeAliasable; message 'makeAliasable';
    function isAliasable: ObjCBOOL; message 'isAliasable';
    function setOwnerWithIdentity(task_id_token: cuint32): cint; message 'setOwnerWithIdentity:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function device: MTLDeviceProtocol; message 'device';
    function cpuCacheMode: MTLCPUCacheMode; message 'cpuCacheMode';
    function storageMode: MTLStorageMode; message 'storageMode';
    function hazardTrackingMode: MTLHazardTrackingMode; message 'hazardTrackingMode';
    function resourceOptions: MTLResourceOptions; message 'resourceOptions';
    function heap: MTLHeapProtocol; message 'heap';
    function heapOffset: NSUInteger; message 'heapOffset';
    function allocatedSize: NSUInteger; message 'allocatedSize';
  end;

  MTLBufferProtocol = objcprotocol external name 'MTLBuffer' (MTLResourceProtocol)
    function contents: pointer; message 'contents';
    procedure didModifyRange(range: NSRange); message 'didModifyRange:';
    function newTextureWithDescriptor_offset_bytesPerRow(descriptor: MTLTextureDescriptor; offset: NSUInteger; bytesPerRow: NSUInteger): MTLTextureProtocol; message 'newTextureWithDescriptor:offset:bytesPerRow:';
    function newTensorWithDescriptor_offset_error(descriptor: MTLTensorDescriptor; offset: NSUInteger; error: NSErrorPtr): MTLTensorProtocol; message 'newTensorWithDescriptor:offset:error:';
    procedure addDebugMarker_range(marker: NSString; range: NSRange); message 'addDebugMarker:range:';
    procedure removeAllDebugMarkers; message 'removeAllDebugMarkers';
    function newRemoteBufferViewForDevice(device_: MTLDeviceProtocol): MTLBufferProtocol; message 'newRemoteBufferViewForDevice:';
    function length: NSUInteger; message 'length';
    function remoteStorageBuffer: MTLBufferProtocol; message 'remoteStorageBuffer';
    function gpuAddress: MTLGPUAddress; message 'gpuAddress';
    function sparseBufferTier: MTLBufferSparseTier; message 'sparseBufferTier';
  end;

  MTLTensorAuxiliaryPlaneProtocol = objcprotocol external name 'MTLTensorAuxiliaryPlane' (NSObjectProtocol)
    function dataType: MTLTensorDataType; message 'dataType';
    function blockFactors: MTLTensorExtents; message 'blockFactors';
    function buffer: MTLBufferProtocol; message 'buffer';
    function bufferOffset: NSUInteger; message 'bufferOffset';
    function planeType: MTLTensorPlaneType; message 'planeType';
  end;

  MTLTensorProtocol = objcprotocol external name 'MTLTensor' (MTLResourceProtocol)
    procedure replaceSliceOrigin_sliceDimensions_withBytes_strides(sliceOrigin: MTLTensorExtents; sliceDimensions: MTLTensorExtents; bytes: pointer; strides_: MTLTensorExtents); message 'replaceSliceOrigin:sliceDimensions:withBytes:strides:';
    procedure getBytes_strides_fromSliceOrigin_sliceDimensions(bytes: pointer; strides_: MTLTensorExtents; sliceOrigin: MTLTensorExtents; sliceDimensions: MTLTensorExtents); message 'getBytes:strides:fromSliceOrigin:sliceDimensions:';
    procedure getBytes_strides_fromSliceOrigin_sliceDimensions_plane(bytes: pointer; strides_: MTLTensorExtents; sliceOrigin: MTLTensorExtents; sliceDimensions: MTLTensorExtents; plane: MTLTensorPlaneType); message 'getBytes:strides:fromSliceOrigin:sliceDimensions:plane:';
    procedure replaceSliceOrigin_sliceDimensions_plane_withBytes_strides(sliceOrigin: MTLTensorExtents; sliceDimensions: MTLTensorExtents; plane: MTLTensorPlaneType; bytes: pointer; strides_: MTLTensorExtents); message 'replaceSliceOrigin:sliceDimensions:plane:withBytes:strides:';
    function gpuResourceID: MTLResourceID; message 'gpuResourceID';
    function buffer: MTLBufferProtocol; message 'buffer';
    function bufferOffset: NSUInteger; message 'bufferOffset';
    function strides: MTLTensorExtents; message 'strides';
    function dimensions: MTLTensorExtents; message 'dimensions';
    function dataType: MTLTensorDataType; message 'dataType';
    function usage: MTLTensorUsage; message 'usage';
    function auxiliaryPlanes: NSArray; message 'auxiliaryPlanes';
  end;

  MTLTextureProtocol = objcprotocol external name 'MTLTexture' (MTLResourceProtocol)
    procedure getBytes_bytesPerRow_bytesPerImage_fromRegion_mipmapLevel_slice(pixelBytes: pointer; bytesPerRow: NSUInteger; bytesPerImage: NSUInteger; region: MTLRegion; level: NSUInteger; slice: NSUInteger); message 'getBytes:bytesPerRow:bytesPerImage:fromRegion:mipmapLevel:slice:';
    procedure replaceRegion_mipmapLevel_slice_withBytes_bytesPerRow_bytesPerImage(region: MTLRegion; level: NSUInteger; slice: NSUInteger; pixelBytes: pointer; bytesPerRow: NSUInteger; bytesPerImage: NSUInteger); message 'replaceRegion:mipmapLevel:slice:withBytes:bytesPerRow:bytesPerImage:';
    procedure getBytes_bytesPerRow_fromRegion_mipmapLevel(pixelBytes: pointer; bytesPerRow: NSUInteger; region: MTLRegion; level: NSUInteger); message 'getBytes:bytesPerRow:fromRegion:mipmapLevel:';
    procedure replaceRegion_mipmapLevel_withBytes_bytesPerRow(region: MTLRegion; level: NSUInteger; pixelBytes: pointer; bytesPerRow: NSUInteger); message 'replaceRegion:mipmapLevel:withBytes:bytesPerRow:';
    function newTextureViewWithPixelFormat(pixelFormat_: MTLPixelFormat): MTLTextureProtocol; message 'newTextureViewWithPixelFormat:';
    function newTextureViewWithPixelFormat_textureType_levels_slices(pixelFormat_: MTLPixelFormat; textureType_: MTLTextureType; levelRange: NSRange; sliceRange: NSRange): MTLTextureProtocol; message 'newTextureViewWithPixelFormat:textureType:levels:slices:';
    function newSharedTextureHandle: MTLSharedTextureHandle; message 'newSharedTextureHandle';
    function newTextureViewWithDescriptor(descriptor: MTLTextureViewDescriptor): MTLTextureProtocol; message 'newTextureViewWithDescriptor:';
    function newRemoteTextureViewForDevice(device_: MTLDeviceProtocol): MTLTextureProtocol; message 'newRemoteTextureViewForDevice:';
    function newTextureViewWithPixelFormat_textureType_levels_slices_swizzle(pixelFormat_: MTLPixelFormat; textureType_: MTLTextureType; levelRange: NSRange; sliceRange: NSRange; swizzle_: MTLTextureSwizzleChannels): MTLTextureProtocol; message 'newTextureViewWithPixelFormat:textureType:levels:slices:swizzle:';
    function rootResource: MTLResourceProtocol; message 'rootResource';
    function parentTexture: MTLTextureProtocol; message 'parentTexture';
    function parentRelativeLevel: NSUInteger; message 'parentRelativeLevel';
    function parentRelativeSlice: NSUInteger; message 'parentRelativeSlice';
    function buffer: MTLBufferProtocol; message 'buffer';
    function bufferOffset: NSUInteger; message 'bufferOffset';
    function bufferBytesPerRow: NSUInteger; message 'bufferBytesPerRow';
    function iosurface: IOSurfaceRef; message 'iosurface';
    function iosurfacePlane: NSUInteger; message 'iosurfacePlane';
    function textureType: MTLTextureType; message 'textureType';
    function pixelFormat: MTLPixelFormat; message 'pixelFormat';
    function width: NSUInteger; message 'width';
    function height: NSUInteger; message 'height';
    function depth: NSUInteger; message 'depth';
    function mipmapLevelCount: NSUInteger; message 'mipmapLevelCount';
    function sampleCount: NSUInteger; message 'sampleCount';
    function arrayLength: NSUInteger; message 'arrayLength';
    function usage: MTLTextureUsage; message 'usage';
    function isShareable: ObjCBOOL; message 'isShareable';
    function isFramebufferOnly: ObjCBOOL; message 'isFramebufferOnly';
    function firstMipmapInTail: NSUInteger; message 'firstMipmapInTail';
    function tailSizeInBytes: NSUInteger; message 'tailSizeInBytes';
    function isSparse: ObjCBOOL; message 'isSparse';
    function allowGPUOptimizedContents: ObjCBOOL; message 'allowGPUOptimizedContents';
    function compressionType: MTLTextureCompressionType; message 'compressionType';
    function gpuResourceID: MTLResourceID; message 'gpuResourceID';
    function remoteStorageTexture: MTLTextureProtocol; message 'remoteStorageTexture';
    function swizzle: MTLTextureSwizzleChannels; message 'swizzle';
    function sparseTextureTier: MTLTextureSparseTier; message 'sparseTextureTier';
    function minLOD: single; message 'minLOD';
  end;

  MTLBindingProtocol = objcprotocol external name 'MTLBinding' (NSObjectProtocol)
    function name: NSString; message 'name';
    function type_: MTLBindingType; message 'type';
    function access: MTLBindingAccess; message 'access';
    function index: NSUInteger; message 'index';
    function isUsed: ObjCBOOL; message 'isUsed';
    function isArgument: ObjCBOOL; message 'isArgument';
  end;

  MTLBufferBindingProtocol = objcprotocol external name 'MTLBufferBinding' (MTLBindingProtocol)
    function bufferAlignment: NSUInteger; message 'bufferAlignment';
    function bufferDataSize: NSUInteger; message 'bufferDataSize';
    function bufferDataType: MTLDataType; message 'bufferDataType';
    function bufferStructType: MTLStructType; message 'bufferStructType';
    function bufferPointerType: MTLPointerType; message 'bufferPointerType';
  end;

  MTLThreadgroupBindingProtocol = objcprotocol external name 'MTLThreadgroupBinding' (MTLBindingProtocol)
    function threadgroupMemoryAlignment: NSUInteger; message 'threadgroupMemoryAlignment';
    function threadgroupMemoryDataSize: NSUInteger; message 'threadgroupMemoryDataSize';
  end;

  MTLTextureBindingProtocol = objcprotocol external name 'MTLTextureBinding' (MTLBindingProtocol)
    function textureType: MTLTextureType; message 'textureType';
    function textureDataType: MTLDataType; message 'textureDataType';
    function isDepthTexture: ObjCBOOL; message 'isDepthTexture';
    function arrayLength: NSUInteger; message 'arrayLength';
  end;

  MTLObjectPayloadBindingProtocol = objcprotocol external name 'MTLObjectPayloadBinding' (MTLBindingProtocol)
    function objectPayloadAlignment: NSUInteger; message 'objectPayloadAlignment';
    function objectPayloadDataSize: NSUInteger; message 'objectPayloadDataSize';
  end;

  MTLTensorBindingProtocol = objcprotocol external name 'MTLTensorBinding' (MTLBindingProtocol)
    function tensorDataType: MTLTensorDataType; message 'tensorDataType';
    function indexType: MTLDataType; message 'indexType';
    function dimensions: MTLTensorExtents; message 'dimensions';
    function auxiliaryPlanes: NSArray; message 'auxiliaryPlanes';
  end;

  MTLBinaryArchiveProtocol = objcprotocol external name 'MTLBinaryArchive' (NSObjectProtocol)
    function addComputePipelineFunctionsWithDescriptor_error(descriptor: MTLComputePipelineDescriptor; error: NSErrorPtr): ObjCBOOL; message 'addComputePipelineFunctionsWithDescriptor:error:';
    function addRenderPipelineFunctionsWithDescriptor_error(descriptor: MTLRenderPipelineDescriptor; error: NSErrorPtr): ObjCBOOL; message 'addRenderPipelineFunctionsWithDescriptor:error:';
    function addTileRenderPipelineFunctionsWithDescriptor_error(descriptor: MTLTileRenderPipelineDescriptor; error: NSErrorPtr): ObjCBOOL; message 'addTileRenderPipelineFunctionsWithDescriptor:error:';
    function addMeshRenderPipelineFunctionsWithDescriptor_error(descriptor: MTLMeshRenderPipelineDescriptor; error: NSErrorPtr): ObjCBOOL; message 'addMeshRenderPipelineFunctionsWithDescriptor:error:';
    function addLibraryWithDescriptor_error(descriptor: MTLStitchedLibraryDescriptor; error: NSErrorPtr): ObjCBOOL; message 'addLibraryWithDescriptor:error:';
    function serializeToURL_error(url: NSURL; error: NSErrorPtr): ObjCBOOL; message 'serializeToURL:error:';
    function addFunctionWithDescriptor_library_error(descriptor: MTLFunctionDescriptor; library_: MTLLibraryProtocol; error: NSErrorPtr): ObjCBOOL; message 'addFunctionWithDescriptor:library:error:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function device: MTLDeviceProtocol; message 'device';
  end;

  MTLFunctionProtocol = objcprotocol external name 'MTLFunction' (NSObjectProtocol)
    function newArgumentEncoderWithBufferIndex(bufferIndex: NSUInteger): MTLArgumentEncoderProtocol; message 'newArgumentEncoderWithBufferIndex:';
    function newArgumentEncoderWithBufferIndex_reflection(bufferIndex: NSUInteger; reflection: MTLAutoreleasedArgumentPtr): MTLArgumentEncoderProtocol; message 'newArgumentEncoderWithBufferIndex:reflection:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function device: MTLDeviceProtocol; message 'device';
    function functionType: MTLFunctionType; message 'functionType';
    function patchType: MTLPatchType; message 'patchType';
    function patchControlPointCount: NSInteger; message 'patchControlPointCount';
    function vertexAttributes: NSArray; message 'vertexAttributes';
    function stageInputAttributes: NSArray; message 'stageInputAttributes';
    function name: NSString; message 'name';
    function functionConstantsDictionary: NSDictionary; message 'functionConstantsDictionary';
    function options: MTLFunctionOptions; message 'options';
  end;

  MTLLibraryProtocol = objcprotocol external name 'MTLLibrary' (NSObjectProtocol)
    function newFunctionWithName(functionName: NSString): MTLFunctionProtocol; message 'newFunctionWithName:';
    function newFunctionWithName_constantValues_error(name: NSString; constantValues: MTLFunctionConstantValues; error: NSErrorPtr): MTLFunctionProtocol; message 'newFunctionWithName:constantValues:error:';
    procedure newFunctionWithName_constantValues_completionHandler(name: NSString; constantValues: MTLFunctionConstantValues; completionHandler: MTLLibrary_newFunctionWithName_constantValues_completionHandler_Block); message 'newFunctionWithName:constantValues:completionHandler:';
    function reflectionForFunctionWithName(functionName: NSString): MTLFunctionReflection; message 'reflectionForFunctionWithName:';
    procedure newFunctionWithDescriptor_completionHandler(descriptor: MTLFunctionDescriptor; completionHandler: MTLLibrary_newFunctionWithDescriptor_completionHandler_Block); message 'newFunctionWithDescriptor:completionHandler:';
    function newFunctionWithDescriptor_error(descriptor: MTLFunctionDescriptor; error: NSErrorPtr): MTLFunctionProtocol; message 'newFunctionWithDescriptor:error:';
    procedure newIntersectionFunctionWithDescriptor_completionHandler(descriptor: MTLIntersectionFunctionDescriptor; completionHandler: MTLLibrary_newIntersectionFunctionWithDescriptor_completionHandler_Block); message 'newIntersectionFunctionWithDescriptor:completionHandler:';
    function newIntersectionFunctionWithDescriptor_error(descriptor: MTLIntersectionFunctionDescriptor; error: NSErrorPtr): MTLFunctionProtocol; message 'newIntersectionFunctionWithDescriptor:error:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function device: MTLDeviceProtocol; message 'device';
    function functionNames: NSArray; message 'functionNames';
    function type_: MTLLibraryType; message 'type';
    function installName: NSString; message 'installName';
  end;

  MTLDynamicLibraryProtocol = objcprotocol external name 'MTLDynamicLibrary' (NSObjectProtocol)
    function serializeToURL_error(url: NSURL; error: NSErrorPtr): ObjCBOOL; message 'serializeToURL:error:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function device: MTLDeviceProtocol; message 'device';
    function installName: NSString; message 'installName';
  end;

  MTLRenderPipelineStateProtocol = objcprotocol external name 'MTLRenderPipelineState' (MTLAllocationProtocol, NSObjectProtocol)
    function functionHandleWithName_stage(name: NSString; stage: MTLRenderStages): MTLFunctionHandleProtocol; message 'functionHandleWithName:stage:';
    function functionHandleWithBinaryFunction_stage(function_: MTL4BinaryFunctionProtocol; stage: MTLRenderStages): MTLFunctionHandleProtocol; message 'functionHandleWithBinaryFunction:stage:';
    function newRenderPipelineStateWithBinaryFunctions_error(binaryFunctionsDescriptor: MTL4RenderPipelineBinaryFunctionsDescriptor; error: NSErrorPtr): MTLRenderPipelineStateProtocol; message 'newRenderPipelineStateWithBinaryFunctions:error:';
    function newRenderPipelineDescriptorForSpecialization: MTL4PipelineDescriptor; message 'newRenderPipelineDescriptorForSpecialization';
    function imageblockMemoryLengthForDimensions(imageblockDimensions: MTLSize): NSUInteger; message 'imageblockMemoryLengthForDimensions:';
    function functionHandleWithFunction_stage(function_: MTLFunctionProtocol; stage: MTLRenderStages): MTLFunctionHandleProtocol; message 'functionHandleWithFunction:stage:';
    function newVisibleFunctionTableWithDescriptor_stage(descriptor: MTLVisibleFunctionTableDescriptor; stage: MTLRenderStages): MTLVisibleFunctionTableProtocol; message 'newVisibleFunctionTableWithDescriptor:stage:';
    function newIntersectionFunctionTableWithDescriptor_stage(descriptor: MTLIntersectionFunctionTableDescriptor; stage: MTLRenderStages): MTLIntersectionFunctionTableProtocol; message 'newIntersectionFunctionTableWithDescriptor:stage:';
    function newRenderPipelineStateWithAdditionalBinaryFunctions_error(additionalBinaryFunctions: MTLRenderPipelineFunctionsDescriptor; error: NSErrorPtr): MTLRenderPipelineStateProtocol; message 'newRenderPipelineStateWithAdditionalBinaryFunctions:error:';
    function label_: NSString; message 'label';
    function device: MTLDeviceProtocol; message 'device';
    function reflection: MTLRenderPipelineReflection; message 'reflection';
    function maxTotalThreadsPerThreadgroup: NSUInteger; message 'maxTotalThreadsPerThreadgroup';
    function threadgroupSizeMatchesTileSize: ObjCBOOL; message 'threadgroupSizeMatchesTileSize';
    function imageblockSampleLength: NSUInteger; message 'imageblockSampleLength';
    function supportIndirectCommandBuffers: ObjCBOOL; message 'supportIndirectCommandBuffers';
    function maxTotalThreadsPerObjectThreadgroup: NSUInteger; message 'maxTotalThreadsPerObjectThreadgroup';
    function maxTotalThreadsPerMeshThreadgroup: NSUInteger; message 'maxTotalThreadsPerMeshThreadgroup';
    function objectThreadExecutionWidth: NSUInteger; message 'objectThreadExecutionWidth';
    function meshThreadExecutionWidth: NSUInteger; message 'meshThreadExecutionWidth';
    function maxTotalThreadgroupsPerMeshGrid: NSUInteger; message 'maxTotalThreadgroupsPerMeshGrid';
    function gpuResourceID: MTLResourceID; message 'gpuResourceID';
    function shaderValidation: MTLShaderValidation; message 'shaderValidation';
    function requiredThreadsPerTileThreadgroup: MTLSize; message 'requiredThreadsPerTileThreadgroup';
    function requiredThreadsPerObjectThreadgroup: MTLSize; message 'requiredThreadsPerObjectThreadgroup';
    function requiredThreadsPerMeshThreadgroup: MTLSize; message 'requiredThreadsPerMeshThreadgroup';
  end;

  MTLComputePipelineStateProtocol = objcprotocol external name 'MTLComputePipelineState' (MTLAllocationProtocol, NSObjectProtocol)
    function functionHandleWithName(name: NSString): MTLFunctionHandleProtocol; message 'functionHandleWithName:';
    function functionHandleWithBinaryFunction(function_: MTL4BinaryFunctionProtocol): MTLFunctionHandleProtocol; message 'functionHandleWithBinaryFunction:';
    function newComputePipelineStateWithBinaryFunctions_error(additionalBinaryFunctions: NSArray; error: NSErrorPtr): MTLComputePipelineStateProtocol; message 'newComputePipelineStateWithBinaryFunctions:error:';
    function imageblockMemoryLengthForDimensions(imageblockDimensions: MTLSize): NSUInteger; message 'imageblockMemoryLengthForDimensions:';
    function functionHandleWithFunction(function_: MTLFunctionProtocol): MTLFunctionHandleProtocol; message 'functionHandleWithFunction:';
    function newComputePipelineStateWithAdditionalBinaryFunctions_error(functions: NSArray; error: NSErrorPtr): MTLComputePipelineStateProtocol; message 'newComputePipelineStateWithAdditionalBinaryFunctions:error:';
    function newVisibleFunctionTableWithDescriptor(descriptor: MTLVisibleFunctionTableDescriptor): MTLVisibleFunctionTableProtocol; message 'newVisibleFunctionTableWithDescriptor:';
    function newIntersectionFunctionTableWithDescriptor(descriptor: MTLIntersectionFunctionTableDescriptor): MTLIntersectionFunctionTableProtocol; message 'newIntersectionFunctionTableWithDescriptor:';
    function recommendedPersistentThreadgroupsPerGridForThreadsPerThreadgroup(threadsPerThreadgroup: MTLSize): NSUInteger; message 'recommendedPersistentThreadgroupsPerGridForThreadsPerThreadgroup:';
    function label_: NSString; message 'label';
    function reflection: MTLComputePipelineReflection; message 'reflection';
    function device: MTLDeviceProtocol; message 'device';
    function maxTotalThreadsPerThreadgroup: NSUInteger; message 'maxTotalThreadsPerThreadgroup';
    function threadExecutionWidth: NSUInteger; message 'threadExecutionWidth';
    function staticThreadgroupMemoryLength: NSUInteger; message 'staticThreadgroupMemoryLength';
    function supportIndirectCommandBuffers: ObjCBOOL; message 'supportIndirectCommandBuffers';
    function gpuResourceID: MTLResourceID; message 'gpuResourceID';
    function shaderValidation: MTLShaderValidation; message 'shaderValidation';
    function requiredThreadsPerThreadgroup: MTLSize; message 'requiredThreadsPerThreadgroup';
    function forwardProgressUsage: MTLForwardProgressUsage; message 'forwardProgressUsage';
  end;

  MTLArgumentEncoderProtocol = objcprotocol external name 'MTLArgumentEncoder' (NSObjectProtocol)
    procedure setArgumentBuffer_offset(argumentBuffer: MTLBufferProtocol; offset: NSUInteger); message 'setArgumentBuffer:offset:';
    procedure setArgumentBuffer_startOffset_arrayElement(argumentBuffer: MTLBufferProtocol; startOffset: NSUInteger; arrayElement: NSUInteger); message 'setArgumentBuffer:startOffset:arrayElement:';
    procedure setBuffer_offset_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; index: NSUInteger); message 'setBuffer:offset:atIndex:';
    procedure setBuffers_offsets_withRange(buffers: MTLBufferProtocolPtr; offsets: NSUIntegerPtr; range: NSRange); message 'setBuffers:offsets:withRange:';
    procedure setTexture_atIndex(texture: MTLTextureProtocol; index: NSUInteger); message 'setTexture:atIndex:';
    procedure setTextures_withRange(textures: MTLTextureProtocolPtr; range: NSRange); message 'setTextures:withRange:';
    procedure setSamplerState_atIndex(sampler: MTLSamplerStateProtocol; index: NSUInteger); message 'setSamplerState:atIndex:';
    procedure setSamplerStates_withRange(samplers: MTLSamplerStateProtocolPtr; range: NSRange); message 'setSamplerStates:withRange:';
    function constantDataAtIndex(index: NSUInteger): pointer; message 'constantDataAtIndex:';
    procedure setRenderPipelineState_atIndex(pipeline: MTLRenderPipelineStateProtocol; index: NSUInteger); message 'setRenderPipelineState:atIndex:';
    procedure setRenderPipelineStates_withRange(pipelines: MTLRenderPipelineStateProtocolPtr; range: NSRange); message 'setRenderPipelineStates:withRange:';
    procedure setComputePipelineState_atIndex(pipeline: MTLComputePipelineStateProtocol; index: NSUInteger); message 'setComputePipelineState:atIndex:';
    procedure setComputePipelineStates_withRange(pipelines: MTLComputePipelineStateProtocolPtr; range: NSRange); message 'setComputePipelineStates:withRange:';
    procedure setIndirectCommandBuffer_atIndex(indirectCommandBuffer: MTLIndirectCommandBufferProtocol; index: NSUInteger); message 'setIndirectCommandBuffer:atIndex:';
    procedure setIndirectCommandBuffers_withRange(buffers: MTLIndirectCommandBufferProtocolPtr; range: NSRange); message 'setIndirectCommandBuffers:withRange:';
    procedure setAccelerationStructure_atIndex(accelerationStructure: MTLAccelerationStructureProtocol; index: NSUInteger); message 'setAccelerationStructure:atIndex:';
    function newArgumentEncoderForBufferAtIndex(index: NSUInteger): MTLArgumentEncoderProtocol; message 'newArgumentEncoderForBufferAtIndex:';
    procedure setVisibleFunctionTable_atIndex(visibleFunctionTable: MTLVisibleFunctionTableProtocol; index: NSUInteger); message 'setVisibleFunctionTable:atIndex:';
    procedure setVisibleFunctionTables_withRange(visibleFunctionTables: MTLVisibleFunctionTableProtocolPtr; range: NSRange); message 'setVisibleFunctionTables:withRange:';
    procedure setIntersectionFunctionTable_atIndex(intersectionFunctionTable: MTLIntersectionFunctionTableProtocol; index: NSUInteger); message 'setIntersectionFunctionTable:atIndex:';
    procedure setIntersectionFunctionTables_withRange(intersectionFunctionTables: MTLIntersectionFunctionTableProtocolPtr; range: NSRange); message 'setIntersectionFunctionTables:withRange:';
    procedure setDepthStencilState_atIndex(depthStencilState: MTLDepthStencilStateProtocol; index: NSUInteger); message 'setDepthStencilState:atIndex:';
    procedure setDepthStencilStates_withRange(depthStencilStates: MTLDepthStencilStateProtocolPtr; range: NSRange); message 'setDepthStencilStates:withRange:';
    function device: MTLDeviceProtocol; message 'device';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function encodedLength: NSUInteger; message 'encodedLength';
    function alignment: NSUInteger; message 'alignment';
  end;

  MTLCounterProtocol = objcprotocol external name 'MTLCounter' (NSObjectProtocol)
    function name: NSString; message 'name';
  end;

  MTLCounterSetProtocol = objcprotocol external name 'MTLCounterSet' (NSObjectProtocol)
    function name: NSString; message 'name';
    function counters: NSArray; message 'counters';
  end;

  MTLCounterSampleBufferProtocol = objcprotocol external name 'MTLCounterSampleBuffer' (NSObjectProtocol)
    function resolveCounterRange(range: NSRange): NSData; message 'resolveCounterRange:';
    function device: MTLDeviceProtocol; message 'device';
    function label_: NSString; message 'label';
    function sampleCount: NSUInteger; message 'sampleCount';
  end;

  MTL4CompilerProtocol = objcprotocol external name 'MTL4Compiler' (NSObjectProtocol)
    function newLibraryWithDescriptor_error(descriptor: MTL4LibraryDescriptor; error: NSErrorPtr): MTLLibraryProtocol; message 'newLibraryWithDescriptor:error:';
    function newDynamicLibrary_error(library_: MTLLibraryProtocol; error: NSErrorPtr): MTLDynamicLibraryProtocol; message 'newDynamicLibrary:error:';
    function newDynamicLibraryWithURL_error(url: NSURL; error: NSErrorPtr): MTLDynamicLibraryProtocol; message 'newDynamicLibraryWithURL:error:';
    function newComputePipelineStateWithDescriptor_compilerTaskOptions_error(descriptor: MTL4ComputePipelineDescriptor; compilerTaskOptions: MTL4CompilerTaskOptions; error: NSErrorPtr): MTLComputePipelineStateProtocol; message 'newComputePipelineStateWithDescriptor:compilerTaskOptions:error:';
    function newComputePipelineStateWithDescriptor_dynamicLinkingDescriptor_compilerTaskOptions_error(descriptor: MTL4ComputePipelineDescriptor; dynamicLinkingDescriptor: MTL4PipelineStageDynamicLinkingDescriptor; compilerTaskOptions: MTL4CompilerTaskOptions; error: NSErrorPtr): MTLComputePipelineStateProtocol; message 'newComputePipelineStateWithDescriptor:dynamicLinkingDescriptor:compilerTaskOptions:error:';
    function newRenderPipelineStateWithDescriptor_compilerTaskOptions_error(descriptor: MTL4PipelineDescriptor; compilerTaskOptions: MTL4CompilerTaskOptions; error: NSErrorPtr): MTLRenderPipelineStateProtocol; message 'newRenderPipelineStateWithDescriptor:compilerTaskOptions:error:';
    function newRenderPipelineStateWithDescriptor_dynamicLinkingDescriptor_compilerTaskOptions_error(descriptor: MTL4PipelineDescriptor; dynamicLinkingDescriptor: MTL4RenderPipelineDynamicLinkingDescriptor; compilerTaskOptions: MTL4CompilerTaskOptions; error: NSErrorPtr): MTLRenderPipelineStateProtocol; message 'newRenderPipelineStateWithDescriptor:dynamicLinkingDescriptor:compilerTaskOptions:error:';
    function newRenderPipelineStateBySpecializationWithDescriptor_pipeline_error(descriptor: MTL4PipelineDescriptor; pipeline: MTLRenderPipelineStateProtocol; error: NSErrorPtr): MTLRenderPipelineStateProtocol; message 'newRenderPipelineStateBySpecializationWithDescriptor:pipeline:error:';
    function newBinaryFunctionWithDescriptor_compilerTaskOptions_error(descriptor: MTL4BinaryFunctionDescriptor; compilerTaskOptions: MTL4CompilerTaskOptions; error: NSErrorPtr): MTL4BinaryFunctionProtocol; message 'newBinaryFunctionWithDescriptor:compilerTaskOptions:error:';
    function newLibraryWithDescriptor_completionHandler(descriptor: MTL4LibraryDescriptor; completionHandler: MTLNewLibraryCompletionHandler): MTL4CompilerTaskProtocol; message 'newLibraryWithDescriptor:completionHandler:';
    function newDynamicLibrary_completionHandler(library_: MTLLibraryProtocol; completionHandler: MTLNewDynamicLibraryCompletionHandler): MTL4CompilerTaskProtocol; message 'newDynamicLibrary:completionHandler:';
    function newDynamicLibraryWithURL_completionHandler(url: NSURL; completionHandler: MTLNewDynamicLibraryCompletionHandler): MTL4CompilerTaskProtocol; message 'newDynamicLibraryWithURL:completionHandler:';
    function newComputePipelineStateWithDescriptor_compilerTaskOptions_completionHandler(descriptor: MTL4ComputePipelineDescriptor; compilerTaskOptions: MTL4CompilerTaskOptions; completionHandler: MTLNewComputePipelineStateCompletionHandler): MTL4CompilerTaskProtocol; message 'newComputePipelineStateWithDescriptor:compilerTaskOptions:completionHandler:';
    function newComputePipelineStateWithDescriptor_dynamicLinkingDescriptor_compilerTaskOptions_completionHandler(descriptor: MTL4ComputePipelineDescriptor; dynamicLinkingDescriptor: MTL4PipelineStageDynamicLinkingDescriptor; compilerTaskOptions: MTL4CompilerTaskOptions; completionHandler: MTLNewComputePipelineStateCompletionHandler): MTL4CompilerTaskProtocol; message 'newComputePipelineStateWithDescriptor:dynamicLinkingDescriptor:compilerTaskOptions:completionHandler:';
    function newRenderPipelineStateWithDescriptor_compilerTaskOptions_completionHandler(descriptor: MTL4PipelineDescriptor; compilerTaskOptions: MTL4CompilerTaskOptions; completionHandler: MTLNewRenderPipelineStateCompletionHandler): MTL4CompilerTaskProtocol; message 'newRenderPipelineStateWithDescriptor:compilerTaskOptions:completionHandler:';
    function newRenderPipelineStateWithDescriptor_dynamicLinkingDescriptor_compilerTaskOptions_completionHandler(descriptor: MTL4PipelineDescriptor; dynamicLinkingDescriptor: MTL4RenderPipelineDynamicLinkingDescriptor; compilerTaskOptions: MTL4CompilerTaskOptions; completionHandler: MTLNewRenderPipelineStateCompletionHandler): MTL4CompilerTaskProtocol; message 'newRenderPipelineStateWithDescriptor:dynamicLinkingDescriptor:compilerTaskOptions:completionHandler:';
    function newRenderPipelineStateBySpecializationWithDescriptor_pipeline_completionHandler(descriptor: MTL4PipelineDescriptor; pipeline: MTLRenderPipelineStateProtocol; completionHandler: MTLNewRenderPipelineStateCompletionHandler): MTL4CompilerTaskProtocol; message 'newRenderPipelineStateBySpecializationWithDescriptor:pipeline:completionHandler:';
    function newBinaryFunctionWithDescriptor_compilerTaskOptions_completionHandler(descriptor: MTL4BinaryFunctionDescriptor; compilerTaskOptions: MTL4CompilerTaskOptions; completionHandler: MTL4NewBinaryFunctionCompletionHandler): MTL4CompilerTaskProtocol; message 'newBinaryFunctionWithDescriptor:compilerTaskOptions:completionHandler:';
    function newMachineLearningPipelineStateWithDescriptor_error(descriptor: MTL4MachineLearningPipelineDescriptor; error: NSErrorPtr): MTL4MachineLearningPipelineStateProtocol; message 'newMachineLearningPipelineStateWithDescriptor:error:';
    function newMachineLearningPipelineStateWithDescriptor_completionHandler(descriptor: MTL4MachineLearningPipelineDescriptor; completionHandler: MTL4NewMachineLearningPipelineStateCompletionHandler): MTL4CompilerTaskProtocol; message 'newMachineLearningPipelineStateWithDescriptor:completionHandler:';
    function device: MTLDeviceProtocol; message 'device';
    function label_: NSString; message 'label';
    function pipelineDataSetSerializer: MTL4PipelineDataSetSerializerProtocol; message 'pipelineDataSetSerializer';
  end;

  MTL4CompilerTaskProtocol = objcprotocol external name 'MTL4CompilerTask' (NSObjectProtocol)
    procedure waitUntilCompleted; message 'waitUntilCompleted';
    function compiler: MTL4CompilerProtocol; message 'compiler';
    function status: MTL4CompilerTaskStatus; message 'status';
  end;

  MTL4BinaryFunctionProtocol = objcprotocol external name 'MTL4BinaryFunction' (NSObjectProtocol)
    function name: NSString; message 'name';
    function functionType: MTLFunctionType; message 'functionType';
  end;

  MTL4MachineLearningPipelineStateProtocol = objcprotocol external name 'MTL4MachineLearningPipelineState' (MTLAllocationProtocol, NSObjectProtocol)
    function label_: NSString; message 'label';
    function device: MTLDeviceProtocol; message 'device';
    function reflection: MTL4MachineLearningPipelineReflection; message 'reflection';
    function intermediatesHeapSize: NSUInteger; message 'intermediatesHeapSize';
  end;

  MTL4ArchiveProtocol = objcprotocol external name 'MTL4Archive' (NSObjectProtocol)
    function newComputePipelineStateWithDescriptor_error(descriptor: MTL4ComputePipelineDescriptor; error: NSErrorPtr): MTLComputePipelineStateProtocol; message 'newComputePipelineStateWithDescriptor:error:';
    function newComputePipelineStateWithDescriptor_dynamicLinkingDescriptor_error(descriptor: MTL4ComputePipelineDescriptor; dynamicLinkingDescriptor: MTL4PipelineStageDynamicLinkingDescriptor; error: NSErrorPtr): MTLComputePipelineStateProtocol; message 'newComputePipelineStateWithDescriptor:dynamicLinkingDescriptor:error:';
    function newRenderPipelineStateWithDescriptor_error(descriptor: MTL4PipelineDescriptor; error: NSErrorPtr): MTLRenderPipelineStateProtocol; message 'newRenderPipelineStateWithDescriptor:error:';
    function newRenderPipelineStateWithDescriptor_dynamicLinkingDescriptor_error(descriptor: MTL4PipelineDescriptor; dynamicLinkingDescriptor: MTL4RenderPipelineDynamicLinkingDescriptor; error: NSErrorPtr): MTLRenderPipelineStateProtocol; message 'newRenderPipelineStateWithDescriptor:dynamicLinkingDescriptor:error:';
    function newBinaryFunctionWithDescriptor_error(descriptor: MTL4BinaryFunctionDescriptor; error: NSErrorPtr): MTL4BinaryFunctionProtocol; message 'newBinaryFunctionWithDescriptor:error:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
  end;

  MTL4PipelineDataSetSerializerProtocol = objcprotocol external name 'MTL4PipelineDataSetSerializer' (NSObjectProtocol)
    function serializeAsArchiveAndFlushToURL_error(url: NSURL; error: NSErrorPtr): ObjCBOOL; message 'serializeAsArchiveAndFlushToURL:error:';
    function serializeAsPipelinesScriptWithError(error: NSErrorPtr): NSData; message 'serializeAsPipelinesScriptWithError:';
  end;

  MTL4CounterHeapProtocol = objcprotocol external name 'MTL4CounterHeap' (NSObjectProtocol)
    function resolveCounterRange(range: NSRange): NSData; message 'resolveCounterRange:';
    procedure invalidateCounterRange(range: NSRange); message 'invalidateCounterRange:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function count: NSUInteger; message 'count';
    function type_: MTL4CounterHeapType; message 'type';
  end;

  MTLCommandQueueProtocol = objcprotocol external name 'MTLCommandQueue' (NSObjectProtocol)
    function commandBuffer: MTLCommandBufferProtocol; message 'commandBuffer';
    function commandBufferWithDescriptor(descriptor: MTLCommandBufferDescriptor): MTLCommandBufferProtocol; message 'commandBufferWithDescriptor:';
    function commandBufferWithUnretainedReferences: MTLCommandBufferProtocol; message 'commandBufferWithUnretainedReferences';
    procedure insertDebugCaptureBoundary; message 'insertDebugCaptureBoundary';
    procedure addResidencySet(residencySet: MTLResidencySetProtocol); message 'addResidencySet:';
    procedure addResidencySets_count(residencySets: MTLResidencySetProtocolPtr; count: NSUInteger); message 'addResidencySets:count:';
    procedure removeResidencySet(residencySet: MTLResidencySetProtocol); message 'removeResidencySet:';
    procedure removeResidencySets_count(residencySets: MTLResidencySetProtocolPtr; count: NSUInteger); message 'removeResidencySets:count:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function device: MTLDeviceProtocol; message 'device';
  end;

  MTLDepthStencilStateProtocol = objcprotocol external name 'MTLDepthStencilState' (NSObjectProtocol)
    function label_: NSString; message 'label';
    function device: MTLDeviceProtocol; message 'device';
    function gpuResourceID: MTLResourceID; message 'gpuResourceID';
  end;

  MTLSamplerStateProtocol = objcprotocol external name 'MTLSamplerState' (NSObjectProtocol)
    function label_: NSString; message 'label';
    function device: MTLDeviceProtocol; message 'device';
    function gpuResourceID: MTLResourceID; message 'gpuResourceID';
  end;

  MTLFenceProtocol = objcprotocol external name 'MTLFence' (NSObjectProtocol)
    function device: MTLDeviceProtocol; message 'device';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
  end;

  MTLRasterizationRateMapProtocol = objcprotocol external name 'MTLRasterizationRateMap' (NSObjectProtocol)
    procedure copyParameterDataToBuffer_offset(buffer: MTLBufferProtocol; offset: NSUInteger); message 'copyParameterDataToBuffer:offset:';
    function physicalSizeForLayer(layerIndex: NSUInteger): MTLSize; message 'physicalSizeForLayer:';
    function mapScreenToPhysicalCoordinates_forLayer(screenCoordinates: MTLCoordinate2D; layerIndex: NSUInteger): MTLCoordinate2D; message 'mapScreenToPhysicalCoordinates:forLayer:';
    function mapPhysicalToScreenCoordinates_forLayer(physicalCoordinates: MTLCoordinate2D; layerIndex: NSUInteger): MTLCoordinate2D; message 'mapPhysicalToScreenCoordinates:forLayer:';
    function device: MTLDeviceProtocol; message 'device';
    function label_: NSString; message 'label';
    function screenSize: MTLSize; message 'screenSize';
    function physicalGranularity: MTLSize; message 'physicalGranularity';
    function layerCount: NSUInteger; message 'layerCount';
    function parameterBufferSizeAndAlign: MTLSizeAndAlign; message 'parameterBufferSizeAndAlign';
  end;

  MTLIndirectRenderCommandEncoderProtocol = objcprotocol external name 'MTLIndirectRenderCommandEncoder'
  end;

  MTLIndirectComputeCommandEncoderProtocol = objcprotocol external name 'MTLIndirectComputeCommandEncoder'
  end;

  MTLIndirectCommandBufferProtocol = objcprotocol external name 'MTLIndirectCommandBuffer' (MTLResourceProtocol)
    procedure resetWithRange(range: NSRange); message 'resetWithRange:';
    function indirectRenderCommandAtIndex(commandIndex: NSUInteger): MTLIndirectRenderCommandProtocol; message 'indirectRenderCommandAtIndex:';
    function indirectComputeCommandAtIndex(commandIndex: NSUInteger): MTLIndirectComputeCommandProtocol; message 'indirectComputeCommandAtIndex:';
    function size: NSUInteger; message 'size';
    function gpuResourceID: MTLResourceID; message 'gpuResourceID';
  end;

  MTLEventProtocol = objcprotocol external name 'MTLEvent' (NSObjectProtocol)
    function device: MTLDeviceProtocol; message 'device';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
  end;

  MTLSharedEventProtocol = objcprotocol external name 'MTLSharedEvent' (MTLEventProtocol)
    procedure notifyListener_atValue_block(listener: MTLSharedEventListener; value: cuint64; block: MTLSharedEventNotificationBlock); message 'notifyListener:atValue:block:';
    function newSharedEventHandle: MTLSharedEventHandle; message 'newSharedEventHandle';
    function waitUntilSignaledValue_timeoutMS(value: cuint64; milliseconds: cuint64): ObjCBOOL; message 'waitUntilSignaledValue:timeoutMS:';
    function signaledValue: cuint64; message 'signaledValue';
    procedure setSignaledValue(newValue: cuint64); message 'setSignaledValue:';
  end;

  MTLAccelerationStructureProtocol = objcprotocol external name 'MTLAccelerationStructure' (MTLResourceProtocol)
    function size: NSUInteger; message 'size';
    function gpuResourceID: MTLResourceID; message 'gpuResourceID';
  end;

  MTLFunctionHandleProtocol = objcprotocol external name 'MTLFunctionHandle' (NSObjectProtocol)
    function functionType: MTLFunctionType; message 'functionType';
    function name: NSString; message 'name';
    function device: MTLDeviceProtocol; message 'device';
    function gpuResourceID: MTLResourceID; message 'gpuResourceID';
  end;

  MTLVisibleFunctionTableProtocol = objcprotocol external name 'MTLVisibleFunctionTable' (MTLResourceProtocol)
    procedure setFunction_atIndex(function_: MTLFunctionHandleProtocol; index: NSUInteger); message 'setFunction:atIndex:';
    procedure setFunctions_withRange(functions: MTLFunctionHandleProtocolPtr; range: NSRange); message 'setFunctions:withRange:';
    function gpuResourceID: MTLResourceID; message 'gpuResourceID';
  end;

  MTLIntersectionFunctionTableProtocol = objcprotocol external name 'MTLIntersectionFunctionTable' (MTLResourceProtocol)
    procedure setBuffer_offset_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; index: NSUInteger); message 'setBuffer:offset:atIndex:';
    procedure setBuffers_offsets_withRange(buffers: MTLBufferProtocolPtr; offsets: NSUIntegerPtr; range: NSRange); message 'setBuffers:offsets:withRange:';
    procedure setFunction_atIndex(function_: MTLFunctionHandleProtocol; index: NSUInteger); message 'setFunction:atIndex:';
    procedure setFunctions_withRange(functions: MTLFunctionHandleProtocolPtr; range: NSRange); message 'setFunctions:withRange:';
    procedure setOpaqueTriangleIntersectionFunctionWithSignature_atIndex(signature: MTLIntersectionFunctionSignature; index: NSUInteger); message 'setOpaqueTriangleIntersectionFunctionWithSignature:atIndex:';
    procedure setOpaqueTriangleIntersectionFunctionWithSignature_withRange(signature: MTLIntersectionFunctionSignature; range: NSRange); message 'setOpaqueTriangleIntersectionFunctionWithSignature:withRange:';
    procedure setOpaqueCurveIntersectionFunctionWithSignature_atIndex(signature: MTLIntersectionFunctionSignature; index: NSUInteger); message 'setOpaqueCurveIntersectionFunctionWithSignature:atIndex:';
    procedure setOpaqueCurveIntersectionFunctionWithSignature_withRange(signature: MTLIntersectionFunctionSignature; range: NSRange); message 'setOpaqueCurveIntersectionFunctionWithSignature:withRange:';
    procedure setVisibleFunctionTable_atBufferIndex(functionTable: MTLVisibleFunctionTableProtocol; bufferIndex: NSUInteger); message 'setVisibleFunctionTable:atBufferIndex:';
    procedure setVisibleFunctionTables_withBufferRange(functionTables: MTLVisibleFunctionTableProtocolPtr; bufferRange: NSRange); message 'setVisibleFunctionTables:withBufferRange:';
    function gpuResourceID: MTLResourceID; message 'gpuResourceID';
  end;

  MTLLogStateProtocol = objcprotocol external name 'MTLLogState' (NSObjectProtocol)
    procedure addLogHandler(block: MTLLogState_addLogHandler_Block); message 'addLogHandler:';
  end;

  MTLResidencySetProtocol = objcprotocol external name 'MTLResidencySet' (NSObjectProtocol)
    procedure requestResidency; message 'requestResidency';
    procedure endResidency; message 'endResidency';
    procedure addAllocation(allocation: MTLAllocationProtocol); message 'addAllocation:';
    procedure addAllocations_count(allocations: MTLAllocationProtocolPtr; count: NSUInteger); message 'addAllocations:count:';
    procedure removeAllocation(allocation: MTLAllocationProtocol); message 'removeAllocation:';
    procedure removeAllocations_count(allocations: MTLAllocationProtocolPtr; count: NSUInteger); message 'removeAllocations:count:';
    procedure removeAllAllocations; message 'removeAllAllocations';
    function containsAllocation(anAllocation: MTLAllocationProtocol): ObjCBOOL; message 'containsAllocation:';
    procedure commit; message 'commit';
    function device: MTLDeviceProtocol; message 'device';
    function label_: NSString; message 'label';
    function allocatedSize: cuint64; message 'allocatedSize';
    function allAllocations: NSArray; message 'allAllocations';
    function allocationCount: NSUInteger; message 'allocationCount';
  end;

  MTL4CommandQueueProtocol = objcprotocol external name 'MTL4CommandQueue' (NSObjectProtocol)
    procedure commit_count(commandBuffers: MTL4CommandBufferProtocolPtr; count: NSUInteger); message 'commit:count:';
    procedure commit_count_options(commandBuffers: MTL4CommandBufferProtocolPtr; count: NSUInteger; options: MTL4CommitOptions); message 'commit:count:options:';
    procedure signalEvent_value(event: MTLEventProtocol; value: cuint64); message 'signalEvent:value:';
    procedure waitForEvent_value(event: MTLEventProtocol; value: cuint64); message 'waitForEvent:value:';
    procedure signalDrawable(drawable: MTLDrawableProtocol); message 'signalDrawable:';
    procedure waitForDrawable(drawable: MTLDrawableProtocol); message 'waitForDrawable:';
    procedure addResidencySet(residencySet: MTLResidencySetProtocol); message 'addResidencySet:';
    procedure addResidencySets_count(residencySets: MTLResidencySetProtocolPtr; count: NSUInteger); message 'addResidencySets:count:';
    procedure removeResidencySet(residencySet: MTLResidencySetProtocol); message 'removeResidencySet:';
    procedure removeResidencySets_count(residencySets: MTLResidencySetProtocolPtr; count: NSUInteger); message 'removeResidencySets:count:';
    procedure updateTextureMappings_heap_operations_count(texture: MTLTextureProtocol; heap: MTLHeapProtocol; operations: MTL4UpdateSparseTextureMappingOperationPtr; count: NSUInteger); message 'updateTextureMappings:heap:operations:count:';
    procedure copyTextureMappingsFromTexture_toTexture_operations_count(sourceTexture: MTLTextureProtocol; destinationTexture: MTLTextureProtocol; operations: MTL4CopySparseTextureMappingOperationPtr; count: NSUInteger); message 'copyTextureMappingsFromTexture:toTexture:operations:count:';
    procedure updateBufferMappings_heap_operations_count(buffer: MTLBufferProtocol; heap: MTLHeapProtocol; operations: MTL4UpdateSparseBufferMappingOperationPtr; count: NSUInteger); message 'updateBufferMappings:heap:operations:count:';
    procedure copyBufferMappingsFromBuffer_toBuffer_operations_count(sourceBuffer: MTLBufferProtocol; destinationBuffer: MTLBufferProtocol; operations: MTL4CopySparseBufferMappingOperationPtr; count: NSUInteger); message 'copyBufferMappingsFromBuffer:toBuffer:operations:count:';
    function device: MTLDeviceProtocol; message 'device';
    function label_: NSString; message 'label';
  end;

  MTL4CommandBufferProtocol = objcprotocol external name 'MTL4CommandBuffer' (NSObjectProtocol)
    procedure beginCommandBufferWithAllocator(allocator: MTL4CommandAllocatorProtocol); message 'beginCommandBufferWithAllocator:';
    procedure beginCommandBufferWithAllocator_options(allocator: MTL4CommandAllocatorProtocol; options: MTL4CommandBufferOptions); message 'beginCommandBufferWithAllocator:options:';
    procedure endCommandBuffer; message 'endCommandBuffer';
    function renderCommandEncoderWithDescriptor(descriptor: MTL4RenderPassDescriptor): MTL4RenderCommandEncoderProtocol; message 'renderCommandEncoderWithDescriptor:';
    function renderCommandEncoderWithDescriptor_options(descriptor: MTL4RenderPassDescriptor; options: MTL4RenderEncoderOptions): MTL4RenderCommandEncoderProtocol; message 'renderCommandEncoderWithDescriptor:options:';
    function computeCommandEncoder: MTL4ComputeCommandEncoderProtocol; message 'computeCommandEncoder';
    function machineLearningCommandEncoder: MTL4MachineLearningCommandEncoderProtocol; message 'machineLearningCommandEncoder';
    procedure useResidencySet(residencySet: MTLResidencySetProtocol); message 'useResidencySet:';
    procedure useResidencySets_count(residencySets: MTLResidencySetProtocolPtr; count: NSUInteger); message 'useResidencySets:count:';
    procedure pushDebugGroup(string_: NSString); message 'pushDebugGroup:';
    procedure popDebugGroup; message 'popDebugGroup';
    procedure writeTimestampIntoHeap_atIndex(counterHeap: MTL4CounterHeapProtocol; index: NSUInteger); message 'writeTimestampIntoHeap:atIndex:';
    procedure resolveCounterHeap_withRange_intoBuffer_waitFence_updateFence(counterHeap: MTL4CounterHeapProtocol; range: NSRange; bufferRange: MTL4BufferRange; fenceToWait: MTLFenceProtocol; fenceToUpdate: MTLFenceProtocol); message 'resolveCounterHeap:withRange:intoBuffer:waitFence:updateFence:';
    function device: MTLDeviceProtocol; message 'device';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
  end;

  MTL4CommandAllocatorProtocol = objcprotocol external name 'MTL4CommandAllocator' (NSObjectProtocol)
    function allocatedSize: cuint64; message 'allocatedSize';
    procedure reset; message 'reset';
    function device: MTLDeviceProtocol; message 'device';
    function label_: NSString; message 'label';
  end;

  MTL4ArgumentTableProtocol = objcprotocol external name 'MTL4ArgumentTable' (NSObjectProtocol)
    procedure setAddress_atIndex(gpuAddress: MTLGPUAddress; bindingIndex: NSUInteger); message 'setAddress:atIndex:';
    procedure setAddress_attributeStride_atIndex(gpuAddress: MTLGPUAddress; stride: NSUInteger; bindingIndex: NSUInteger); message 'setAddress:attributeStride:atIndex:';
    procedure setResource_atBufferIndex(resourceID: MTLResourceID; bindingIndex: NSUInteger); message 'setResource:atBufferIndex:';
    procedure setTexture_atIndex(resourceID: MTLResourceID; bindingIndex: NSUInteger); message 'setTexture:atIndex:';
    procedure setSamplerState_atIndex(resourceID: MTLResourceID; bindingIndex: NSUInteger); message 'setSamplerState:atIndex:';
    function device: MTLDeviceProtocol; message 'device';
    function label_: NSString; message 'label';
  end;

  MTLResourceViewPoolProtocol = objcprotocol external name 'MTLResourceViewPool' (NSObjectProtocol)
    function copyResourceViewsFromPool_sourceRange_destinationIndex(sourcePool: MTLResourceViewPoolProtocol; sourceRange: NSRange; destinationIndex: NSUInteger): MTLResourceID; message 'copyResourceViewsFromPool:sourceRange:destinationIndex:';
    function baseResourceID: MTLResourceID; message 'baseResourceID';
    function resourceViewCount: NSUInteger; message 'resourceViewCount';
    function device: MTLDeviceProtocol; message 'device';
    function label_: NSString; message 'label';
  end;

  MTLTextureViewPoolProtocol = objcprotocol external name 'MTLTextureViewPool' (MTLResourceViewPoolProtocol)
    function setTextureView_atIndex(texture: MTLTextureProtocol; index: NSUInteger): MTLResourceID; message 'setTextureView:atIndex:';
    function setTextureView_descriptor_atIndex(texture: MTLTextureProtocol; descriptor: MTLTextureViewDescriptor; index: NSUInteger): MTLResourceID; message 'setTextureView:descriptor:atIndex:';
    function setTextureViewFromBuffer_descriptor_offset_bytesPerRow_atIndex(buffer: MTLBufferProtocol; descriptor: MTLTextureDescriptor; offset: NSUInteger; bytesPerRow: NSUInteger; index: NSUInteger): MTLResourceID; message 'setTextureViewFromBuffer:descriptor:offset:bytesPerRow:atIndex:';
  end;

  MTLIOFileHandleProtocol = objcprotocol external name 'MTLIOFileHandle' (NSObjectProtocol)
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
  end;

  MTLIOCommandQueueProtocol = objcprotocol external name 'MTLIOCommandQueue' (NSObjectProtocol)
    procedure enqueueBarrier; message 'enqueueBarrier';
    function commandBuffer: MTLIOCommandBufferProtocol; message 'commandBuffer';
    function commandBufferWithUnretainedReferences: MTLIOCommandBufferProtocol; message 'commandBufferWithUnretainedReferences';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
  end;

  MTLResourceStateCommandEncoderProtocol = objcprotocol external name 'MTLResourceStateCommandEncoder' (MTLCommandEncoderProtocol)
    procedure updateTextureMappings_mode_regions_mipLevels_slices_numRegions(texture: MTLTextureProtocol; mode: MTLSparseTextureMappingMode; regions: MTLRegionPtr; mipLevels: NSUIntegerPtr; slices: NSUIntegerPtr; numRegions: NSUInteger); message 'updateTextureMappings:mode:regions:mipLevels:slices:numRegions:';
    procedure updateTextureMapping_mode_region_mipLevel_slice(texture: MTLTextureProtocol; mode: MTLSparseTextureMappingMode; region: MTLRegion; mipLevel: NSUInteger; slice: NSUInteger); message 'updateTextureMapping:mode:region:mipLevel:slice:';
    procedure updateTextureMapping_mode_indirectBuffer_indirectBufferOffset(texture: MTLTextureProtocol; mode: MTLSparseTextureMappingMode; indirectBuffer: MTLBufferProtocol; indirectBufferOffset: NSUInteger); message 'updateTextureMapping:mode:indirectBuffer:indirectBufferOffset:';
    procedure updateFence(fence: MTLFenceProtocol); message 'updateFence:';
    procedure waitForFence(fence: MTLFenceProtocol); message 'waitForFence:';
    procedure moveTextureMappingsFromTexture_sourceSlice_sourceLevel_sourceOrigin_sourceSize_toTexture_destinationSlice_destinationOrigin(sourceTexture: MTLTextureProtocol; sourceSlice: NSUInteger; sourceLevel: NSUInteger; sourceOrigin: MTLOrigin; sourceSize: MTLSize; destinationTexture: MTLTextureProtocol; destinationSlice: NSUInteger; destinationLevel: NSUInteger; destinationOrigin: MTLOrigin); message 'moveTextureMappingsFromTexture:sourceSlice:sourceLevel:sourceOrigin:sourceSize:toTexture:destinationSlice:destinationLevel:destinationOrigin:';
  end;

  MTLBlitCommandEncoderProtocol = objcprotocol external name 'MTLBlitCommandEncoder' (MTLCommandEncoderProtocol)
    procedure synchronizeResource(resource: MTLResourceProtocol); message 'synchronizeResource:';
    procedure synchronizeTexture_slice_level(texture: MTLTextureProtocol; slice: NSUInteger; level: NSUInteger); message 'synchronizeTexture:slice:level:';
    procedure copyFromTexture_sourceSlice_sourceLevel_sourceOrigin_sourceSize_toTexture_destinationSlice_destinationLevel_destinationOrigin(sourceTexture: MTLTextureProtocol; sourceSlice: NSUInteger; sourceLevel: NSUInteger; sourceOrigin: MTLOrigin; sourceSize: MTLSize; destinationTexture: MTLTextureProtocol; destinationSlice: NSUInteger; destinationLevel: NSUInteger; destinationOrigin: MTLOrigin); message 'copyFromTexture:sourceSlice:sourceLevel:sourceOrigin:sourceSize:toTexture:destinationSlice:destinationLevel:destinationOrigin:';
    procedure copyFromBuffer_sourceOffset_sourceBytesPerRow_sourceBytesPerImage_sourceSize_toTexture_destinationSlice_destinationOrigin(sourceBuffer: MTLBufferProtocol; sourceOffset: NSUInteger; sourceBytesPerRow: NSUInteger; sourceBytesPerImage: NSUInteger; sourceSize: MTLSize; destinationTexture: MTLTextureProtocol; destinationSlice: NSUInteger; destinationLevel: NSUInteger; destinationOrigin: MTLOrigin); message 'copyFromBuffer:sourceOffset:sourceBytesPerRow:sourceBytesPerImage:sourceSize:toTexture:destinationSlice:destinationLevel:destinationOrigin:';
    procedure copyFromBuffer_sourceOffset_sourceBytesPerRow_sourceBytesPerImage_sourceSize_toTexture_destinationSlice_options(sourceBuffer: MTLBufferProtocol; sourceOffset: NSUInteger; sourceBytesPerRow: NSUInteger; sourceBytesPerImage: NSUInteger; sourceSize: MTLSize; destinationTexture: MTLTextureProtocol; destinationSlice: NSUInteger; destinationLevel: NSUInteger; destinationOrigin: MTLOrigin; options: MTLBlitOption); message 'copyFromBuffer:sourceOffset:sourceBytesPerRow:sourceBytesPerImage:sourceSize:toTexture:destinationSlice:destinationLevel:destinationOrigin:options:';
    procedure copyFromTexture_sourceSlice_sourceLevel_sourceOrigin_sourceSize_toBuffer_destinationOffset_destinationBytesPerImage(sourceTexture: MTLTextureProtocol; sourceSlice: NSUInteger; sourceLevel: NSUInteger; sourceOrigin: MTLOrigin; sourceSize: MTLSize; destinationBuffer: MTLBufferProtocol; destinationOffset: NSUInteger; destinationBytesPerRow: NSUInteger; destinationBytesPerImage: NSUInteger); message 'copyFromTexture:sourceSlice:sourceLevel:sourceOrigin:sourceSize:toBuffer:destinationOffset:destinationBytesPerRow:destinationBytesPerImage:';
    procedure copyFromTexture_sourceSlice_sourceLevel_sourceOrigin_sourceSize_toBuffer_destinationOffset_destinationBytesPerRow_options(sourceTexture: MTLTextureProtocol; sourceSlice: NSUInteger; sourceLevel: NSUInteger; sourceOrigin: MTLOrigin; sourceSize: MTLSize; destinationBuffer: MTLBufferProtocol; destinationOffset: NSUInteger; destinationBytesPerRow: NSUInteger; destinationBytesPerImage: NSUInteger; options: MTLBlitOption); message 'copyFromTexture:sourceSlice:sourceLevel:sourceOrigin:sourceSize:toBuffer:destinationOffset:destinationBytesPerRow:destinationBytesPerImage:options:';
    procedure generateMipmapsForTexture(texture: MTLTextureProtocol); message 'generateMipmapsForTexture:';
    procedure fillBuffer_range_value(buffer: MTLBufferProtocol; range: NSRange; value: cuint8); message 'fillBuffer:range:value:';
    procedure copyFromTexture_sourceSlice_sourceLevel_toTexture_destinationSlice_destinationLevel_sliceCount_levelCount(sourceTexture: MTLTextureProtocol; sourceSlice: NSUInteger; sourceLevel: NSUInteger; destinationTexture: MTLTextureProtocol; destinationSlice: NSUInteger; destinationLevel: NSUInteger; sliceCount: NSUInteger; levelCount: NSUInteger); message 'copyFromTexture:sourceSlice:sourceLevel:toTexture:destinationSlice:destinationLevel:sliceCount:levelCount:';
    procedure copyFromTexture_toTexture(sourceTexture: MTLTextureProtocol; destinationTexture: MTLTextureProtocol); message 'copyFromTexture:toTexture:';
    procedure copyFromBuffer_sourceOffset_toBuffer_destinationOffset_size(sourceBuffer: MTLBufferProtocol; sourceOffset: NSUInteger; destinationBuffer: MTLBufferProtocol; destinationOffset: NSUInteger; size: NSUInteger); message 'copyFromBuffer:sourceOffset:toBuffer:destinationOffset:size:';
    procedure updateFence(fence: MTLFenceProtocol); message 'updateFence:';
    procedure waitForFence(fence: MTLFenceProtocol); message 'waitForFence:';
    procedure getTextureAccessCounters_region_mipLevel_slice_resetCounters_countersBuffer_countersBufferOffset(texture: MTLTextureProtocol; region: MTLRegion; mipLevel: NSUInteger; slice: NSUInteger; resetCounters: ObjCBOOL; countersBuffer: MTLBufferProtocol; countersBufferOffset: NSUInteger); message 'getTextureAccessCounters:region:mipLevel:slice:resetCounters:countersBuffer:countersBufferOffset:';
    procedure resetTextureAccessCounters_region_mipLevel_slice(texture: MTLTextureProtocol; region: MTLRegion; mipLevel: NSUInteger; slice: NSUInteger); message 'resetTextureAccessCounters:region:mipLevel:slice:';
    procedure optimizeContentsForGPUAccess(texture: MTLTextureProtocol); message 'optimizeContentsForGPUAccess:';
    procedure optimizeContentsForGPUAccess_slice_level(texture: MTLTextureProtocol; slice: NSUInteger; level: NSUInteger); message 'optimizeContentsForGPUAccess:slice:level:';
    procedure optimizeContentsForCPUAccess(texture: MTLTextureProtocol); message 'optimizeContentsForCPUAccess:';
    procedure optimizeContentsForCPUAccess_slice_level(texture: MTLTextureProtocol; slice: NSUInteger; level: NSUInteger); message 'optimizeContentsForCPUAccess:slice:level:';
    procedure resetCommandsInBuffer_withRange(buffer: MTLIndirectCommandBufferProtocol; range: NSRange); message 'resetCommandsInBuffer:withRange:';
    procedure copyIndirectCommandBuffer_sourceRange_destination_destinationIndex(source: MTLIndirectCommandBufferProtocol; sourceRange: NSRange; destination: MTLIndirectCommandBufferProtocol; destinationIndex: NSUInteger); message 'copyIndirectCommandBuffer:sourceRange:destination:destinationIndex:';
    procedure optimizeIndirectCommandBuffer_withRange(indirectCommandBuffer: MTLIndirectCommandBufferProtocol; range: NSRange); message 'optimizeIndirectCommandBuffer:withRange:';
    procedure sampleCountersInBuffer_atSampleIndex_withBarrier(sampleBuffer: MTLCounterSampleBufferProtocol; sampleIndex: NSUInteger; barrier: ObjCBOOL); message 'sampleCountersInBuffer:atSampleIndex:withBarrier:';
    procedure resolveCounters_inRange_destinationBuffer_destinationOffset(sampleBuffer: MTLCounterSampleBufferProtocol; range: NSRange; destinationBuffer: MTLBufferProtocol; destinationOffset: NSUInteger); message 'resolveCounters:inRange:destinationBuffer:destinationOffset:';
    procedure copyFromTensor_sourceOrigin_sourceDimensions_toTensor_destinationOrigin_destinationDimensions(sourceTensor: MTLTensorProtocol; sourceOrigin: MTLTensorExtents; sourceDimensions: MTLTensorExtents; destinationTensor: MTLTensorProtocol; destinationOrigin: MTLTensorExtents; destinationDimensions: MTLTensorExtents); message 'copyFromTensor:sourceOrigin:sourceDimensions:toTensor:destinationOrigin:destinationDimensions:';
    procedure copyFromTensor_sourceOrigin_sourceDimensions_sourcePlane_toTensor_destinationOrigin_destinationDimensions_destinationPlane(sourceTensor: MTLTensorProtocol; sourceOrigin: MTLTensorExtents; sourceDimensions: MTLTensorExtents; sourcePlane: MTLTensorPlaneType; destinationTensor: MTLTensorProtocol; destinationOrigin: MTLTensorExtents; destinationDimensions: MTLTensorExtents; destinationPlane: MTLTensorPlaneType); message 'copyFromTensor:sourceOrigin:sourceDimensions:sourcePlane:toTensor:destinationOrigin:destinationDimensions:destinationPlane:';
  end;

  MTLRenderCommandEncoderProtocol = objcprotocol external name 'MTLRenderCommandEncoder' (MTLCommandEncoderProtocol)
    procedure setRenderPipelineState(pipelineState: MTLRenderPipelineStateProtocol); message 'setRenderPipelineState:';
    procedure setVertexBytes_length_atIndex(bytes: pointer; length: NSUInteger; index: NSUInteger); message 'setVertexBytes:length:atIndex:';
    procedure setVertexBuffer_offset_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; index: NSUInteger); message 'setVertexBuffer:offset:atIndex:';
    procedure setVertexBufferOffset_atIndex(offset: NSUInteger; index: NSUInteger); message 'setVertexBufferOffset:atIndex:';
    procedure setVertexBuffers_offsets_withRange(buffers: MTLBufferProtocolPtr; offsets: NSUIntegerPtr; range: NSRange); message 'setVertexBuffers:offsets:withRange:';
    procedure setVertexBuffer_offset_attributeStride_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; stride: NSUInteger; index: NSUInteger); message 'setVertexBuffer:offset:attributeStride:atIndex:';
    procedure setVertexBuffers_offsets_attributeStrides_withRange(buffers: MTLBufferProtocolPtr; offsets: NSUIntegerPtr; strides: NSUIntegerPtr; range: NSRange); message 'setVertexBuffers:offsets:attributeStrides:withRange:';
    procedure setVertexBufferOffset_attributeStride_atIndex(offset: NSUInteger; stride: NSUInteger; index: NSUInteger); message 'setVertexBufferOffset:attributeStride:atIndex:';
    procedure setVertexBytes_length_attributeStride_atIndex(bytes: pointer; length: NSUInteger; stride: NSUInteger; index: NSUInteger); message 'setVertexBytes:length:attributeStride:atIndex:';
    procedure setVertexTexture_atIndex(texture: MTLTextureProtocol; index: NSUInteger); message 'setVertexTexture:atIndex:';
    procedure setVertexTextures_withRange(textures: MTLTextureProtocolPtr; range: NSRange); message 'setVertexTextures:withRange:';
    procedure setVertexSamplerState_atIndex(sampler: MTLSamplerStateProtocol; index: NSUInteger); message 'setVertexSamplerState:atIndex:';
    procedure setVertexSamplerStates_withRange(samplers: MTLSamplerStateProtocolPtr; range: NSRange); message 'setVertexSamplerStates:withRange:';
    procedure setVertexSamplerState_lodMinClamp_lodMaxClamp_atIndex(sampler: MTLSamplerStateProtocol; lodMinClamp: single; lodMaxClamp: single; index: NSUInteger); message 'setVertexSamplerState:lodMinClamp:lodMaxClamp:atIndex:';
    procedure setVertexSamplerStates_lodMinClamps_lodMaxClamps_withRange(samplers: MTLSamplerStateProtocolPtr; lodMinClamps: psingle; lodMaxClamps: psingle; range: NSRange); message 'setVertexSamplerStates:lodMinClamps:lodMaxClamps:withRange:';
    procedure setVertexVisibleFunctionTable_atBufferIndex(functionTable: MTLVisibleFunctionTableProtocol; bufferIndex: NSUInteger); message 'setVertexVisibleFunctionTable:atBufferIndex:';
    procedure setVertexVisibleFunctionTables_withBufferRange(functionTables: MTLVisibleFunctionTableProtocolPtr; range: NSRange); message 'setVertexVisibleFunctionTables:withBufferRange:';
    procedure setVertexIntersectionFunctionTable_atBufferIndex(intersectionFunctionTable: MTLIntersectionFunctionTableProtocol; bufferIndex: NSUInteger); message 'setVertexIntersectionFunctionTable:atBufferIndex:';
    procedure setVertexIntersectionFunctionTables_withBufferRange(intersectionFunctionTables: MTLIntersectionFunctionTableProtocolPtr; range: NSRange); message 'setVertexIntersectionFunctionTables:withBufferRange:';
    procedure setVertexAccelerationStructure_atBufferIndex(accelerationStructure: MTLAccelerationStructureProtocol; bufferIndex: NSUInteger); message 'setVertexAccelerationStructure:atBufferIndex:';
    procedure setViewport(viewport: MTLViewport); message 'setViewport:';
    procedure setViewports_count(viewports: MTLViewportPtr; count: NSUInteger); message 'setViewports:count:';
    procedure setFrontFacingWinding(frontFacingWinding: MTLWinding); message 'setFrontFacingWinding:';
    procedure setVertexAmplificationCount_viewMappings(count: NSUInteger; viewMappings: MTLVertexAmplificationViewMappingPtr); message 'setVertexAmplificationCount:viewMappings:';
    procedure setCullMode(cullMode: MTLCullMode); message 'setCullMode:';
    procedure setDepthClipMode(depthClipMode: MTLDepthClipMode); message 'setDepthClipMode:';
    procedure setDepthBias_slopeScale_clamp(depthBias: single; slopeScale: single; clamp: single); message 'setDepthBias:slopeScale:clamp:';
    procedure setDepthTestMinBound_maxBound(minBound: single; maxBound: single); message 'setDepthTestMinBound:maxBound:';
    procedure setScissorRect(rect: MTLScissorRect); message 'setScissorRect:';
    procedure setScissorRects_count(scissorRects: MTLScissorRectPtr; count: NSUInteger); message 'setScissorRects:count:';
    procedure setTriangleFillMode(fillMode: MTLTriangleFillMode); message 'setTriangleFillMode:';
    procedure setFragmentBytes_length_atIndex(bytes: pointer; length: NSUInteger; index: NSUInteger); message 'setFragmentBytes:length:atIndex:';
    procedure setFragmentBuffer_offset_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; index: NSUInteger); message 'setFragmentBuffer:offset:atIndex:';
    procedure setFragmentBufferOffset_atIndex(offset: NSUInteger; index: NSUInteger); message 'setFragmentBufferOffset:atIndex:';
    procedure setFragmentBuffers_offsets_withRange(buffers: MTLBufferProtocolPtr; offsets: NSUIntegerPtr; range: NSRange); message 'setFragmentBuffers:offsets:withRange:';
    procedure setFragmentTexture_atIndex(texture: MTLTextureProtocol; index: NSUInteger); message 'setFragmentTexture:atIndex:';
    procedure setFragmentTextures_withRange(textures: MTLTextureProtocolPtr; range: NSRange); message 'setFragmentTextures:withRange:';
    procedure setFragmentSamplerState_atIndex(sampler: MTLSamplerStateProtocol; index: NSUInteger); message 'setFragmentSamplerState:atIndex:';
    procedure setFragmentSamplerStates_withRange(samplers: MTLSamplerStateProtocolPtr; range: NSRange); message 'setFragmentSamplerStates:withRange:';
    procedure setFragmentSamplerState_lodMinClamp_lodMaxClamp_atIndex(sampler: MTLSamplerStateProtocol; lodMinClamp: single; lodMaxClamp: single; index: NSUInteger); message 'setFragmentSamplerState:lodMinClamp:lodMaxClamp:atIndex:';
    procedure setFragmentSamplerStates_lodMinClamps_lodMaxClamps_withRange(samplers: MTLSamplerStateProtocolPtr; lodMinClamps: psingle; lodMaxClamps: psingle; range: NSRange); message 'setFragmentSamplerStates:lodMinClamps:lodMaxClamps:withRange:';
    procedure setFragmentVisibleFunctionTable_atBufferIndex(functionTable: MTLVisibleFunctionTableProtocol; bufferIndex: NSUInteger); message 'setFragmentVisibleFunctionTable:atBufferIndex:';
    procedure setFragmentVisibleFunctionTables_withBufferRange(functionTables: MTLVisibleFunctionTableProtocolPtr; range: NSRange); message 'setFragmentVisibleFunctionTables:withBufferRange:';
    procedure setFragmentIntersectionFunctionTable_atBufferIndex(intersectionFunctionTable: MTLIntersectionFunctionTableProtocol; bufferIndex: NSUInteger); message 'setFragmentIntersectionFunctionTable:atBufferIndex:';
    procedure setFragmentIntersectionFunctionTables_withBufferRange(intersectionFunctionTables: MTLIntersectionFunctionTableProtocolPtr; range: NSRange); message 'setFragmentIntersectionFunctionTables:withBufferRange:';
    procedure setFragmentAccelerationStructure_atBufferIndex(accelerationStructure: MTLAccelerationStructureProtocol; bufferIndex: NSUInteger); message 'setFragmentAccelerationStructure:atBufferIndex:';
    procedure setBlendColorRed_green_blue_alpha(red: single; green: single; blue: single; alpha: single); message 'setBlendColorRed:green:blue:alpha:';
    procedure setDepthStencilState(depthStencilState: MTLDepthStencilStateProtocol); message 'setDepthStencilState:';
    procedure setStencilReferenceValue(referenceValue: cuint32); message 'setStencilReferenceValue:';
    procedure setStencilFrontReferenceValue_backReferenceValue(frontReferenceValue: cuint32; backReferenceValue: cuint32); message 'setStencilFrontReferenceValue:backReferenceValue:';
    procedure setVisibilityResultMode_offset(mode: MTLVisibilityResultMode; offset: NSUInteger); message 'setVisibilityResultMode:offset:';
    procedure setColorStoreAction_atIndex(storeAction: MTLStoreAction; colorAttachmentIndex: NSUInteger); message 'setColorStoreAction:atIndex:';
    procedure setDepthStoreAction(storeAction: MTLStoreAction); message 'setDepthStoreAction:';
    procedure setStencilStoreAction(storeAction: MTLStoreAction); message 'setStencilStoreAction:';
    procedure setColorStoreActionOptions_atIndex(storeActionOptions: MTLStoreActionOptions; colorAttachmentIndex: NSUInteger); message 'setColorStoreActionOptions:atIndex:';
    procedure setDepthStoreActionOptions(storeActionOptions: MTLStoreActionOptions); message 'setDepthStoreActionOptions:';
    procedure setStencilStoreActionOptions(storeActionOptions: MTLStoreActionOptions); message 'setStencilStoreActionOptions:';
    procedure setObjectBytes_length_atIndex(bytes: pointer; length: NSUInteger; index: NSUInteger); message 'setObjectBytes:length:atIndex:';
    procedure setObjectBuffer_offset_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; index: NSUInteger); message 'setObjectBuffer:offset:atIndex:';
    procedure setObjectBufferOffset_atIndex(offset: NSUInteger; index: NSUInteger); message 'setObjectBufferOffset:atIndex:';
    procedure setObjectBuffers_offsets_withRange(buffers: MTLBufferProtocolPtr; offsets: NSUIntegerPtr; range: NSRange); message 'setObjectBuffers:offsets:withRange:';
    procedure setObjectTexture_atIndex(texture: MTLTextureProtocol; index: NSUInteger); message 'setObjectTexture:atIndex:';
    procedure setObjectTextures_withRange(textures: MTLTextureProtocolPtr; range: NSRange); message 'setObjectTextures:withRange:';
    procedure setObjectSamplerState_atIndex(sampler: MTLSamplerStateProtocol; index: NSUInteger); message 'setObjectSamplerState:atIndex:';
    procedure setObjectSamplerStates_withRange(samplers: MTLSamplerStateProtocolPtr; range: NSRange); message 'setObjectSamplerStates:withRange:';
    procedure setObjectSamplerState_lodMinClamp_lodMaxClamp_atIndex(sampler: MTLSamplerStateProtocol; lodMinClamp: single; lodMaxClamp: single; index: NSUInteger); message 'setObjectSamplerState:lodMinClamp:lodMaxClamp:atIndex:';
    procedure setObjectSamplerStates_lodMinClamps_lodMaxClamps_withRange(samplers: MTLSamplerStateProtocolPtr; lodMinClamps: psingle; lodMaxClamps: psingle; range: NSRange); message 'setObjectSamplerStates:lodMinClamps:lodMaxClamps:withRange:';
    procedure setObjectThreadgroupMemoryLength_atIndex(length: NSUInteger; index: NSUInteger); message 'setObjectThreadgroupMemoryLength:atIndex:';
    procedure setMeshBytes_length_atIndex(bytes: pointer; length: NSUInteger; index: NSUInteger); message 'setMeshBytes:length:atIndex:';
    procedure setMeshBuffer_offset_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; index: NSUInteger); message 'setMeshBuffer:offset:atIndex:';
    procedure setMeshBufferOffset_atIndex(offset: NSUInteger; index: NSUInteger); message 'setMeshBufferOffset:atIndex:';
    procedure setMeshBuffers_offsets_withRange(buffers: MTLBufferProtocolPtr; offsets: NSUIntegerPtr; range: NSRange); message 'setMeshBuffers:offsets:withRange:';
    procedure setMeshTexture_atIndex(texture: MTLTextureProtocol; index: NSUInteger); message 'setMeshTexture:atIndex:';
    procedure setMeshTextures_withRange(textures: MTLTextureProtocolPtr; range: NSRange); message 'setMeshTextures:withRange:';
    procedure setMeshSamplerState_atIndex(sampler: MTLSamplerStateProtocol; index: NSUInteger); message 'setMeshSamplerState:atIndex:';
    procedure setMeshSamplerStates_withRange(samplers: MTLSamplerStateProtocolPtr; range: NSRange); message 'setMeshSamplerStates:withRange:';
    procedure setMeshSamplerState_lodMinClamp_lodMaxClamp_atIndex(sampler: MTLSamplerStateProtocol; lodMinClamp: single; lodMaxClamp: single; index: NSUInteger); message 'setMeshSamplerState:lodMinClamp:lodMaxClamp:atIndex:';
    procedure setMeshSamplerStates_lodMinClamps_lodMaxClamps_withRange(samplers: MTLSamplerStateProtocolPtr; lodMinClamps: psingle; lodMaxClamps: psingle; range: NSRange); message 'setMeshSamplerStates:lodMinClamps:lodMaxClamps:withRange:';
    procedure drawMeshThreadgroups_threadsPerObjectThreadgroup_threadsPerMeshThreadgroup(threadgroupsPerGrid: MTLSize; threadsPerObjectThreadgroup: MTLSize; threadsPerMeshThreadgroup: MTLSize); message 'drawMeshThreadgroups:threadsPerObjectThreadgroup:threadsPerMeshThreadgroup:';
    procedure drawMeshThreads_threadsPerObjectThreadgroup_threadsPerMeshThreadgroup(threadsPerGrid: MTLSize; threadsPerObjectThreadgroup: MTLSize; threadsPerMeshThreadgroup: MTLSize); message 'drawMeshThreads:threadsPerObjectThreadgroup:threadsPerMeshThreadgroup:';
    procedure drawMeshThreadgroupsWithIndirectBuffer_indirectBufferOffset_threadsPerObjectThreadgroup_threadsPerMeshThreadgroup(indirectBuffer: MTLBufferProtocol; indirectBufferOffset: NSUInteger; threadsPerObjectThreadgroup: MTLSize; threadsPerMeshThreadgroup: MTLSize); message 'drawMeshThreadgroupsWithIndirectBuffer:indirectBufferOffset:threadsPerObjectThreadgroup:threadsPerMeshThreadgroup:';
    procedure drawPrimitives_vertexStart_vertexCount_instanceCount(primitiveType: MTLPrimitiveType; vertexStart: NSUInteger; vertexCount: NSUInteger; instanceCount: NSUInteger); message 'drawPrimitives:vertexStart:vertexCount:instanceCount:';
    procedure drawPrimitives_vertexStart_vertexCount(primitiveType: MTLPrimitiveType; vertexStart: NSUInteger; vertexCount: NSUInteger); message 'drawPrimitives:vertexStart:vertexCount:';
    procedure drawIndexedPrimitives_indexCount_indexType_indexBuffer_indexBufferOffset_instanceCount(primitiveType: MTLPrimitiveType; indexCount: NSUInteger; indexType: MTLIndexType; indexBuffer: MTLBufferProtocol; indexBufferOffset: NSUInteger; instanceCount: NSUInteger); message 'drawIndexedPrimitives:indexCount:indexType:indexBuffer:indexBufferOffset:instanceCount:';
    procedure drawIndexedPrimitives_indexCount_indexType_indexBuffer_indexBufferOffset(primitiveType: MTLPrimitiveType; indexCount: NSUInteger; indexType: MTLIndexType; indexBuffer: MTLBufferProtocol; indexBufferOffset: NSUInteger); message 'drawIndexedPrimitives:indexCount:indexType:indexBuffer:indexBufferOffset:';
    procedure drawPrimitives_vertexStart_vertexCount_instanceCount_baseInstance(primitiveType: MTLPrimitiveType; vertexStart: NSUInteger; vertexCount: NSUInteger; instanceCount: NSUInteger; baseInstance: NSUInteger); message 'drawPrimitives:vertexStart:vertexCount:instanceCount:baseInstance:';
    procedure drawIndexedPrimitives_indexCount_indexType_indexBuffer_indexBufferOffset_instanceCount_baseVertex_baseInstance(primitiveType: MTLPrimitiveType; indexCount: NSUInteger; indexType: MTLIndexType; indexBuffer: MTLBufferProtocol; indexBufferOffset: NSUInteger; instanceCount: NSUInteger; baseVertex: NSInteger; baseInstance: NSUInteger); message 'drawIndexedPrimitives:indexCount:indexType:indexBuffer:indexBufferOffset:instanceCount:baseVertex:baseInstance:';
    procedure drawPrimitives_indirectBuffer_indirectBufferOffset(primitiveType: MTLPrimitiveType; indirectBuffer: MTLBufferProtocol; indirectBufferOffset: NSUInteger); message 'drawPrimitives:indirectBuffer:indirectBufferOffset:';
    procedure drawIndexedPrimitives_indexType_indexBuffer_indexBufferOffset_indirectBuffer_indirectBufferOffset(primitiveType: MTLPrimitiveType; indexType: MTLIndexType; indexBuffer: MTLBufferProtocol; indexBufferOffset: NSUInteger; indirectBuffer: MTLBufferProtocol; indirectBufferOffset: NSUInteger); message 'drawIndexedPrimitives:indexType:indexBuffer:indexBufferOffset:indirectBuffer:indirectBufferOffset:';
    procedure textureBarrier; message 'textureBarrier';
    procedure updateFence_afterStages(fence: MTLFenceProtocol; stages: MTLRenderStages); message 'updateFence:afterStages:';
    procedure waitForFence_beforeStages(fence: MTLFenceProtocol; stages: MTLRenderStages); message 'waitForFence:beforeStages:';
    procedure setTessellationFactorBuffer_offset_instanceStride(buffer: MTLBufferProtocol; offset: NSUInteger; instanceStride: NSUInteger); message 'setTessellationFactorBuffer:offset:instanceStride:';
    procedure setTessellationFactorScale(scale: single); message 'setTessellationFactorScale:';
    procedure drawPatches_patchStart_patchCount_patchIndexBuffer_patchIndexBufferOffset_instanceCount_baseInstance(numberOfPatchControlPoints: NSUInteger; patchStart: NSUInteger; patchCount: NSUInteger; patchIndexBuffer: MTLBufferProtocol; patchIndexBufferOffset: NSUInteger; instanceCount: NSUInteger; baseInstance: NSUInteger); message 'drawPatches:patchStart:patchCount:patchIndexBuffer:patchIndexBufferOffset:instanceCount:baseInstance:';
    procedure drawPatches_patchIndexBuffer_patchIndexBufferOffset_indirectBuffer_indirectBufferOffset(numberOfPatchControlPoints: NSUInteger; patchIndexBuffer: MTLBufferProtocol; patchIndexBufferOffset: NSUInteger; indirectBuffer: MTLBufferProtocol; indirectBufferOffset: NSUInteger); message 'drawPatches:patchIndexBuffer:patchIndexBufferOffset:indirectBuffer:indirectBufferOffset:';
    procedure drawIndexedPatches_patchStart_patchCount_patchIndexBuffer_patchIndexBufferOffset_controlPointIndexBuffer_baseInstance(numberOfPatchControlPoints: NSUInteger; patchStart: NSUInteger; patchCount: NSUInteger; patchIndexBuffer: MTLBufferProtocol; patchIndexBufferOffset: NSUInteger; controlPointIndexBuffer: MTLBufferProtocol; controlPointIndexBufferOffset: NSUInteger; instanceCount: NSUInteger; baseInstance: NSUInteger); message 'drawIndexedPatches:patchStart:patchCount:patchIndexBuffer:patchIndexBufferOffset:controlPointIndexBuffer:controlPointIndexBufferOffset:instanceCount:baseInstance:';
    procedure drawIndexedPatches_patchIndexBuffer_patchIndexBufferOffset_controlPointIndexBuffer_indirectBufferOffset(numberOfPatchControlPoints: NSUInteger; patchIndexBuffer: MTLBufferProtocol; patchIndexBufferOffset: NSUInteger; controlPointIndexBuffer: MTLBufferProtocol; controlPointIndexBufferOffset: NSUInteger; indirectBuffer: MTLBufferProtocol; indirectBufferOffset: NSUInteger); message 'drawIndexedPatches:patchIndexBuffer:patchIndexBufferOffset:controlPointIndexBuffer:controlPointIndexBufferOffset:indirectBuffer:indirectBufferOffset:';
    procedure setTileBytes_length_atIndex(bytes: pointer; length: NSUInteger; index: NSUInteger); message 'setTileBytes:length:atIndex:';
    procedure setTileBuffer_offset_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; index: NSUInteger); message 'setTileBuffer:offset:atIndex:';
    procedure setTileBufferOffset_atIndex(offset: NSUInteger; index: NSUInteger); message 'setTileBufferOffset:atIndex:';
    procedure setTileBuffers_offsets_withRange(buffers: MTLBufferProtocolPtr; offsets: NSUIntegerPtr; range: NSRange); message 'setTileBuffers:offsets:withRange:';
    procedure setTileTexture_atIndex(texture: MTLTextureProtocol; index: NSUInteger); message 'setTileTexture:atIndex:';
    procedure setTileTextures_withRange(textures: MTLTextureProtocolPtr; range: NSRange); message 'setTileTextures:withRange:';
    procedure setTileSamplerState_atIndex(sampler: MTLSamplerStateProtocol; index: NSUInteger); message 'setTileSamplerState:atIndex:';
    procedure setTileSamplerStates_withRange(samplers: MTLSamplerStateProtocolPtr; range: NSRange); message 'setTileSamplerStates:withRange:';
    procedure setTileSamplerState_lodMinClamp_lodMaxClamp_atIndex(sampler: MTLSamplerStateProtocol; lodMinClamp: single; lodMaxClamp: single; index: NSUInteger); message 'setTileSamplerState:lodMinClamp:lodMaxClamp:atIndex:';
    procedure setTileSamplerStates_lodMinClamps_lodMaxClamps_withRange(samplers: MTLSamplerStateProtocolPtr; lodMinClamps: psingle; lodMaxClamps: psingle; range: NSRange); message 'setTileSamplerStates:lodMinClamps:lodMaxClamps:withRange:';
    procedure setTileVisibleFunctionTable_atBufferIndex(functionTable: MTLVisibleFunctionTableProtocol; bufferIndex: NSUInteger); message 'setTileVisibleFunctionTable:atBufferIndex:';
    procedure setTileVisibleFunctionTables_withBufferRange(functionTables: MTLVisibleFunctionTableProtocolPtr; range: NSRange); message 'setTileVisibleFunctionTables:withBufferRange:';
    procedure setTileIntersectionFunctionTable_atBufferIndex(intersectionFunctionTable: MTLIntersectionFunctionTableProtocol; bufferIndex: NSUInteger); message 'setTileIntersectionFunctionTable:atBufferIndex:';
    procedure setTileIntersectionFunctionTables_withBufferRange(intersectionFunctionTables: MTLIntersectionFunctionTableProtocolPtr; range: NSRange); message 'setTileIntersectionFunctionTables:withBufferRange:';
    procedure setTileAccelerationStructure_atBufferIndex(accelerationStructure: MTLAccelerationStructureProtocol; bufferIndex: NSUInteger); message 'setTileAccelerationStructure:atBufferIndex:';
    procedure dispatchThreadsPerTile(threadsPerTile: MTLSize); message 'dispatchThreadsPerTile:';
    procedure setThreadgroupMemoryLength_offset_atIndex(length: NSUInteger; offset: NSUInteger; index: NSUInteger); message 'setThreadgroupMemoryLength:offset:atIndex:';
    procedure useResource_usage(resource: MTLResourceProtocol; usage: MTLResourceUsage); message 'useResource:usage:';
    procedure useResources_count_usage(resources: MTLResourceProtocolPtr; count: NSUInteger; usage: MTLResourceUsage); message 'useResources:count:usage:';
    procedure useResource_usage_stages(resource: MTLResourceProtocol; usage: MTLResourceUsage; stages: MTLRenderStages); message 'useResource:usage:stages:';
    procedure useResources_count_usage_stages(resources: MTLResourceProtocolPtr; count: NSUInteger; usage: MTLResourceUsage; stages: MTLRenderStages); message 'useResources:count:usage:stages:';
    procedure useHeap(heap: MTLHeapProtocol); message 'useHeap:';
    procedure useHeaps_count(heaps: MTLHeapProtocolPtr; count: NSUInteger); message 'useHeaps:count:';
    procedure useHeap_stages(heap: MTLHeapProtocol; stages: MTLRenderStages); message 'useHeap:stages:';
    procedure useHeaps_count_stages(heaps: MTLHeapProtocolPtr; count: NSUInteger; stages: MTLRenderStages); message 'useHeaps:count:stages:';
    procedure executeCommandsInBuffer_withRange(indirectCommandBuffer: MTLIndirectCommandBufferProtocol; executionRange: NSRange); message 'executeCommandsInBuffer:withRange:';
    procedure executeCommandsInBuffer_indirectBuffer_indirectBufferOffset(indirectCommandbuffer: MTLIndirectCommandBufferProtocol; indirectRangeBuffer: MTLBufferProtocol; indirectBufferOffset: NSUInteger); message 'executeCommandsInBuffer:indirectBuffer:indirectBufferOffset:';
    procedure memoryBarrierWithScope_afterStages_beforeStages(scope: MTLBarrierScope; after: MTLRenderStages; before: MTLRenderStages); message 'memoryBarrierWithScope:afterStages:beforeStages:';
    procedure memoryBarrierWithResources_count_afterStages_beforeStages(resources: MTLResourceProtocolPtr; count: NSUInteger; after: MTLRenderStages; before: MTLRenderStages); message 'memoryBarrierWithResources:count:afterStages:beforeStages:';
    procedure sampleCountersInBuffer_atSampleIndex_withBarrier(sampleBuffer: MTLCounterSampleBufferProtocol; sampleIndex: NSUInteger; barrier: ObjCBOOL); message 'sampleCountersInBuffer:atSampleIndex:withBarrier:';
    procedure setColorAttachmentMap(mapping: MTLLogicalToPhysicalColorAttachmentMap); message 'setColorAttachmentMap:';
    function tileWidth: NSUInteger; message 'tileWidth';
    function tileHeight: NSUInteger; message 'tileHeight';
  end;

  MTLParallelRenderCommandEncoderProtocol = objcprotocol external name 'MTLParallelRenderCommandEncoder' (MTLCommandEncoderProtocol)
    function renderCommandEncoder: MTLRenderCommandEncoderProtocol; message 'renderCommandEncoder';
    procedure setColorStoreAction_atIndex(storeAction: MTLStoreAction; colorAttachmentIndex: NSUInteger); message 'setColorStoreAction:atIndex:';
    procedure setDepthStoreAction(storeAction: MTLStoreAction); message 'setDepthStoreAction:';
    procedure setStencilStoreAction(storeAction: MTLStoreAction); message 'setStencilStoreAction:';
    procedure setColorStoreActionOptions_atIndex(storeActionOptions: MTLStoreActionOptions; colorAttachmentIndex: NSUInteger); message 'setColorStoreActionOptions:atIndex:';
    procedure setDepthStoreActionOptions(storeActionOptions: MTLStoreActionOptions); message 'setDepthStoreActionOptions:';
    procedure setStencilStoreActionOptions(storeActionOptions: MTLStoreActionOptions); message 'setStencilStoreActionOptions:';
  end;

  MTLComputeCommandEncoderProtocol = objcprotocol external name 'MTLComputeCommandEncoder' (MTLCommandEncoderProtocol)
    procedure setComputePipelineState(state: MTLComputePipelineStateProtocol); message 'setComputePipelineState:';
    procedure setBytes_length_atIndex(bytes: pointer; length: NSUInteger; index: NSUInteger); message 'setBytes:length:atIndex:';
    procedure setBuffer_offset_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; index: NSUInteger); message 'setBuffer:offset:atIndex:';
    procedure setBufferOffset_atIndex(offset: NSUInteger; index: NSUInteger); message 'setBufferOffset:atIndex:';
    procedure setBuffers_offsets_withRange(buffers: MTLBufferProtocolPtr; offsets: NSUIntegerPtr; range: NSRange); message 'setBuffers:offsets:withRange:';
    procedure setBuffer_offset_attributeStride_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; stride: NSUInteger; index: NSUInteger); message 'setBuffer:offset:attributeStride:atIndex:';
    procedure setBuffers_offsets_attributeStrides_withRange(buffers: MTLBufferProtocolPtr; offsets: NSUIntegerPtr; strides: NSUIntegerPtr; range: NSRange); message 'setBuffers:offsets:attributeStrides:withRange:';
    procedure setBufferOffset_attributeStride_atIndex(offset: NSUInteger; stride: NSUInteger; index: NSUInteger); message 'setBufferOffset:attributeStride:atIndex:';
    procedure setBytes_length_attributeStride_atIndex(bytes: pointer; length: NSUInteger; stride: NSUInteger; index: NSUInteger); message 'setBytes:length:attributeStride:atIndex:';
    procedure setVisibleFunctionTable_atBufferIndex(visibleFunctionTable: MTLVisibleFunctionTableProtocol; bufferIndex: NSUInteger); message 'setVisibleFunctionTable:atBufferIndex:';
    procedure setVisibleFunctionTables_withBufferRange(visibleFunctionTables: MTLVisibleFunctionTableProtocolPtr; range: NSRange); message 'setVisibleFunctionTables:withBufferRange:';
    procedure setIntersectionFunctionTable_atBufferIndex(intersectionFunctionTable: MTLIntersectionFunctionTableProtocol; bufferIndex: NSUInteger); message 'setIntersectionFunctionTable:atBufferIndex:';
    procedure setIntersectionFunctionTables_withBufferRange(intersectionFunctionTables: MTLIntersectionFunctionTableProtocolPtr; range: NSRange); message 'setIntersectionFunctionTables:withBufferRange:';
    procedure setAccelerationStructure_atBufferIndex(accelerationStructure: MTLAccelerationStructureProtocol; bufferIndex: NSUInteger); message 'setAccelerationStructure:atBufferIndex:';
    procedure setTexture_atIndex(texture: MTLTextureProtocol; index: NSUInteger); message 'setTexture:atIndex:';
    procedure setTextures_withRange(textures: MTLTextureProtocolPtr; range: NSRange); message 'setTextures:withRange:';
    procedure setSamplerState_atIndex(sampler: MTLSamplerStateProtocol; index: NSUInteger); message 'setSamplerState:atIndex:';
    procedure setSamplerStates_withRange(samplers: MTLSamplerStateProtocolPtr; range: NSRange); message 'setSamplerStates:withRange:';
    procedure setSamplerState_lodMinClamp_lodMaxClamp_atIndex(sampler: MTLSamplerStateProtocol; lodMinClamp: single; lodMaxClamp: single; index: NSUInteger); message 'setSamplerState:lodMinClamp:lodMaxClamp:atIndex:';
    procedure setSamplerStates_lodMinClamps_lodMaxClamps_withRange(samplers: MTLSamplerStateProtocolPtr; lodMinClamps: psingle; lodMaxClamps: psingle; range: NSRange); message 'setSamplerStates:lodMinClamps:lodMaxClamps:withRange:';
    procedure setThreadgroupMemoryLength_atIndex(length: NSUInteger; index: NSUInteger); message 'setThreadgroupMemoryLength:atIndex:';
    procedure setImageblockWidth_height(width: NSUInteger; height: NSUInteger); message 'setImageblockWidth:height:';
    procedure setStageInRegion(region: MTLRegion); message 'setStageInRegion:';
    procedure setStageInRegionWithIndirectBuffer_indirectBufferOffset(indirectBuffer: MTLBufferProtocol; indirectBufferOffset: NSUInteger); message 'setStageInRegionWithIndirectBuffer:indirectBufferOffset:';
    procedure dispatchThreadgroups_threadsPerThreadgroup(threadgroupsPerGrid: MTLSize; threadsPerThreadgroup: MTLSize); message 'dispatchThreadgroups:threadsPerThreadgroup:';
    procedure dispatchThreadgroupsWithIndirectBuffer_indirectBufferOffset_threadsPerThreadgroup(indirectBuffer: MTLBufferProtocol; indirectBufferOffset: NSUInteger; threadsPerThreadgroup: MTLSize); message 'dispatchThreadgroupsWithIndirectBuffer:indirectBufferOffset:threadsPerThreadgroup:';
    procedure dispatchThreads_threadsPerThreadgroup(threadsPerGrid: MTLSize; threadsPerThreadgroup: MTLSize); message 'dispatchThreads:threadsPerThreadgroup:';
    procedure updateFence(fence: MTLFenceProtocol); message 'updateFence:';
    procedure waitForFence(fence: MTLFenceProtocol); message 'waitForFence:';
    procedure useResource_usage(resource: MTLResourceProtocol; usage: MTLResourceUsage); message 'useResource:usage:';
    procedure useResources_count_usage(resources: MTLResourceProtocolPtr; count: NSUInteger; usage: MTLResourceUsage); message 'useResources:count:usage:';
    procedure useHeap(heap: MTLHeapProtocol); message 'useHeap:';
    procedure useHeaps_count(heaps: MTLHeapProtocolPtr; count: NSUInteger); message 'useHeaps:count:';
    procedure executeCommandsInBuffer_withRange(indirectCommandBuffer: MTLIndirectCommandBufferProtocol; executionRange: NSRange); message 'executeCommandsInBuffer:withRange:';
    procedure executeCommandsInBuffer_indirectBuffer_indirectBufferOffset(indirectCommandbuffer: MTLIndirectCommandBufferProtocol; indirectRangeBuffer: MTLBufferProtocol; indirectBufferOffset: NSUInteger); message 'executeCommandsInBuffer:indirectBuffer:indirectBufferOffset:';
    procedure memoryBarrierWithScope(scope: MTLBarrierScope); message 'memoryBarrierWithScope:';
    procedure memoryBarrierWithResources_count(resources: MTLResourceProtocolPtr; count: NSUInteger); message 'memoryBarrierWithResources:count:';
    procedure sampleCountersInBuffer_atSampleIndex_withBarrier(sampleBuffer: MTLCounterSampleBufferProtocol; sampleIndex: NSUInteger; barrier: ObjCBOOL); message 'sampleCountersInBuffer:atSampleIndex:withBarrier:';
    function dispatchType: MTLDispatchType; message 'dispatchType';
  end;

  MTLDrawableProtocol = objcprotocol external name 'MTLDrawable' (NSObjectProtocol)
    procedure present; message 'present';
    procedure presentAtTime(presentationTime: CFTimeInterval); message 'presentAtTime:';
    procedure presentAfterMinimumDuration(duration: CFTimeInterval); message 'presentAfterMinimumDuration:';
    procedure addPresentedHandler(block: MTLDrawablePresentedHandler); message 'addPresentedHandler:';
    function presentedTime: CFTimeInterval; message 'presentedTime';
    function drawableID: NSUInteger; message 'drawableID';
  end;

  MTLCommandBufferProtocol = objcprotocol external name 'MTLCommandBuffer' (NSObjectProtocol)
    procedure enqueue; message 'enqueue';
    procedure commit; message 'commit';
    procedure addScheduledHandler(block: MTLCommandBufferHandler); message 'addScheduledHandler:';
    procedure presentDrawable(drawable: MTLDrawableProtocol); message 'presentDrawable:';
    procedure presentDrawable_atTime(drawable: MTLDrawableProtocol; presentationTime: CFTimeInterval); message 'presentDrawable:atTime:';
    procedure presentDrawable_afterMinimumDuration(drawable: MTLDrawableProtocol; duration: CFTimeInterval); message 'presentDrawable:afterMinimumDuration:';
    procedure waitUntilScheduled; message 'waitUntilScheduled';
    procedure addCompletedHandler(block: MTLCommandBufferHandler); message 'addCompletedHandler:';
    procedure waitUntilCompleted; message 'waitUntilCompleted';
    function blitCommandEncoder: MTLBlitCommandEncoderProtocol; message 'blitCommandEncoder';
    function renderCommandEncoderWithDescriptor(renderPassDescriptor: MTLRenderPassDescriptor): MTLRenderCommandEncoderProtocol; message 'renderCommandEncoderWithDescriptor:';
    function computeCommandEncoderWithDescriptor(computePassDescriptor: MTLComputePassDescriptor): MTLComputeCommandEncoderProtocol; message 'computeCommandEncoderWithDescriptor:';
    function blitCommandEncoderWithDescriptor(blitPassDescriptor: MTLBlitPassDescriptor): MTLBlitCommandEncoderProtocol; message 'blitCommandEncoderWithDescriptor:';
    function computeCommandEncoder: MTLComputeCommandEncoderProtocol; message 'computeCommandEncoder';
    function computeCommandEncoderWithDispatchType(dispatchType: MTLDispatchType): MTLComputeCommandEncoderProtocol; message 'computeCommandEncoderWithDispatchType:';
    procedure encodeWaitForEvent_value(event: MTLEventProtocol; value: cuint64); message 'encodeWaitForEvent:value:';
    procedure encodeSignalEvent_value(event: MTLEventProtocol; value: cuint64); message 'encodeSignalEvent:value:';
    function parallelRenderCommandEncoderWithDescriptor(renderPassDescriptor: MTLRenderPassDescriptor): MTLParallelRenderCommandEncoderProtocol; message 'parallelRenderCommandEncoderWithDescriptor:';
    function resourceStateCommandEncoder: MTLResourceStateCommandEncoderProtocol; message 'resourceStateCommandEncoder';
    function resourceStateCommandEncoderWithDescriptor(resourceStatePassDescriptor: MTLResourceStatePassDescriptor): MTLResourceStateCommandEncoderProtocol; message 'resourceStateCommandEncoderWithDescriptor:';
    function accelerationStructureCommandEncoder: MTLAccelerationStructureCommandEncoderProtocol; message 'accelerationStructureCommandEncoder';
    function accelerationStructureCommandEncoderWithDescriptor(descriptor: MTLAccelerationStructurePassDescriptor): MTLAccelerationStructureCommandEncoderProtocol; message 'accelerationStructureCommandEncoderWithDescriptor:';
    procedure pushDebugGroup(string_: NSString); message 'pushDebugGroup:';
    procedure popDebugGroup; message 'popDebugGroup';
    procedure useResidencySet(residencySet: MTLResidencySetProtocol); message 'useResidencySet:';
    procedure useResidencySets_count(residencySets: MTLResidencySetProtocolPtr; count: NSUInteger); message 'useResidencySets:count:';
    function device: MTLDeviceProtocol; message 'device';
    function commandQueue: MTLCommandQueueProtocol; message 'commandQueue';
    function retainedReferences: ObjCBOOL; message 'retainedReferences';
    function errorOptions: MTLCommandBufferErrorOption; message 'errorOptions';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function kernelStartTime: CFTimeInterval; message 'kernelStartTime';
    function kernelEndTime: CFTimeInterval; message 'kernelEndTime';
    function logs: MTLLogContainerProtocol; message 'logs';
    function GPUStartTime: CFTimeInterval; message 'GPUStartTime';
    function GPUEndTime: CFTimeInterval; message 'GPUEndTime';
    function status: MTLCommandBufferStatus; message 'status';
    function error: NSError; message 'error';
  end;

  MTLLogContainerProtocol = objcprotocol external name 'MTLLogContainer' (NSObjectProtocol, NSFastEnumerationProtocol)
  end;

  MTLAccelerationStructureCommandEncoderProtocol = objcprotocol external name 'MTLAccelerationStructureCommandEncoder' (MTLCommandEncoderProtocol)
    procedure buildAccelerationStructure_descriptor_scratchBuffer_scratchBufferOffset(accelerationStructure: MTLAccelerationStructureProtocol; descriptor: MTLAccelerationStructureDescriptor; scratchBuffer: MTLBufferProtocol; scratchBufferOffset: NSUInteger); message 'buildAccelerationStructure:descriptor:scratchBuffer:scratchBufferOffset:';
    procedure refitAccelerationStructure_descriptor_destination_scratchBuffer_scratchBufferOffset(sourceAccelerationStructure: MTLAccelerationStructureProtocol; descriptor: MTLAccelerationStructureDescriptor; destinationAccelerationStructure: MTLAccelerationStructureProtocol; scratchBuffer: MTLBufferProtocol; scratchBufferOffset: NSUInteger); message 'refitAccelerationStructure:descriptor:destination:scratchBuffer:scratchBufferOffset:';
    procedure refitAccelerationStructure_descriptor_destination_scratchBuffer_scratchBufferOffset_options(sourceAccelerationStructure: MTLAccelerationStructureProtocol; descriptor: MTLAccelerationStructureDescriptor; destinationAccelerationStructure: MTLAccelerationStructureProtocol; scratchBuffer: MTLBufferProtocol; scratchBufferOffset: NSUInteger; options: MTLAccelerationStructureRefitOptions); message 'refitAccelerationStructure:descriptor:destination:scratchBuffer:scratchBufferOffset:options:';
    procedure copyAccelerationStructure_toAccelerationStructure(sourceAccelerationStructure: MTLAccelerationStructureProtocol; destinationAccelerationStructure: MTLAccelerationStructureProtocol); message 'copyAccelerationStructure:toAccelerationStructure:';
    procedure writeCompactedAccelerationStructureSize_toBuffer_offset(accelerationStructure: MTLAccelerationStructureProtocol; buffer: MTLBufferProtocol; offset: NSUInteger); message 'writeCompactedAccelerationStructureSize:toBuffer:offset:';
    procedure writeCompactedAccelerationStructureSize_toBuffer_offset_sizeDataType(accelerationStructure: MTLAccelerationStructureProtocol; buffer: MTLBufferProtocol; offset: NSUInteger; sizeDataType: MTLDataType); message 'writeCompactedAccelerationStructureSize:toBuffer:offset:sizeDataType:';
    procedure copyAndCompactAccelerationStructure_toAccelerationStructure(sourceAccelerationStructure: MTLAccelerationStructureProtocol; destinationAccelerationStructure: MTLAccelerationStructureProtocol); message 'copyAndCompactAccelerationStructure:toAccelerationStructure:';
    procedure updateFence(fence: MTLFenceProtocol); message 'updateFence:';
    procedure waitForFence(fence: MTLFenceProtocol); message 'waitForFence:';
    procedure useResource_usage(resource: MTLResourceProtocol; usage: MTLResourceUsage); message 'useResource:usage:';
    procedure useResources_count_usage(resources: MTLResourceProtocolPtr; count: NSUInteger; usage: MTLResourceUsage); message 'useResources:count:usage:';
    procedure useHeap(heap: MTLHeapProtocol); message 'useHeap:';
    procedure useHeaps_count(heaps: MTLHeapProtocolPtr; count: NSUInteger); message 'useHeaps:count:';
    procedure sampleCountersInBuffer_atSampleIndex_withBarrier(sampleBuffer: MTLCounterSampleBufferProtocol; sampleIndex: NSUInteger; barrier: ObjCBOOL); message 'sampleCountersInBuffer:atSampleIndex:withBarrier:';
  end;

  MTLCommandBufferEncoderInfoProtocol = objcprotocol external name 'MTLCommandBufferEncoderInfo' (NSObjectProtocol)
    function label_: NSString; message 'label';
    function debugSignposts: NSArray; message 'debugSignposts';
    function errorState: MTLCommandEncoderErrorState; message 'errorState';
  end;

  MTL4CommandEncoderProtocol = objcprotocol external name 'MTL4CommandEncoder' (NSObjectProtocol)
    procedure barrierAfterQueueStages_beforeStages_visibilityOptions(afterQueueStages: MTLStages; beforeStages: MTLStages; visibilityOptions: MTL4VisibilityOptions); message 'barrierAfterQueueStages:beforeStages:visibilityOptions:';
    procedure barrierAfterStages_beforeQueueStages_visibilityOptions(afterStages: MTLStages; beforeQueueStages: MTLStages; visibilityOptions: MTL4VisibilityOptions); message 'barrierAfterStages:beforeQueueStages:visibilityOptions:';
    procedure barrierAfterEncoderStages_beforeEncoderStages_visibilityOptions(afterEncoderStages: MTLStages; beforeEncoderStages: MTLStages; visibilityOptions: MTL4VisibilityOptions); message 'barrierAfterEncoderStages:beforeEncoderStages:visibilityOptions:';
    procedure updateFence_afterEncoderStages(fence: MTLFenceProtocol; afterEncoderStages: MTLStages); message 'updateFence:afterEncoderStages:';
    procedure waitForFence_beforeEncoderStages(fence: MTLFenceProtocol; beforeEncoderStages: MTLStages); message 'waitForFence:beforeEncoderStages:';
    procedure insertDebugSignpost(string_: NSString); message 'insertDebugSignpost:';
    procedure pushDebugGroup(string_: NSString); message 'pushDebugGroup:';
    procedure popDebugGroup; message 'popDebugGroup';
    procedure endEncoding; message 'endEncoding';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function commandBuffer: MTL4CommandBufferProtocol; message 'commandBuffer';
  end;

  MTL4RenderCommandEncoderProtocol = objcprotocol external name 'MTL4RenderCommandEncoder' (MTL4CommandEncoderProtocol)
    procedure setColorAttachmentMap(mapping: MTLLogicalToPhysicalColorAttachmentMap); message 'setColorAttachmentMap:';
    procedure setRenderPipelineState(pipelineState: MTLRenderPipelineStateProtocol); message 'setRenderPipelineState:';
    procedure setViewport(viewport: MTLViewport); message 'setViewport:';
    procedure setViewports_count(viewports: MTLViewportPtr; count: NSUInteger); message 'setViewports:count:';
    procedure setVertexAmplificationCount_viewMappings(count: NSUInteger; viewMappings: MTLVertexAmplificationViewMappingPtr); message 'setVertexAmplificationCount:viewMappings:';
    procedure setCullMode(cullMode: MTLCullMode); message 'setCullMode:';
    procedure setDepthClipMode(depthClipMode: MTLDepthClipMode); message 'setDepthClipMode:';
    procedure setDepthBias_slopeScale_clamp(depthBias: single; slopeScale: single; clamp: single); message 'setDepthBias:slopeScale:clamp:';
    procedure setDepthTestMinBound_maxBound(minBound: single; maxBound: single); message 'setDepthTestMinBound:maxBound:';
    procedure setScissorRect(rect: MTLScissorRect); message 'setScissorRect:';
    procedure setScissorRects_count(scissorRects: MTLScissorRectPtr; count: NSUInteger); message 'setScissorRects:count:';
    procedure setTriangleFillMode(fillMode: MTLTriangleFillMode); message 'setTriangleFillMode:';
    procedure setBlendColorRed_green_blue_alpha(red: single; green: single; blue: single; alpha: single); message 'setBlendColorRed:green:blue:alpha:';
    procedure setDepthStencilState(depthStencilState: MTLDepthStencilStateProtocol); message 'setDepthStencilState:';
    procedure setStencilReferenceValue(referenceValue: cuint32); message 'setStencilReferenceValue:';
    procedure setStencilFrontReferenceValue_backReferenceValue(frontReferenceValue: cuint32; backReferenceValue: cuint32); message 'setStencilFrontReferenceValue:backReferenceValue:';
    procedure setVisibilityResultMode_offset(mode: MTLVisibilityResultMode; offset: NSUInteger); message 'setVisibilityResultMode:offset:';
    procedure setColorStoreAction_atIndex(storeAction: MTLStoreAction; colorAttachmentIndex: NSUInteger); message 'setColorStoreAction:atIndex:';
    procedure setDepthStoreAction(storeAction: MTLStoreAction); message 'setDepthStoreAction:';
    procedure setStencilStoreAction(storeAction: MTLStoreAction); message 'setStencilStoreAction:';
    procedure drawPrimitives_vertexStart_vertexCount(primitiveType: MTLPrimitiveType; vertexStart: NSUInteger; vertexCount: NSUInteger); message 'drawPrimitives:vertexStart:vertexCount:';
    procedure drawPrimitives_vertexStart_vertexCount_instanceCount(primitiveType: MTLPrimitiveType; vertexStart: NSUInteger; vertexCount: NSUInteger; instanceCount: NSUInteger); message 'drawPrimitives:vertexStart:vertexCount:instanceCount:';
    procedure drawPrimitives_vertexStart_vertexCount_instanceCount_baseInstance(primitiveType: MTLPrimitiveType; vertexStart: NSUInteger; vertexCount: NSUInteger; instanceCount: NSUInteger; baseInstance: NSUInteger); message 'drawPrimitives:vertexStart:vertexCount:instanceCount:baseInstance:';
    procedure drawIndexedPrimitives_indexCount_indexType_indexBuffer_indexBufferLength(primitiveType: MTLPrimitiveType; indexCount: NSUInteger; indexType: MTLIndexType; indexBuffer: MTLGPUAddress; indexBufferLength: NSUInteger); message 'drawIndexedPrimitives:indexCount:indexType:indexBuffer:indexBufferLength:';
    procedure drawIndexedPrimitives_indexCount_indexType_indexBuffer_indexBufferLength_instanceCount(primitiveType: MTLPrimitiveType; indexCount: NSUInteger; indexType: MTLIndexType; indexBuffer: MTLGPUAddress; indexBufferLength: NSUInteger; instanceCount: NSUInteger); message 'drawIndexedPrimitives:indexCount:indexType:indexBuffer:indexBufferLength:instanceCount:';
    procedure drawIndexedPrimitives_indexCount_indexType_indexBuffer_indexBufferLength_instanceCount_baseVertex_baseInstance(primitiveType: MTLPrimitiveType; indexCount: NSUInteger; indexType: MTLIndexType; indexBuffer: MTLGPUAddress; indexBufferLength: NSUInteger; instanceCount: NSUInteger; baseVertex: NSInteger; baseInstance: NSUInteger); message 'drawIndexedPrimitives:indexCount:indexType:indexBuffer:indexBufferLength:instanceCount:baseVertex:baseInstance:';
    procedure drawPrimitives_indirectBuffer(primitiveType: MTLPrimitiveType; indirectBuffer: MTLGPUAddress); message 'drawPrimitives:indirectBuffer:';
    procedure drawIndexedPrimitives_indexType_indexBuffer_indexBufferLength_indirectBuffer(primitiveType: MTLPrimitiveType; indexType: MTLIndexType; indexBuffer: MTLGPUAddress; indexBufferLength: NSUInteger; indirectBuffer: MTLGPUAddress); message 'drawIndexedPrimitives:indexType:indexBuffer:indexBufferLength:indirectBuffer:';
    procedure executeCommandsInBuffer_withRange(indirectCommandBuffer: MTLIndirectCommandBufferProtocol; executionRange: NSRange); message 'executeCommandsInBuffer:withRange:';
    procedure executeCommandsInBuffer_indirectBuffer(indirectCommandBuffer: MTLIndirectCommandBufferProtocol; indirectRangeBuffer: MTLGPUAddress); message 'executeCommandsInBuffer:indirectBuffer:';
    procedure setObjectThreadgroupMemoryLength_atIndex(length: NSUInteger; index: NSUInteger); message 'setObjectThreadgroupMemoryLength:atIndex:';
    procedure drawMeshThreadgroups_threadsPerObjectThreadgroup_threadsPerMeshThreadgroup(threadgroupsPerGrid: MTLSize; threadsPerObjectThreadgroup: MTLSize; threadsPerMeshThreadgroup: MTLSize); message 'drawMeshThreadgroups:threadsPerObjectThreadgroup:threadsPerMeshThreadgroup:';
    procedure drawMeshThreads_threadsPerObjectThreadgroup_threadsPerMeshThreadgroup(threadsPerGrid: MTLSize; threadsPerObjectThreadgroup: MTLSize; threadsPerMeshThreadgroup: MTLSize); message 'drawMeshThreads:threadsPerObjectThreadgroup:threadsPerMeshThreadgroup:';
    procedure drawMeshThreadgroupsWithIndirectBuffer_threadsPerObjectThreadgroup_threadsPerMeshThreadgroup(indirectBuffer: MTLGPUAddress; threadsPerObjectThreadgroup: MTLSize; threadsPerMeshThreadgroup: MTLSize); message 'drawMeshThreadgroupsWithIndirectBuffer:threadsPerObjectThreadgroup:threadsPerMeshThreadgroup:';
    procedure dispatchThreadsPerTile(threadsPerTile: MTLSize); message 'dispatchThreadsPerTile:';
    procedure setThreadgroupMemoryLength_offset_atIndex(length: NSUInteger; offset: NSUInteger; index: NSUInteger); message 'setThreadgroupMemoryLength:offset:atIndex:';
    procedure setArgumentTable_atStages(argumentTable: MTL4ArgumentTableProtocol; stages: MTLRenderStages); message 'setArgumentTable:atStages:';
    procedure setFrontFacingWinding(frontFacingWinding: MTLWinding); message 'setFrontFacingWinding:';
    procedure writeTimestampWithGranularity_afterStage_intoHeap_atIndex(granularity: MTL4TimestampGranularity; stage: MTLRenderStages; counterHeap: MTL4CounterHeapProtocol; index: NSUInteger); message 'writeTimestampWithGranularity:afterStage:intoHeap:atIndex:';
    function tileWidth: NSUInteger; message 'tileWidth';
    function tileHeight: NSUInteger; message 'tileHeight';
  end;

  MTL4ComputeCommandEncoderProtocol = objcprotocol external name 'MTL4ComputeCommandEncoder' (MTL4CommandEncoderProtocol)
    function stages: MTLStages; message 'stages';
    procedure setComputePipelineState(state: MTLComputePipelineStateProtocol); message 'setComputePipelineState:';
    procedure setThreadgroupMemoryLength_atIndex(length: NSUInteger; index: NSUInteger); message 'setThreadgroupMemoryLength:atIndex:';
    procedure setImageblockWidth_height(width: NSUInteger; height: NSUInteger); message 'setImageblockWidth:height:';
    procedure dispatchThreads_threadsPerThreadgroup(threadsPerGrid: MTLSize; threadsPerThreadgroup: MTLSize); message 'dispatchThreads:threadsPerThreadgroup:';
    procedure dispatchThreadgroups_threadsPerThreadgroup(threadgroupsPerGrid: MTLSize; threadsPerThreadgroup: MTLSize); message 'dispatchThreadgroups:threadsPerThreadgroup:';
    procedure dispatchThreadgroupsWithIndirectBuffer_threadsPerThreadgroup(indirectBuffer: MTLGPUAddress; threadsPerThreadgroup: MTLSize); message 'dispatchThreadgroupsWithIndirectBuffer:threadsPerThreadgroup:';
    procedure dispatchThreadsWithIndirectBuffer(indirectBuffer: MTLGPUAddress); message 'dispatchThreadsWithIndirectBuffer:';
    procedure executeCommandsInBuffer_withRange(indirectCommandBuffer: MTLIndirectCommandBufferProtocol; executionRange: NSRange); message 'executeCommandsInBuffer:withRange:';
    procedure executeCommandsInBuffer_indirectBuffer(indirectCommandbuffer: MTLIndirectCommandBufferProtocol; indirectRangeBuffer: MTLGPUAddress); message 'executeCommandsInBuffer:indirectBuffer:';
    procedure copyFromTexture_toTexture(sourceTexture: MTLTextureProtocol; destinationTexture: MTLTextureProtocol); message 'copyFromTexture:toTexture:';
    procedure copyFromTexture_sourceSlice_sourceLevel_toTexture_destinationSlice_destinationLevel_sliceCount_levelCount(sourceTexture: MTLTextureProtocol; sourceSlice: NSUInteger; sourceLevel: NSUInteger; destinationTexture: MTLTextureProtocol; destinationSlice: NSUInteger; destinationLevel: NSUInteger; sliceCount: NSUInteger; levelCount: NSUInteger); message 'copyFromTexture:sourceSlice:sourceLevel:toTexture:destinationSlice:destinationLevel:sliceCount:levelCount:';
    procedure copyFromTexture_sourceSlice_sourceLevel_sourceOrigin_sourceSize_toTexture_destinationSlice_destinationLevel_destinationOrigin(sourceTexture: MTLTextureProtocol; sourceSlice: NSUInteger; sourceLevel: NSUInteger; sourceOrigin: MTLOrigin; sourceSize: MTLSize; destinationTexture: MTLTextureProtocol; destinationSlice: NSUInteger; destinationLevel: NSUInteger; destinationOrigin: MTLOrigin); message 'copyFromTexture:sourceSlice:sourceLevel:sourceOrigin:sourceSize:toTexture:destinationSlice:destinationLevel:destinationOrigin:';
    procedure copyFromTexture_sourceSlice_sourceLevel_sourceOrigin_sourceSize_toBuffer_destinationOffset_destinationBytesPerImage(sourceTexture: MTLTextureProtocol; sourceSlice: NSUInteger; sourceLevel: NSUInteger; sourceOrigin: MTLOrigin; sourceSize: MTLSize; destinationBuffer: MTLBufferProtocol; destinationOffset: NSUInteger; destinationBytesPerRow: NSUInteger; destinationBytesPerImage: NSUInteger); message 'copyFromTexture:sourceSlice:sourceLevel:sourceOrigin:sourceSize:toBuffer:destinationOffset:destinationBytesPerRow:destinationBytesPerImage:';
    procedure copyFromTexture_sourceSlice_sourceLevel_sourceOrigin_sourceSize_toBuffer_destinationOffset_destinationBytesPerRow_options(sourceTexture: MTLTextureProtocol; sourceSlice: NSUInteger; sourceLevel: NSUInteger; sourceOrigin: MTLOrigin; sourceSize: MTLSize; destinationBuffer: MTLBufferProtocol; destinationOffset: NSUInteger; destinationBytesPerRow: NSUInteger; destinationBytesPerImage: NSUInteger; options: MTLBlitOption); message 'copyFromTexture:sourceSlice:sourceLevel:sourceOrigin:sourceSize:toBuffer:destinationOffset:destinationBytesPerRow:destinationBytesPerImage:options:';
    procedure copyFromBuffer_sourceOffset_toBuffer_destinationOffset_size(sourceBuffer: MTLBufferProtocol; sourceOffset: NSUInteger; destinationBuffer: MTLBufferProtocol; destinationOffset: NSUInteger; size: NSUInteger); message 'copyFromBuffer:sourceOffset:toBuffer:destinationOffset:size:';
    procedure copyFromBuffer_sourceOffset_sourceBytesPerRow_sourceBytesPerImage_sourceSize_toTexture_destinationSlice_destinationOrigin(sourceBuffer: MTLBufferProtocol; sourceOffset: NSUInteger; sourceBytesPerRow: NSUInteger; sourceBytesPerImage: NSUInteger; sourceSize: MTLSize; destinationTexture: MTLTextureProtocol; destinationSlice: NSUInteger; destinationLevel: NSUInteger; destinationOrigin: MTLOrigin); message 'copyFromBuffer:sourceOffset:sourceBytesPerRow:sourceBytesPerImage:sourceSize:toTexture:destinationSlice:destinationLevel:destinationOrigin:';
    procedure copyFromBuffer_sourceOffset_sourceBytesPerRow_sourceBytesPerImage_sourceSize_toTexture_destinationSlice_options(sourceBuffer: MTLBufferProtocol; sourceOffset: NSUInteger; sourceBytesPerRow: NSUInteger; sourceBytesPerImage: NSUInteger; sourceSize: MTLSize; destinationTexture: MTLTextureProtocol; destinationSlice: NSUInteger; destinationLevel: NSUInteger; destinationOrigin: MTLOrigin; options: MTLBlitOption); message 'copyFromBuffer:sourceOffset:sourceBytesPerRow:sourceBytesPerImage:sourceSize:toTexture:destinationSlice:destinationLevel:destinationOrigin:options:';
    procedure copyFromTensor_sourceOrigin_sourceDimensions_toTensor_destinationOrigin_destinationDimensions(sourceTensor: MTLTensorProtocol; sourceOrigin: MTLTensorExtents; sourceDimensions: MTLTensorExtents; destinationTensor: MTLTensorProtocol; destinationOrigin: MTLTensorExtents; destinationDimensions: MTLTensorExtents); message 'copyFromTensor:sourceOrigin:sourceDimensions:toTensor:destinationOrigin:destinationDimensions:';
    procedure copyFromTensor_sourceOrigin_sourceDimensions_sourcePlane_toTensor_destinationOrigin_destinationDimensions_destinationPlane(sourceTensor: MTLTensorProtocol; sourceOrigin: MTLTensorExtents; sourceDimensions: MTLTensorExtents; sourcePlane: MTLTensorPlaneType; destinationTensor: MTLTensorProtocol; destinationOrigin: MTLTensorExtents; destinationDimensions: MTLTensorExtents; destinationPlane: MTLTensorPlaneType); message 'copyFromTensor:sourceOrigin:sourceDimensions:sourcePlane:toTensor:destinationOrigin:destinationDimensions:destinationPlane:';
    procedure generateMipmapsForTexture(texture: MTLTextureProtocol); message 'generateMipmapsForTexture:';
    procedure fillBuffer_range_value(buffer: MTLBufferProtocol; range: NSRange; value: cuint8); message 'fillBuffer:range:value:';
    procedure optimizeContentsForGPUAccess(texture: MTLTextureProtocol); message 'optimizeContentsForGPUAccess:';
    procedure optimizeContentsForGPUAccess_slice_level(texture: MTLTextureProtocol; slice: NSUInteger; level: NSUInteger); message 'optimizeContentsForGPUAccess:slice:level:';
    procedure optimizeContentsForCPUAccess(texture: MTLTextureProtocol); message 'optimizeContentsForCPUAccess:';
    procedure optimizeContentsForCPUAccess_slice_level(texture: MTLTextureProtocol; slice: NSUInteger; level: NSUInteger); message 'optimizeContentsForCPUAccess:slice:level:';
    procedure resetCommandsInBuffer_withRange(buffer: MTLIndirectCommandBufferProtocol; range: NSRange); message 'resetCommandsInBuffer:withRange:';
    procedure copyIndirectCommandBuffer_sourceRange_destination_destinationIndex(source: MTLIndirectCommandBufferProtocol; sourceRange: NSRange; destination: MTLIndirectCommandBufferProtocol; destinationIndex: NSUInteger); message 'copyIndirectCommandBuffer:sourceRange:destination:destinationIndex:';
    procedure optimizeIndirectCommandBuffer_withRange(indirectCommandBuffer: MTLIndirectCommandBufferProtocol; range: NSRange); message 'optimizeIndirectCommandBuffer:withRange:';
    procedure setArgumentTable(argumentTable: MTL4ArgumentTableProtocol); message 'setArgumentTable:';
    procedure buildAccelerationStructure_descriptor_scratchBuffer(accelerationStructure: MTLAccelerationStructureProtocol; descriptor: MTL4AccelerationStructureDescriptor; scratchBuffer: MTL4BufferRange); message 'buildAccelerationStructure:descriptor:scratchBuffer:';
    procedure refitAccelerationStructure_descriptor_destination_scratchBuffer(sourceAccelerationStructure: MTLAccelerationStructureProtocol; descriptor: MTL4AccelerationStructureDescriptor; destinationAccelerationStructure: MTLAccelerationStructureProtocol; scratchBuffer: MTL4BufferRange); message 'refitAccelerationStructure:descriptor:destination:scratchBuffer:';
    procedure refitAccelerationStructure_descriptor_destination_scratchBuffer_options(sourceAccelerationStructure: MTLAccelerationStructureProtocol; descriptor: MTL4AccelerationStructureDescriptor; destinationAccelerationStructure: MTLAccelerationStructureProtocol; scratchBuffer: MTL4BufferRange; options: MTLAccelerationStructureRefitOptions); message 'refitAccelerationStructure:descriptor:destination:scratchBuffer:options:';
    procedure copyAccelerationStructure_toAccelerationStructure(sourceAccelerationStructure: MTLAccelerationStructureProtocol; destinationAccelerationStructure: MTLAccelerationStructureProtocol); message 'copyAccelerationStructure:toAccelerationStructure:';
    procedure writeCompactedAccelerationStructureSize_toBuffer(accelerationStructure: MTLAccelerationStructureProtocol; buffer: MTL4BufferRange); message 'writeCompactedAccelerationStructureSize:toBuffer:';
    procedure copyAndCompactAccelerationStructure_toAccelerationStructure(sourceAccelerationStructure: MTLAccelerationStructureProtocol; destinationAccelerationStructure: MTLAccelerationStructureProtocol); message 'copyAndCompactAccelerationStructure:toAccelerationStructure:';
    procedure writeTimestampWithGranularity_intoHeap_atIndex(granularity: MTL4TimestampGranularity; counterHeap: MTL4CounterHeapProtocol; index: NSUInteger); message 'writeTimestampWithGranularity:intoHeap:atIndex:';
  end;

  MTL4MachineLearningCommandEncoderProtocol = objcprotocol external name 'MTL4MachineLearningCommandEncoder' (MTL4CommandEncoderProtocol)
    procedure setPipelineState(pipelineState: MTL4MachineLearningPipelineStateProtocol); message 'setPipelineState:';
    procedure setArgumentTable(argumentTable: MTL4ArgumentTableProtocol); message 'setArgumentTable:';
    procedure dispatchNetworkWithIntermediatesHeap(heap: MTLHeapProtocol); message 'dispatchNetworkWithIntermediatesHeap:';
  end;

  MTL4CommitFeedbackProtocol = objcprotocol external name 'MTL4CommitFeedback' (NSObjectProtocol)
    function error: NSError; message 'error';
    function GPUStartTime: CFTimeInterval; message 'GPUStartTime';
    function GPUEndTime: CFTimeInterval; message 'GPUEndTime';
  end;

  MTLCaptureScopeProtocol = objcprotocol external name 'MTLCaptureScope' (NSObjectProtocol)
    procedure beginScope; message 'beginScope';
    procedure endScope; message 'endScope';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function device: MTLDeviceProtocol; message 'device';
    function commandQueue: MTLCommandQueueProtocol; message 'commandQueue';
    function mtl4CommandQueue: MTL4CommandQueueProtocol; message 'mtl4CommandQueue';
  end;

  MTLIndirectRenderCommandProtocol = objcprotocol external name 'MTLIndirectRenderCommand' (NSObjectProtocol)
    procedure setRenderPipelineState(pipelineState: MTLRenderPipelineStateProtocol); message 'setRenderPipelineState:';
    procedure setVertexBuffer_offset_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; index: NSUInteger); message 'setVertexBuffer:offset:atIndex:';
    procedure setFragmentBuffer_offset_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; index: NSUInteger); message 'setFragmentBuffer:offset:atIndex:';
    procedure setVertexBuffer_offset_attributeStride_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; stride: NSUInteger; index: NSUInteger); message 'setVertexBuffer:offset:attributeStride:atIndex:';
    procedure drawPatches_patchStart_patchCount_patchIndexBuffer_patchIndexBufferOffset_instanceCount_tessellationFactorBufferInstanceStride(numberOfPatchControlPoints: NSUInteger; patchStart: NSUInteger; patchCount: NSUInteger; patchIndexBuffer: MTLBufferProtocol; patchIndexBufferOffset: NSUInteger; instanceCount: NSUInteger; baseInstance: NSUInteger; buffer: MTLBufferProtocol; offset: NSUInteger; instanceStride: NSUInteger); message 'drawPatches:patchStart:patchCount:patchIndexBuffer:patchIndexBufferOffset:instanceCount:baseInstance:tessellationFactorBuffer:tessellationFactorBufferOffset:tessellationFactorBufferInstanceStride:';
    procedure drawPrimitives_vertexStart_vertexCount_instanceCount_baseInstance(primitiveType: MTLPrimitiveType; vertexStart: NSUInteger; vertexCount: NSUInteger; instanceCount: NSUInteger; baseInstance: NSUInteger); message 'drawPrimitives:vertexStart:vertexCount:instanceCount:baseInstance:';
    procedure drawIndexedPrimitives_indexCount_indexType_indexBuffer_indexBufferOffset_instanceCount_baseVertex_baseInstance(primitiveType: MTLPrimitiveType; indexCount: NSUInteger; indexType: MTLIndexType; indexBuffer: MTLBufferProtocol; indexBufferOffset: NSUInteger; instanceCount: NSUInteger; baseVertex: NSInteger; baseInstance: NSUInteger); message 'drawIndexedPrimitives:indexCount:indexType:indexBuffer:indexBufferOffset:instanceCount:baseVertex:baseInstance:';
    procedure setObjectThreadgroupMemoryLength_atIndex(length: NSUInteger; index: NSUInteger); message 'setObjectThreadgroupMemoryLength:atIndex:';
    procedure setObjectBuffer_offset_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; index: NSUInteger); message 'setObjectBuffer:offset:atIndex:';
    procedure setMeshBuffer_offset_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; index: NSUInteger); message 'setMeshBuffer:offset:atIndex:';
    procedure drawMeshThreadgroups_threadsPerObjectThreadgroup_threadsPerMeshThreadgroup(threadgroupsPerGrid: MTLSize; threadsPerObjectThreadgroup: MTLSize; threadsPerMeshThreadgroup: MTLSize); message 'drawMeshThreadgroups:threadsPerObjectThreadgroup:threadsPerMeshThreadgroup:';
    procedure drawMeshThreads_threadsPerObjectThreadgroup_threadsPerMeshThreadgroup(threadsPerGrid: MTLSize; threadsPerObjectThreadgroup: MTLSize; threadsPerMeshThreadgroup: MTLSize); message 'drawMeshThreads:threadsPerObjectThreadgroup:threadsPerMeshThreadgroup:';
    procedure setBarrier; message 'setBarrier';
    procedure clearBarrier; message 'clearBarrier';
    procedure setDepthStencilState(depthStencilState: MTLDepthStencilStateProtocol); message 'setDepthStencilState:';
    procedure setDepthBias_slopeScale_clamp(depthBias: single; slopeScale: single; clamp: single); message 'setDepthBias:slopeScale:clamp:';
    procedure setDepthClipMode(depthClipMode: MTLDepthClipMode); message 'setDepthClipMode:';
    procedure setCullMode(cullMode: MTLCullMode); message 'setCullMode:';
    procedure setFrontFacingWinding(frontFacingWinding: MTLWinding); message 'setFrontFacingWinding:';
    procedure setTriangleFillMode(fillMode: MTLTriangleFillMode); message 'setTriangleFillMode:';
    procedure reset; message 'reset';
  end;

  MTLIndirectComputeCommandProtocol = objcprotocol external name 'MTLIndirectComputeCommand' (NSObjectProtocol)
    procedure setComputePipelineState(pipelineState: MTLComputePipelineStateProtocol); message 'setComputePipelineState:';
    procedure setKernelBuffer_offset_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; index: NSUInteger); message 'setKernelBuffer:offset:atIndex:';
    procedure setKernelBuffer_offset_attributeStride_atIndex(buffer: MTLBufferProtocol; offset: NSUInteger; stride: NSUInteger; index: NSUInteger); message 'setKernelBuffer:offset:attributeStride:atIndex:';
    procedure concurrentDispatchThreadgroups_threadsPerThreadgroup(threadgroupsPerGrid: MTLSize; threadsPerThreadgroup: MTLSize); message 'concurrentDispatchThreadgroups:threadsPerThreadgroup:';
    procedure concurrentDispatchThreads_threadsPerThreadgroup(threadsPerGrid: MTLSize; threadsPerThreadgroup: MTLSize); message 'concurrentDispatchThreads:threadsPerThreadgroup:';
    procedure setBarrier; message 'setBarrier';
    procedure clearBarrier; message 'clearBarrier';
    procedure setImageblockWidth_height(width: NSUInteger; height: NSUInteger); message 'setImageblockWidth:height:';
    procedure reset; message 'reset';
    procedure setThreadgroupMemoryLength_atIndex(length: NSUInteger; index: NSUInteger); message 'setThreadgroupMemoryLength:atIndex:';
    procedure setStageInRegion(region: MTLRegion); message 'setStageInRegion:';
  end;

  MTLFunctionLogDebugLocationProtocol = objcprotocol external name 'MTLFunctionLogDebugLocation' (NSObjectProtocol)
    function functionName: NSString; message 'functionName';
    function URL: NSURL; message 'URL';
    function line: NSUInteger; message 'line';
    function column: NSUInteger; message 'column';
  end;

  MTLFunctionLogProtocol = objcprotocol external name 'MTLFunctionLog' (NSObjectProtocol)
    function type_: MTLFunctionLogType; message 'type';
    function encoderLabel: NSString; message 'encoderLabel';
    function function_: MTLFunctionProtocol; message 'function';
    function debugLocation: MTLFunctionLogDebugLocationProtocol; message 'debugLocation';
  end;

  MTLFunctionStitchingAttributeProtocol = objcprotocol external name 'MTLFunctionStitchingAttribute' (NSObjectProtocol)
  end;

  MTLFunctionStitchingNodeProtocol = objcprotocol external name 'MTLFunctionStitchingNode' (NSObjectProtocol, NSCopyingProtocol)
  end;

  MTLIOCommandBufferProtocol = objcprotocol external name 'MTLIOCommandBuffer' (NSObjectProtocol)
    procedure addCompletedHandler(block: MTLIOCommandBufferHandler); message 'addCompletedHandler:';
    procedure loadBytes_size_sourceHandle_sourceHandleOffset(pointer: pointer; size: NSUInteger; sourceHandle: MTLIOFileHandleProtocol; sourceHandleOffset: NSUInteger); message 'loadBytes:size:sourceHandle:sourceHandleOffset:';
    procedure loadBuffer_offset_size_sourceHandle_sourceHandleOffset(buffer: MTLBufferProtocol; offset: NSUInteger; size: NSUInteger; sourceHandle: MTLIOFileHandleProtocol; sourceHandleOffset: NSUInteger); message 'loadBuffer:offset:size:sourceHandle:sourceHandleOffset:';
    procedure loadTexture_slice_level_size_sourceBytesPerRow_sourceBytesPerImage_destinationOrigin_sourceHandle_sourceHandleOffset(texture: MTLTextureProtocol; slice: NSUInteger; level: NSUInteger; size: MTLSize; sourceBytesPerRow: NSUInteger; sourceBytesPerImage: NSUInteger; destinationOrigin: MTLOrigin; sourceHandle: MTLIOFileHandleProtocol; sourceHandleOffset: NSUInteger); message 'loadTexture:slice:level:size:sourceBytesPerRow:sourceBytesPerImage:destinationOrigin:sourceHandle:sourceHandleOffset:';
    procedure copyStatusToBuffer_offset(buffer: MTLBufferProtocol; offset: NSUInteger); message 'copyStatusToBuffer:offset:';
    procedure commit; message 'commit';
    procedure waitUntilCompleted; message 'waitUntilCompleted';
    procedure tryCancel; message 'tryCancel';
    procedure addBarrier; message 'addBarrier';
    procedure pushDebugGroup(string_: NSString); message 'pushDebugGroup:';
    procedure popDebugGroup; message 'popDebugGroup';
    procedure enqueue; message 'enqueue';
    procedure waitForEvent_value(event: MTLSharedEventProtocol; value: cuint64); message 'waitForEvent:value:';
    procedure signalEvent_value(event: MTLSharedEventProtocol; value: cuint64); message 'signalEvent:value:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function status: MTLIOStatus; message 'status';
    function error: NSError; message 'error';
  end;

  MTLIOScratchBufferProtocol = objcprotocol external name 'MTLIOScratchBuffer' (NSObjectProtocol)
    function buffer: MTLBufferProtocol; message 'buffer';
  end;

  MTLIOScratchBufferAllocatorProtocol = objcprotocol external name 'MTLIOScratchBufferAllocator' (NSObjectProtocol)
    function newScratchBufferWithMinimumSize(minimumSize: NSUInteger): MTLIOScratchBufferProtocol; message 'newScratchBufferWithMinimumSize:';
  end;

  CAMetalDrawableProtocol = objcprotocol external name 'CAMetalDrawable' (MTLDrawableProtocol)
    function texture: MTLTextureProtocol; message 'texture';
    function layer: CAMetalLayer; message 'layer';
  end;

  CAMetalDisplayLinkDelegateProtocol = objcprotocol external name 'CAMetalDisplayLinkDelegate'
    procedure metalDisplayLink_needsUpdate(link: CAMetalDisplayLink; update: CAMetalDisplayLinkUpdate); message 'metalDisplayLink:needsUpdate:';
  end;

  MTLTensorExtents = objcclass external (NSObject, NSCopyingProtocol)
    function initWithRank_values(rank_: NSUInteger; values: NSIntegerPtr): id; message 'initWithRank:values:';
    function extentAtDimensionIndex(dimensionIndex: NSUInteger): NSInteger; message 'extentAtDimensionIndex:';
    function rank: NSUInteger; message 'rank';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLTensorAuxiliaryPlaneDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function dataType: MTLTensorDataType; message 'dataType';
    procedure setDataType(newValue: MTLTensorDataType); message 'setDataType:';
    function blockFactors: MTLTensorExtents; message 'blockFactors';
    procedure setBlockFactors(newValue: MTLTensorExtents); message 'setBlockFactors:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLTensorAuxiliaryPlaneDescriptorMap = objcclass external (NSObject, NSCopyingProtocol)
    procedure setDescriptor_forPlane(descriptor: MTLTensorAuxiliaryPlaneDescriptor; plane: MTLTensorPlaneType); message 'setDescriptor:forPlane:';
    function descriptorForPlane(plane: MTLTensorPlaneType): MTLTensorAuxiliaryPlaneDescriptor; message 'descriptorForPlane:';
    procedure reset; message 'reset';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLTensorDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function dimensions: MTLTensorExtents; message 'dimensions';
    procedure setDimensions(newValue: MTLTensorExtents); message 'setDimensions:';
    function strides: MTLTensorExtents; message 'strides';
    procedure setStrides(newValue: MTLTensorExtents); message 'setStrides:';
    function dataType: MTLTensorDataType; message 'dataType';
    procedure setDataType(newValue: MTLTensorDataType); message 'setDataType:';
    function usage: MTLTensorUsage; message 'usage';
    procedure setUsage(newValue: MTLTensorUsage); message 'setUsage:';
    function auxiliaryPlanes: MTLTensorAuxiliaryPlaneDescriptorMap; message 'auxiliaryPlanes';
    procedure setAuxiliaryPlanes(newValue: MTLTensorAuxiliaryPlaneDescriptorMap); message 'setAuxiliaryPlanes:';
    function resourceOptions: MTLResourceOptions; message 'resourceOptions';
    procedure setResourceOptions(newValue: MTLResourceOptions); message 'setResourceOptions:';
    function cpuCacheMode: MTLCPUCacheMode; message 'cpuCacheMode';
    procedure setCpuCacheMode(newValue: MTLCPUCacheMode); message 'setCpuCacheMode:';
    function storageMode: MTLStorageMode; message 'storageMode';
    procedure setStorageMode(newValue: MTLStorageMode); message 'setStorageMode:';
    function hazardTrackingMode: MTLHazardTrackingMode; message 'hazardTrackingMode';
    procedure setHazardTrackingMode(newValue: MTLHazardTrackingMode); message 'setHazardTrackingMode:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLTensorBufferAttachments = objcclass external (NSObject, NSCopyingProtocol)
    procedure setBuffer_offset_forPlane(buffer: MTLBufferProtocol; offset: NSUInteger; plane: MTLTensorPlaneType); message 'setBuffer:offset:forPlane:';
    function bufferForPlane(plane: MTLTensorPlaneType): MTLBufferProtocol; message 'bufferForPlane:';
    function offsetForPlane(plane: MTLTensorPlaneType): NSUInteger; message 'offsetForPlane:';
    procedure reset; message 'reset';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLTextureDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    class function texture2DDescriptorWithPixelFormat_width_height_mipmapped(pixelFormat_: MTLPixelFormat; width_: NSUInteger; height_: NSUInteger; mipmapped: ObjCBOOL): MTLTextureDescriptor; message 'texture2DDescriptorWithPixelFormat:width:height:mipmapped:';
    class function textureCubeDescriptorWithPixelFormat_size_mipmapped(pixelFormat_: MTLPixelFormat; size: NSUInteger; mipmapped: ObjCBOOL): MTLTextureDescriptor; message 'textureCubeDescriptorWithPixelFormat:size:mipmapped:';
    class function textureBufferDescriptorWithPixelFormat_width_resourceOptions_usage(pixelFormat_: MTLPixelFormat; width_: NSUInteger; resourceOptions_: MTLResourceOptions; usage_: MTLTextureUsage): MTLTextureDescriptor; message 'textureBufferDescriptorWithPixelFormat:width:resourceOptions:usage:';
    function textureType: MTLTextureType; message 'textureType';
    procedure setTextureType(newValue: MTLTextureType); message 'setTextureType:';
    function pixelFormat: MTLPixelFormat; message 'pixelFormat';
    procedure setPixelFormat(newValue: MTLPixelFormat); message 'setPixelFormat:';
    function width: NSUInteger; message 'width';
    procedure setWidth(newValue: NSUInteger); message 'setWidth:';
    function height: NSUInteger; message 'height';
    procedure setHeight(newValue: NSUInteger); message 'setHeight:';
    function depth: NSUInteger; message 'depth';
    procedure setDepth(newValue: NSUInteger); message 'setDepth:';
    function mipmapLevelCount: NSUInteger; message 'mipmapLevelCount';
    procedure setMipmapLevelCount(newValue: NSUInteger); message 'setMipmapLevelCount:';
    function sampleCount: NSUInteger; message 'sampleCount';
    procedure setSampleCount(newValue: NSUInteger); message 'setSampleCount:';
    function arrayLength: NSUInteger; message 'arrayLength';
    procedure setArrayLength(newValue: NSUInteger); message 'setArrayLength:';
    function resourceOptions: MTLResourceOptions; message 'resourceOptions';
    procedure setResourceOptions(newValue: MTLResourceOptions); message 'setResourceOptions:';
    function cpuCacheMode: MTLCPUCacheMode; message 'cpuCacheMode';
    procedure setCpuCacheMode(newValue: MTLCPUCacheMode); message 'setCpuCacheMode:';
    function storageMode: MTLStorageMode; message 'storageMode';
    procedure setStorageMode(newValue: MTLStorageMode); message 'setStorageMode:';
    function hazardTrackingMode: MTLHazardTrackingMode; message 'hazardTrackingMode';
    procedure setHazardTrackingMode(newValue: MTLHazardTrackingMode); message 'setHazardTrackingMode:';
    function usage: MTLTextureUsage; message 'usage';
    procedure setUsage(newValue: MTLTextureUsage); message 'setUsage:';
    function allowGPUOptimizedContents: ObjCBOOL; message 'allowGPUOptimizedContents';
    procedure setAllowGPUOptimizedContents(newValue: ObjCBOOL); message 'setAllowGPUOptimizedContents:';
    function compressionType: MTLTextureCompressionType; message 'compressionType';
    procedure setCompressionType(newValue: MTLTextureCompressionType); message 'setCompressionType:';
    function swizzle: MTLTextureSwizzleChannels; message 'swizzle';
    procedure setSwizzle(newValue: MTLTextureSwizzleChannels); message 'setSwizzle:';
    function placementSparsePageSize: MTLSparsePageSize; message 'placementSparsePageSize';
    procedure setPlacementSparsePageSize(newValue: MTLSparsePageSize); message 'setPlacementSparsePageSize:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLSharedTextureHandle = objcclass external (NSObject, NSSecureCodingProtocol)
    function device: MTLDeviceProtocol; message 'device';
    function label_: NSString; message 'label';
    procedure encodeWithCoder(aCoder: NSCoder); message 'encodeWithCoder:';
    function initWithCoder(aDecoder: NSCoder): id; message 'initWithCoder:';
    class function supportsSecureCoding: ObjCBOOL; message 'supportsSecureCoding';
  end;

  MTLTextureViewDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function pixelFormat: MTLPixelFormat; message 'pixelFormat';
    procedure setPixelFormat(newValue: MTLPixelFormat); message 'setPixelFormat:';
    function textureType: MTLTextureType; message 'textureType';
    procedure setTextureType(newValue: MTLTextureType); message 'setTextureType:';
    function levelRange: NSRange; message 'levelRange';
    procedure setLevelRange(newValue: NSRange); message 'setLevelRange:';
    function sliceRange: NSRange; message 'sliceRange';
    procedure setSliceRange(newValue: NSRange); message 'setSliceRange:';
    function swizzle: MTLTextureSwizzleChannels; message 'swizzle';
    procedure setSwizzle(newValue: MTLTextureSwizzleChannels); message 'setSwizzle:';
    function minLOD: single; message 'minLOD';
    procedure setMinLOD(newValue: single); message 'setMinLOD:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLArgument = objcclass external (NSObject)
    function name: NSString; message 'name';
    function type_: MTLArgumentType; message 'type';
    function access: MTLBindingAccess; message 'access';
    function index: NSUInteger; message 'index';
    function isActive: ObjCBOOL; message 'isActive';
    function bufferAlignment: NSUInteger; message 'bufferAlignment';
    function bufferDataSize: NSUInteger; message 'bufferDataSize';
    function bufferDataType: MTLDataType; message 'bufferDataType';
    function bufferStructType: MTLStructType; message 'bufferStructType';
    function bufferPointerType: MTLPointerType; message 'bufferPointerType';
    function threadgroupMemoryAlignment: NSUInteger; message 'threadgroupMemoryAlignment';
    function threadgroupMemoryDataSize: NSUInteger; message 'threadgroupMemoryDataSize';
    function textureType: MTLTextureType; message 'textureType';
    function textureDataType: MTLDataType; message 'textureDataType';
    function isDepthTexture: ObjCBOOL; message 'isDepthTexture';
    function arrayLength: NSUInteger; message 'arrayLength';
  end;

  MTLType = objcclass external (NSObject)
    function dataType: MTLDataType; message 'dataType';
  end;

  MTLStructType = objcclass external (MTLType)
    function memberByName(name: NSString): MTLStructMember; message 'memberByName:';
    function members: NSArray; message 'members';
  end;

  MTLArrayType = objcclass external (MTLType)
    function elementStructType: MTLStructType; message 'elementStructType';
    function elementArrayType: MTLArrayType; message 'elementArrayType';
    function elementTextureReferenceType: MTLTextureReferenceType; message 'elementTextureReferenceType';
    function elementPointerType: MTLPointerType; message 'elementPointerType';
    function elementTensorReferenceType: MTLTensorReferenceType; message 'elementTensorReferenceType';
    function elementType: MTLDataType; message 'elementType';
    function arrayLength: NSUInteger; message 'arrayLength';
    function stride: NSUInteger; message 'stride';
    function argumentIndexStride: NSUInteger; message 'argumentIndexStride';
  end;

  MTLTextureReferenceType = objcclass external (MTLType)
    function textureDataType: MTLDataType; message 'textureDataType';
    function textureType: MTLTextureType; message 'textureType';
    function access: MTLBindingAccess; message 'access';
    function isDepthTexture: ObjCBOOL; message 'isDepthTexture';
  end;

  MTLPointerType = objcclass external (MTLType)
    function elementStructType: MTLStructType; message 'elementStructType';
    function elementArrayType: MTLArrayType; message 'elementArrayType';
    function elementType: MTLDataType; message 'elementType';
    function access: MTLBindingAccess; message 'access';
    function alignment: NSUInteger; message 'alignment';
    function dataSize: NSUInteger; message 'dataSize';
    function elementIsArgumentBuffer: ObjCBOOL; message 'elementIsArgumentBuffer';
  end;

  MTLTensorReferenceType = objcclass external (MTLType)
    function tensorDataType: MTLTensorDataType; message 'tensorDataType';
    function indexType: MTLDataType; message 'indexType';
    function dimensions: MTLTensorExtents; message 'dimensions';
    function auxiliaryPlanes: NSArray; message 'auxiliaryPlanes';
    function access: MTLBindingAccess; message 'access';
  end;

  MTLStructMember = objcclass external (NSObject)
    function structType: MTLStructType; message 'structType';
    function arrayType: MTLArrayType; message 'arrayType';
    function textureReferenceType: MTLTextureReferenceType; message 'textureReferenceType';
    function pointerType: MTLPointerType; message 'pointerType';
    function tensorReferenceType: MTLTensorReferenceType; message 'tensorReferenceType';
    function name: NSString; message 'name';
    function offset: NSUInteger; message 'offset';
    function dataType: MTLDataType; message 'dataType';
    function argumentIndex: NSUInteger; message 'argumentIndex';
  end;

  MTLTensorAuxiliaryPlaneType = objcclass external (NSObject)
    function dataType: MTLTensorDataType; message 'dataType';
    function blockFactors: MTLTensorExtents; message 'blockFactors';
    function planeType: MTLTensorPlaneType; message 'planeType';
  end;

  MTLFunctionConstantValues = objcclass external (NSObject, NSCopyingProtocol)
    procedure setConstantValue_type_atIndex(value: pointer; type_: MTLDataType; index: NSUInteger); message 'setConstantValue:type:atIndex:';
    procedure setConstantValues_type_withRange(values: pointer; type_: MTLDataType; range: NSRange); message 'setConstantValues:type:withRange:';
    procedure setConstantValue_type_withName(value: pointer; type_: MTLDataType; name: NSString); message 'setConstantValue:type:withName:';
    procedure reset; message 'reset';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLFunctionDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    class function functionDescriptor: MTLFunctionDescriptor; message 'functionDescriptor';
    function name: NSString; message 'name';
    procedure setName(newValue: NSString); message 'setName:';
    function specializedName: NSString; message 'specializedName';
    procedure setSpecializedName(newValue: NSString); message 'setSpecializedName:';
    function constantValues: MTLFunctionConstantValues; message 'constantValues';
    procedure setConstantValues(newValue: MTLFunctionConstantValues); message 'setConstantValues:';
    function options: MTLFunctionOptions; message 'options';
    procedure setOptions(newValue: MTLFunctionOptions); message 'setOptions:';
    function binaryArchives: NSArray; message 'binaryArchives';
    procedure setBinaryArchives(newValue: NSArray); message 'setBinaryArchives:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLIntersectionFunctionDescriptor = objcclass external (MTLFunctionDescriptor, NSCopyingProtocol)
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLCompileOptions = objcclass external (NSObject, NSCopyingProtocol)
    function preprocessorMacros: NSDictionary; message 'preprocessorMacros';
    procedure setPreprocessorMacros(newValue: NSDictionary); message 'setPreprocessorMacros:';
    function fastMathEnabled: ObjCBOOL; message 'fastMathEnabled';
    procedure setFastMathEnabled(newValue: ObjCBOOL); message 'setFastMathEnabled:';
    function mathMode: MTLMathMode; message 'mathMode';
    procedure setMathMode(newValue: MTLMathMode); message 'setMathMode:';
    function mathFloatingPointFunctions: MTLMathFloatingPointFunctions; message 'mathFloatingPointFunctions';
    procedure setMathFloatingPointFunctions(newValue: MTLMathFloatingPointFunctions); message 'setMathFloatingPointFunctions:';
    function languageVersion: MTLLanguageVersion; message 'languageVersion';
    procedure setLanguageVersion(newValue: MTLLanguageVersion); message 'setLanguageVersion:';
    function libraryType: MTLLibraryType; message 'libraryType';
    procedure setLibraryType(newValue: MTLLibraryType); message 'setLibraryType:';
    function installName: NSString; message 'installName';
    procedure setInstallName(newValue: NSString); message 'setInstallName:';
    function libraries: NSArray; message 'libraries';
    procedure setLibraries(newValue: NSArray); message 'setLibraries:';
    function preserveInvariance: ObjCBOOL; message 'preserveInvariance';
    procedure setPreserveInvariance(newValue: ObjCBOOL); message 'setPreserveInvariance:';
    function optimizationLevel: MTLLibraryOptimizationLevel; message 'optimizationLevel';
    procedure setOptimizationLevel(newValue: MTLLibraryOptimizationLevel); message 'setOptimizationLevel:';
    function compileSymbolVisibility: MTLCompileSymbolVisibility; message 'compileSymbolVisibility';
    procedure setCompileSymbolVisibility(newValue: MTLCompileSymbolVisibility); message 'setCompileSymbolVisibility:';
    function allowReferencingUndefinedSymbols: ObjCBOOL; message 'allowReferencingUndefinedSymbols';
    procedure setAllowReferencingUndefinedSymbols(newValue: ObjCBOOL); message 'setAllowReferencingUndefinedSymbols:';
    function maxTotalThreadsPerThreadgroup: NSUInteger; message 'maxTotalThreadsPerThreadgroup';
    procedure setMaxTotalThreadsPerThreadgroup(newValue: NSUInteger); message 'setMaxTotalThreadsPerThreadgroup:';
    function requiredThreadsPerThreadgroup: MTLSize; message 'requiredThreadsPerThreadgroup';
    procedure setRequiredThreadsPerThreadgroup(newValue: MTLSize); message 'setRequiredThreadsPerThreadgroup:';
    function enableLogging: ObjCBOOL; message 'enableLogging';
    procedure setEnableLogging(newValue: ObjCBOOL); message 'setEnableLogging:';
    function floatingPointConversionRoundingMode: MTLFloatingPointConversionRoundingMode; message 'floatingPointConversionRoundingMode';
    procedure setFloatingPointConversionRoundingMode(newValue: MTLFloatingPointConversionRoundingMode); message 'setFloatingPointConversionRoundingMode:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLRenderPipelineReflection = objcclass external (NSObject)
    function vertexBindings: NSArray; message 'vertexBindings';
    function fragmentBindings: NSArray; message 'fragmentBindings';
    function tileBindings: NSArray; message 'tileBindings';
    function objectBindings: NSArray; message 'objectBindings';
    function meshBindings: NSArray; message 'meshBindings';
    function vertexArguments: NSArray; message 'vertexArguments';
    function fragmentArguments: NSArray; message 'fragmentArguments';
    function tileArguments: NSArray; message 'tileArguments';
  end;

  MTLComputePipelineReflection = objcclass external (NSObject)
    function bindings: NSArray; message 'bindings';
    function arguments: NSArray; message 'arguments';
  end;

  MTLVertexAttribute = objcclass external (NSObject)
    function name: NSString; message 'name';
    function attributeIndex: NSUInteger; message 'attributeIndex';
    function attributeType: MTLDataType; message 'attributeType';
    function isActive: ObjCBOOL; message 'isActive';
    function isPatchData: ObjCBOOL; message 'isPatchData';
    function isPatchControlPointData: ObjCBOOL; message 'isPatchControlPointData';
  end;

  MTLAttribute = objcclass external (NSObject)
    function name: NSString; message 'name';
    function attributeIndex: NSUInteger; message 'attributeIndex';
    function attributeType: MTLDataType; message 'attributeType';
    function isActive: ObjCBOOL; message 'isActive';
    function isPatchData: ObjCBOOL; message 'isPatchData';
    function isPatchControlPointData: ObjCBOOL; message 'isPatchControlPointData';
  end;

  MTLFunctionConstant = objcclass external (NSObject)
    function name: NSString; message 'name';
    function type_: MTLDataType; message 'type';
    function index: NSUInteger; message 'index';
    function required: ObjCBOOL; message 'required';
  end;

  MTLFunctionReflection = objcclass external (NSObject)
    function bindings: NSArray; message 'bindings';
    function userAnnotation: NSString; message 'userAnnotation';
  end;

  MTLCounterSampleBufferDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function counterSet: MTLCounterSetProtocol; message 'counterSet';
    procedure setCounterSet(newValue: MTLCounterSetProtocol); message 'setCounterSet:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function storageMode: MTLStorageMode; message 'storageMode';
    procedure setStorageMode(newValue: MTLStorageMode); message 'setStorageMode:';
    function sampleCount: NSUInteger; message 'sampleCount';
    procedure setSampleCount(newValue: NSUInteger); message 'setSampleCount:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4LibraryDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function source: NSString; message 'source';
    procedure setSource(newValue: NSString); message 'setSource:';
    function options: MTLCompileOptions; message 'options';
    procedure setOptions(newValue: MTLCompileOptions); message 'setOptions:';
    function name: NSString; message 'name';
    procedure setName(newValue: NSString); message 'setName:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4FunctionDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4PipelineDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function options: MTL4PipelineOptions; message 'options';
    procedure setOptions(newValue: MTL4PipelineOptions); message 'setOptions:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4RenderPipelineDescriptor = objcclass external (MTL4PipelineDescriptor)
    procedure reset; message 'reset';
    function vertexFunctionDescriptor: MTL4FunctionDescriptor; message 'vertexFunctionDescriptor';
    procedure setVertexFunctionDescriptor(newValue: MTL4FunctionDescriptor); message 'setVertexFunctionDescriptor:';
    function fragmentFunctionDescriptor: MTL4FunctionDescriptor; message 'fragmentFunctionDescriptor';
    procedure setFragmentFunctionDescriptor(newValue: MTL4FunctionDescriptor); message 'setFragmentFunctionDescriptor:';
    function vertexDescriptor: MTLVertexDescriptor; message 'vertexDescriptor';
    procedure setVertexDescriptor(newValue: MTLVertexDescriptor); message 'setVertexDescriptor:';
    function rasterSampleCount: NSUInteger; message 'rasterSampleCount';
    procedure setRasterSampleCount(newValue: NSUInteger); message 'setRasterSampleCount:';
    function alphaToCoverageState: MTL4AlphaToCoverageState; message 'alphaToCoverageState';
    procedure setAlphaToCoverageState(newValue: MTL4AlphaToCoverageState); message 'setAlphaToCoverageState:';
    function alphaToOneState: MTL4AlphaToOneState; message 'alphaToOneState';
    procedure setAlphaToOneState(newValue: MTL4AlphaToOneState); message 'setAlphaToOneState:';
    function isRasterizationEnabled: ObjCBOOL; message 'isRasterizationEnabled';
    procedure setRasterizationEnabled(newValue: ObjCBOOL); message 'setRasterizationEnabled:';
    function maxVertexAmplificationCount: NSUInteger; message 'maxVertexAmplificationCount';
    procedure setMaxVertexAmplificationCount(newValue: NSUInteger); message 'setMaxVertexAmplificationCount:';
    function colorAttachments: MTL4RenderPipelineColorAttachmentDescriptorArray; message 'colorAttachments';
    function inputPrimitiveTopology: MTLPrimitiveTopologyClass; message 'inputPrimitiveTopology';
    procedure setInputPrimitiveTopology(newValue: MTLPrimitiveTopologyClass); message 'setInputPrimitiveTopology:';
    function vertexStaticLinkingDescriptor: MTL4StaticLinkingDescriptor; message 'vertexStaticLinkingDescriptor';
    procedure setVertexStaticLinkingDescriptor(newValue: MTL4StaticLinkingDescriptor); message 'setVertexStaticLinkingDescriptor:';
    function fragmentStaticLinkingDescriptor: MTL4StaticLinkingDescriptor; message 'fragmentStaticLinkingDescriptor';
    procedure setFragmentStaticLinkingDescriptor(newValue: MTL4StaticLinkingDescriptor); message 'setFragmentStaticLinkingDescriptor:';
    function supportVertexBinaryLinking: ObjCBOOL; message 'supportVertexBinaryLinking';
    procedure setSupportVertexBinaryLinking(newValue: ObjCBOOL); message 'setSupportVertexBinaryLinking:';
    function supportFragmentBinaryLinking: ObjCBOOL; message 'supportFragmentBinaryLinking';
    procedure setSupportFragmentBinaryLinking(newValue: ObjCBOOL); message 'setSupportFragmentBinaryLinking:';
    function colorAttachmentMappingState: MTL4LogicalToPhysicalColorAttachmentMappingState; message 'colorAttachmentMappingState';
    procedure setColorAttachmentMappingState(newValue: MTL4LogicalToPhysicalColorAttachmentMappingState); message 'setColorAttachmentMappingState:';
    function supportIndirectCommandBuffers: MTL4IndirectCommandBufferSupportState; message 'supportIndirectCommandBuffers';
    procedure setSupportIndirectCommandBuffers(newValue: MTL4IndirectCommandBufferSupportState); message 'setSupportIndirectCommandBuffers:';
  end;

  MTL4ComputePipelineDescriptor = objcclass external (MTL4PipelineDescriptor)
    procedure reset; message 'reset';
    function computeFunctionDescriptor: MTL4FunctionDescriptor; message 'computeFunctionDescriptor';
    procedure setComputeFunctionDescriptor(newValue: MTL4FunctionDescriptor); message 'setComputeFunctionDescriptor:';
    function threadGroupSizeIsMultipleOfThreadExecutionWidth: ObjCBOOL; message 'threadGroupSizeIsMultipleOfThreadExecutionWidth';
    procedure setThreadGroupSizeIsMultipleOfThreadExecutionWidth(newValue: ObjCBOOL); message 'setThreadGroupSizeIsMultipleOfThreadExecutionWidth:';
    function maxTotalThreadsPerThreadgroup: NSUInteger; message 'maxTotalThreadsPerThreadgroup';
    procedure setMaxTotalThreadsPerThreadgroup(newValue: NSUInteger); message 'setMaxTotalThreadsPerThreadgroup:';
    function requiredThreadsPerThreadgroup: MTLSize; message 'requiredThreadsPerThreadgroup';
    procedure setRequiredThreadsPerThreadgroup(newValue: MTLSize); message 'setRequiredThreadsPerThreadgroup:';
    function supportBinaryLinking: ObjCBOOL; message 'supportBinaryLinking';
    procedure setSupportBinaryLinking(newValue: ObjCBOOL); message 'setSupportBinaryLinking:';
    function staticLinkingDescriptor: MTL4StaticLinkingDescriptor; message 'staticLinkingDescriptor';
    procedure setStaticLinkingDescriptor(newValue: MTL4StaticLinkingDescriptor); message 'setStaticLinkingDescriptor:';
    function supportIndirectCommandBuffers: MTL4IndirectCommandBufferSupportState; message 'supportIndirectCommandBuffers';
    procedure setSupportIndirectCommandBuffers(newValue: MTL4IndirectCommandBufferSupportState); message 'setSupportIndirectCommandBuffers:';
    function forwardProgressUsage: MTLForwardProgressUsage; message 'forwardProgressUsage';
    procedure setForwardProgressUsage(newValue: MTLForwardProgressUsage); message 'setForwardProgressUsage:';
    function contentionRelief: MTLContentionRelief; message 'contentionRelief';
    procedure setContentionRelief(newValue: MTLContentionRelief); message 'setContentionRelief:';
    function optimizeForPersistentKernel: ObjCBOOL; message 'optimizeForPersistentKernel';
    procedure setOptimizeForPersistentKernel(newValue: ObjCBOOL); message 'setOptimizeForPersistentKernel:';
  end;

  MTL4MachineLearningPipelineDescriptor = objcclass external (MTL4PipelineDescriptor)
    procedure setInputDimensions_atBufferIndex(dimensions: MTLTensorExtents; bufferIndex: NSInteger); message 'setInputDimensions:atBufferIndex:';
    procedure setInputDimensions_withRange(dimensions: NSArray; range: NSRange); message 'setInputDimensions:withRange:';
    function inputDimensionsAtBufferIndex(bufferIndex: NSInteger): MTLTensorExtents; message 'inputDimensionsAtBufferIndex:';
    procedure reset; message 'reset';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function machineLearningFunctionDescriptor: MTL4FunctionDescriptor; message 'machineLearningFunctionDescriptor';
    procedure setMachineLearningFunctionDescriptor(newValue: MTL4FunctionDescriptor); message 'setMachineLearningFunctionDescriptor:';
  end;

  MTL4BinaryFunctionDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function name: NSString; message 'name';
    procedure setName(newValue: NSString); message 'setName:';
    function functionDescriptor: MTL4FunctionDescriptor; message 'functionDescriptor';
    procedure setFunctionDescriptor(newValue: MTL4FunctionDescriptor); message 'setFunctionDescriptor:';
    function options: MTL4BinaryFunctionOptions; message 'options';
    procedure setOptions(newValue: MTL4BinaryFunctionOptions); message 'setOptions:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4PipelineStageDynamicLinkingDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function maxCallStackDepth: NSUInteger; message 'maxCallStackDepth';
    procedure setMaxCallStackDepth(newValue: NSUInteger); message 'setMaxCallStackDepth:';
    function binaryLinkedFunctions: NSArray; message 'binaryLinkedFunctions';
    procedure setBinaryLinkedFunctions(newValue: NSArray); message 'setBinaryLinkedFunctions:';
    function preloadedLibraries: NSArray; message 'preloadedLibraries';
    procedure setPreloadedLibraries(newValue: NSArray); message 'setPreloadedLibraries:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4RenderPipelineDynamicLinkingDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function vertexLinkingDescriptor: MTL4PipelineStageDynamicLinkingDescriptor; message 'vertexLinkingDescriptor';
    function fragmentLinkingDescriptor: MTL4PipelineStageDynamicLinkingDescriptor; message 'fragmentLinkingDescriptor';
    function tileLinkingDescriptor: MTL4PipelineStageDynamicLinkingDescriptor; message 'tileLinkingDescriptor';
    function objectLinkingDescriptor: MTL4PipelineStageDynamicLinkingDescriptor; message 'objectLinkingDescriptor';
    function meshLinkingDescriptor: MTL4PipelineStageDynamicLinkingDescriptor; message 'meshLinkingDescriptor';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4CompilerDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function pipelineDataSetSerializer: MTL4PipelineDataSetSerializerProtocol; message 'pipelineDataSetSerializer';
    procedure setPipelineDataSetSerializer(newValue: MTL4PipelineDataSetSerializerProtocol); message 'setPipelineDataSetSerializer:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4CompilerTaskOptions = objcclass external (NSObject, NSCopyingProtocol)
    function lookupArchives: NSArray; message 'lookupArchives';
    procedure setLookupArchives(newValue: NSArray); message 'setLookupArchives:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4CounterHeapDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function type_: MTL4CounterHeapType; message 'type';
    procedure setType(newValue: MTL4CounterHeapType); message 'setType:';
    function count: NSUInteger; message 'count';
    procedure setCount(newValue: NSUInteger); message 'setCount:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLRasterizationRateLayerDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function init: id; message 'init';
    function initWithSampleCount(sampleCount_: MTLSize): id; message 'initWithSampleCount:';
    function initWithSampleCount_horizontal_vertical(sampleCount_: MTLSize; horizontal_: psingle; vertical_: psingle): id; message 'initWithSampleCount:horizontal:vertical:';
    function sampleCount: MTLSize; message 'sampleCount';
    function maxSampleCount: MTLSize; message 'maxSampleCount';
    function horizontalSampleStorage: psingle; message 'horizontalSampleStorage';
    function verticalSampleStorage: psingle; message 'verticalSampleStorage';
    function horizontal: MTLRasterizationRateSampleArray; message 'horizontal';
    function vertical: MTLRasterizationRateSampleArray; message 'vertical';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLRasterizationRateMapDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    class function rasterizationRateMapDescriptorWithScreenSize(screenSize_: MTLSize): MTLRasterizationRateMapDescriptor; message 'rasterizationRateMapDescriptorWithScreenSize:';
    class function rasterizationRateMapDescriptorWithScreenSize_layer(screenSize_: MTLSize; layer: MTLRasterizationRateLayerDescriptor): MTLRasterizationRateMapDescriptor; message 'rasterizationRateMapDescriptorWithScreenSize:layer:';
    class function rasterizationRateMapDescriptorWithScreenSize_layerCount_layers(screenSize_: MTLSize; layerCount_: NSUInteger; layers_: MTLRasterizationRateLayerDescriptorPtr): MTLRasterizationRateMapDescriptor; message 'rasterizationRateMapDescriptorWithScreenSize:layerCount:layers:';
    function layerAtIndex(layerIndex: NSUInteger): MTLRasterizationRateLayerDescriptor; message 'layerAtIndex:';
    procedure setLayer_atIndex(layer: MTLRasterizationRateLayerDescriptor; layerIndex: NSUInteger); message 'setLayer:atIndex:';
    function layers: MTLRasterizationRateLayerArray; message 'layers';
    function screenSize: MTLSize; message 'screenSize';
    procedure setScreenSize(newValue: MTLSize); message 'setScreenSize:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function layerCount: NSUInteger; message 'layerCount';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLTileRenderPipelineDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    procedure reset; message 'reset';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function tileFunction: MTLFunctionProtocol; message 'tileFunction';
    procedure setTileFunction(newValue: MTLFunctionProtocol); message 'setTileFunction:';
    function rasterSampleCount: NSUInteger; message 'rasterSampleCount';
    procedure setRasterSampleCount(newValue: NSUInteger); message 'setRasterSampleCount:';
    function colorAttachments: MTLTileRenderPipelineColorAttachmentDescriptorArray; message 'colorAttachments';
    function threadgroupSizeMatchesTileSize: ObjCBOOL; message 'threadgroupSizeMatchesTileSize';
    procedure setThreadgroupSizeMatchesTileSize(newValue: ObjCBOOL); message 'setThreadgroupSizeMatchesTileSize:';
    function tileBuffers: MTLPipelineBufferDescriptorArray; message 'tileBuffers';
    function maxTotalThreadsPerThreadgroup: NSUInteger; message 'maxTotalThreadsPerThreadgroup';
    procedure setMaxTotalThreadsPerThreadgroup(newValue: NSUInteger); message 'setMaxTotalThreadsPerThreadgroup:';
    function binaryArchives: NSArray; message 'binaryArchives';
    procedure setBinaryArchives(newValue: NSArray); message 'setBinaryArchives:';
    function preloadedLibraries: NSArray; message 'preloadedLibraries';
    procedure setPreloadedLibraries(newValue: NSArray); message 'setPreloadedLibraries:';
    function linkedFunctions: MTLLinkedFunctions; message 'linkedFunctions';
    procedure setLinkedFunctions(newValue: MTLLinkedFunctions); message 'setLinkedFunctions:';
    function supportAddingBinaryFunctions: ObjCBOOL; message 'supportAddingBinaryFunctions';
    procedure setSupportAddingBinaryFunctions(newValue: ObjCBOOL); message 'setSupportAddingBinaryFunctions:';
    function maxCallStackDepth: NSUInteger; message 'maxCallStackDepth';
    procedure setMaxCallStackDepth(newValue: NSUInteger); message 'setMaxCallStackDepth:';
    function shaderValidation: MTLShaderValidation; message 'shaderValidation';
    procedure setShaderValidation(newValue: MTLShaderValidation); message 'setShaderValidation:';
    function requiredThreadsPerThreadgroup: MTLSize; message 'requiredThreadsPerThreadgroup';
    procedure setRequiredThreadsPerThreadgroup(newValue: MTLSize); message 'setRequiredThreadsPerThreadgroup:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLMeshRenderPipelineDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    procedure reset; message 'reset';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function objectFunction: MTLFunctionProtocol; message 'objectFunction';
    procedure setObjectFunction(newValue: MTLFunctionProtocol); message 'setObjectFunction:';
    function meshFunction: MTLFunctionProtocol; message 'meshFunction';
    procedure setMeshFunction(newValue: MTLFunctionProtocol); message 'setMeshFunction:';
    function fragmentFunction: MTLFunctionProtocol; message 'fragmentFunction';
    procedure setFragmentFunction(newValue: MTLFunctionProtocol); message 'setFragmentFunction:';
    function maxTotalThreadsPerObjectThreadgroup: NSUInteger; message 'maxTotalThreadsPerObjectThreadgroup';
    procedure setMaxTotalThreadsPerObjectThreadgroup(newValue: NSUInteger); message 'setMaxTotalThreadsPerObjectThreadgroup:';
    function maxTotalThreadsPerMeshThreadgroup: NSUInteger; message 'maxTotalThreadsPerMeshThreadgroup';
    procedure setMaxTotalThreadsPerMeshThreadgroup(newValue: NSUInteger); message 'setMaxTotalThreadsPerMeshThreadgroup:';
    function objectThreadgroupSizeIsMultipleOfThreadExecutionWidth: ObjCBOOL; message 'objectThreadgroupSizeIsMultipleOfThreadExecutionWidth';
    procedure setObjectThreadgroupSizeIsMultipleOfThreadExecutionWidth(newValue: ObjCBOOL); message 'setObjectThreadgroupSizeIsMultipleOfThreadExecutionWidth:';
    function meshThreadgroupSizeIsMultipleOfThreadExecutionWidth: ObjCBOOL; message 'meshThreadgroupSizeIsMultipleOfThreadExecutionWidth';
    procedure setMeshThreadgroupSizeIsMultipleOfThreadExecutionWidth(newValue: ObjCBOOL); message 'setMeshThreadgroupSizeIsMultipleOfThreadExecutionWidth:';
    function payloadMemoryLength: NSUInteger; message 'payloadMemoryLength';
    procedure setPayloadMemoryLength(newValue: NSUInteger); message 'setPayloadMemoryLength:';
    function maxTotalThreadgroupsPerMeshGrid: NSUInteger; message 'maxTotalThreadgroupsPerMeshGrid';
    procedure setMaxTotalThreadgroupsPerMeshGrid(newValue: NSUInteger); message 'setMaxTotalThreadgroupsPerMeshGrid:';
    function objectBuffers: MTLPipelineBufferDescriptorArray; message 'objectBuffers';
    function meshBuffers: MTLPipelineBufferDescriptorArray; message 'meshBuffers';
    function fragmentBuffers: MTLPipelineBufferDescriptorArray; message 'fragmentBuffers';
    function rasterSampleCount: NSUInteger; message 'rasterSampleCount';
    procedure setRasterSampleCount(newValue: NSUInteger); message 'setRasterSampleCount:';
    function isAlphaToCoverageEnabled: ObjCBOOL; message 'isAlphaToCoverageEnabled';
    procedure setAlphaToCoverageEnabled(newValue: ObjCBOOL); message 'setAlphaToCoverageEnabled:';
    function isAlphaToOneEnabled: ObjCBOOL; message 'isAlphaToOneEnabled';
    procedure setAlphaToOneEnabled(newValue: ObjCBOOL); message 'setAlphaToOneEnabled:';
    function isRasterizationEnabled: ObjCBOOL; message 'isRasterizationEnabled';
    procedure setRasterizationEnabled(newValue: ObjCBOOL); message 'setRasterizationEnabled:';
    function maxVertexAmplificationCount: NSUInteger; message 'maxVertexAmplificationCount';
    procedure setMaxVertexAmplificationCount(newValue: NSUInteger); message 'setMaxVertexAmplificationCount:';
    function colorAttachments: MTLRenderPipelineColorAttachmentDescriptorArray; message 'colorAttachments';
    function depthAttachmentPixelFormat: MTLPixelFormat; message 'depthAttachmentPixelFormat';
    procedure setDepthAttachmentPixelFormat(newValue: MTLPixelFormat); message 'setDepthAttachmentPixelFormat:';
    function stencilAttachmentPixelFormat: MTLPixelFormat; message 'stencilAttachmentPixelFormat';
    procedure setStencilAttachmentPixelFormat(newValue: MTLPixelFormat); message 'setStencilAttachmentPixelFormat:';
    function supportIndirectCommandBuffers: ObjCBOOL; message 'supportIndirectCommandBuffers';
    procedure setSupportIndirectCommandBuffers(newValue: ObjCBOOL); message 'setSupportIndirectCommandBuffers:';
    function binaryArchives: NSArray; message 'binaryArchives';
    procedure setBinaryArchives(newValue: NSArray); message 'setBinaryArchives:';
    function objectLinkedFunctions: MTLLinkedFunctions; message 'objectLinkedFunctions';
    procedure setObjectLinkedFunctions(newValue: MTLLinkedFunctions); message 'setObjectLinkedFunctions:';
    function meshLinkedFunctions: MTLLinkedFunctions; message 'meshLinkedFunctions';
    procedure setMeshLinkedFunctions(newValue: MTLLinkedFunctions); message 'setMeshLinkedFunctions:';
    function fragmentLinkedFunctions: MTLLinkedFunctions; message 'fragmentLinkedFunctions';
    procedure setFragmentLinkedFunctions(newValue: MTLLinkedFunctions); message 'setFragmentLinkedFunctions:';
    function shaderValidation: MTLShaderValidation; message 'shaderValidation';
    procedure setShaderValidation(newValue: MTLShaderValidation); message 'setShaderValidation:';
    function requiredThreadsPerObjectThreadgroup: MTLSize; message 'requiredThreadsPerObjectThreadgroup';
    procedure setRequiredThreadsPerObjectThreadgroup(newValue: MTLSize); message 'setRequiredThreadsPerObjectThreadgroup:';
    function requiredThreadsPerMeshThreadgroup: MTLSize; message 'requiredThreadsPerMeshThreadgroup';
    procedure setRequiredThreadsPerMeshThreadgroup(newValue: MTLSize); message 'setRequiredThreadsPerMeshThreadgroup:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLSamplerDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function minFilter: MTLSamplerMinMagFilter; message 'minFilter';
    procedure setMinFilter(newValue: MTLSamplerMinMagFilter); message 'setMinFilter:';
    function magFilter: MTLSamplerMinMagFilter; message 'magFilter';
    procedure setMagFilter(newValue: MTLSamplerMinMagFilter); message 'setMagFilter:';
    function mipFilter: MTLSamplerMipFilter; message 'mipFilter';
    procedure setMipFilter(newValue: MTLSamplerMipFilter); message 'setMipFilter:';
    function maxAnisotropy: NSUInteger; message 'maxAnisotropy';
    procedure setMaxAnisotropy(newValue: NSUInteger); message 'setMaxAnisotropy:';
    function sAddressMode: MTLSamplerAddressMode; message 'sAddressMode';
    procedure setSAddressMode(newValue: MTLSamplerAddressMode); message 'setSAddressMode:';
    function tAddressMode: MTLSamplerAddressMode; message 'tAddressMode';
    procedure setTAddressMode(newValue: MTLSamplerAddressMode); message 'setTAddressMode:';
    function rAddressMode: MTLSamplerAddressMode; message 'rAddressMode';
    procedure setRAddressMode(newValue: MTLSamplerAddressMode); message 'setRAddressMode:';
    function borderColor: MTLSamplerBorderColor; message 'borderColor';
    procedure setBorderColor(newValue: MTLSamplerBorderColor); message 'setBorderColor:';
    function reductionMode: MTLSamplerReductionMode; message 'reductionMode';
    procedure setReductionMode(newValue: MTLSamplerReductionMode); message 'setReductionMode:';
    function normalizedCoordinates: ObjCBOOL; message 'normalizedCoordinates';
    procedure setNormalizedCoordinates(newValue: ObjCBOOL); message 'setNormalizedCoordinates:';
    function lodMinClamp: single; message 'lodMinClamp';
    procedure setLodMinClamp(newValue: single); message 'setLodMinClamp:';
    function lodMaxClamp: single; message 'lodMaxClamp';
    procedure setLodMaxClamp(newValue: single); message 'setLodMaxClamp:';
    function lodAverage: ObjCBOOL; message 'lodAverage';
    procedure setLodAverage(newValue: ObjCBOOL); message 'setLodAverage:';
    function lodBias: single; message 'lodBias';
    procedure setLodBias(newValue: single); message 'setLodBias:';
    function compareFunction: MTLCompareFunction; message 'compareFunction';
    procedure setCompareFunction(newValue: MTLCompareFunction); message 'setCompareFunction:';
    function supportArgumentBuffers: ObjCBOOL; message 'supportArgumentBuffers';
    procedure setSupportArgumentBuffers(newValue: ObjCBOOL); message 'setSupportArgumentBuffers:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLRenderPipelineColorAttachmentDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function pixelFormat: MTLPixelFormat; message 'pixelFormat';
    procedure setPixelFormat(newValue: MTLPixelFormat); message 'setPixelFormat:';
    function isBlendingEnabled: ObjCBOOL; message 'isBlendingEnabled';
    procedure setBlendingEnabled(newValue: ObjCBOOL); message 'setBlendingEnabled:';
    function sourceRGBBlendFactor: MTLBlendFactor; message 'sourceRGBBlendFactor';
    procedure setSourceRGBBlendFactor(newValue: MTLBlendFactor); message 'setSourceRGBBlendFactor:';
    function destinationRGBBlendFactor: MTLBlendFactor; message 'destinationRGBBlendFactor';
    procedure setDestinationRGBBlendFactor(newValue: MTLBlendFactor); message 'setDestinationRGBBlendFactor:';
    function rgbBlendOperation: MTLBlendOperation; message 'rgbBlendOperation';
    procedure setRgbBlendOperation(newValue: MTLBlendOperation); message 'setRgbBlendOperation:';
    function sourceAlphaBlendFactor: MTLBlendFactor; message 'sourceAlphaBlendFactor';
    procedure setSourceAlphaBlendFactor(newValue: MTLBlendFactor); message 'setSourceAlphaBlendFactor:';
    function destinationAlphaBlendFactor: MTLBlendFactor; message 'destinationAlphaBlendFactor';
    procedure setDestinationAlphaBlendFactor(newValue: MTLBlendFactor); message 'setDestinationAlphaBlendFactor:';
    function alphaBlendOperation: MTLBlendOperation; message 'alphaBlendOperation';
    procedure setAlphaBlendOperation(newValue: MTLBlendOperation); message 'setAlphaBlendOperation:';
    function writeMask: MTLColorWriteMask; message 'writeMask';
    procedure setWriteMask(newValue: MTLColorWriteMask); message 'setWriteMask:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLDepthStencilDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function depthCompareFunction: MTLCompareFunction; message 'depthCompareFunction';
    procedure setDepthCompareFunction(newValue: MTLCompareFunction); message 'setDepthCompareFunction:';
    function isDepthWriteEnabled: ObjCBOOL; message 'isDepthWriteEnabled';
    procedure setDepthWriteEnabled(newValue: ObjCBOOL); message 'setDepthWriteEnabled:';
    function frontFaceStencil: MTLStencilDescriptor; message 'frontFaceStencil';
    procedure setFrontFaceStencil(newValue: MTLStencilDescriptor); message 'setFrontFaceStencil:';
    function backFaceStencil: MTLStencilDescriptor; message 'backFaceStencil';
    procedure setBackFaceStencil(newValue: MTLStencilDescriptor); message 'setBackFaceStencil:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLRenderPipelineDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    procedure reset; message 'reset';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function vertexFunction: MTLFunctionProtocol; message 'vertexFunction';
    procedure setVertexFunction(newValue: MTLFunctionProtocol); message 'setVertexFunction:';
    function fragmentFunction: MTLFunctionProtocol; message 'fragmentFunction';
    procedure setFragmentFunction(newValue: MTLFunctionProtocol); message 'setFragmentFunction:';
    function vertexDescriptor: MTLVertexDescriptor; message 'vertexDescriptor';
    procedure setVertexDescriptor(newValue: MTLVertexDescriptor); message 'setVertexDescriptor:';
    function sampleCount: NSUInteger; message 'sampleCount';
    procedure setSampleCount(newValue: NSUInteger); message 'setSampleCount:';
    function rasterSampleCount: NSUInteger; message 'rasterSampleCount';
    procedure setRasterSampleCount(newValue: NSUInteger); message 'setRasterSampleCount:';
    function isAlphaToCoverageEnabled: ObjCBOOL; message 'isAlphaToCoverageEnabled';
    procedure setAlphaToCoverageEnabled(newValue: ObjCBOOL); message 'setAlphaToCoverageEnabled:';
    function isAlphaToOneEnabled: ObjCBOOL; message 'isAlphaToOneEnabled';
    procedure setAlphaToOneEnabled(newValue: ObjCBOOL); message 'setAlphaToOneEnabled:';
    function isRasterizationEnabled: ObjCBOOL; message 'isRasterizationEnabled';
    procedure setRasterizationEnabled(newValue: ObjCBOOL); message 'setRasterizationEnabled:';
    function maxVertexAmplificationCount: NSUInteger; message 'maxVertexAmplificationCount';
    procedure setMaxVertexAmplificationCount(newValue: NSUInteger); message 'setMaxVertexAmplificationCount:';
    function colorAttachments: MTLRenderPipelineColorAttachmentDescriptorArray; message 'colorAttachments';
    function depthAttachmentPixelFormat: MTLPixelFormat; message 'depthAttachmentPixelFormat';
    procedure setDepthAttachmentPixelFormat(newValue: MTLPixelFormat); message 'setDepthAttachmentPixelFormat:';
    function stencilAttachmentPixelFormat: MTLPixelFormat; message 'stencilAttachmentPixelFormat';
    procedure setStencilAttachmentPixelFormat(newValue: MTLPixelFormat); message 'setStencilAttachmentPixelFormat:';
    function inputPrimitiveTopology: MTLPrimitiveTopologyClass; message 'inputPrimitiveTopology';
    procedure setInputPrimitiveTopology(newValue: MTLPrimitiveTopologyClass); message 'setInputPrimitiveTopology:';
    function tessellationPartitionMode: MTLTessellationPartitionMode; message 'tessellationPartitionMode';
    procedure setTessellationPartitionMode(newValue: MTLTessellationPartitionMode); message 'setTessellationPartitionMode:';
    function maxTessellationFactor: NSUInteger; message 'maxTessellationFactor';
    procedure setMaxTessellationFactor(newValue: NSUInteger); message 'setMaxTessellationFactor:';
    function isTessellationFactorScaleEnabled: ObjCBOOL; message 'isTessellationFactorScaleEnabled';
    procedure setTessellationFactorScaleEnabled(newValue: ObjCBOOL); message 'setTessellationFactorScaleEnabled:';
    function tessellationFactorFormat: MTLTessellationFactorFormat; message 'tessellationFactorFormat';
    procedure setTessellationFactorFormat(newValue: MTLTessellationFactorFormat); message 'setTessellationFactorFormat:';
    function tessellationControlPointIndexType: MTLTessellationControlPointIndexType; message 'tessellationControlPointIndexType';
    procedure setTessellationControlPointIndexType(newValue: MTLTessellationControlPointIndexType); message 'setTessellationControlPointIndexType:';
    function tessellationFactorStepFunction: MTLTessellationFactorStepFunction; message 'tessellationFactorStepFunction';
    procedure setTessellationFactorStepFunction(newValue: MTLTessellationFactorStepFunction); message 'setTessellationFactorStepFunction:';
    function tessellationOutputWindingOrder: MTLWinding; message 'tessellationOutputWindingOrder';
    procedure setTessellationOutputWindingOrder(newValue: MTLWinding); message 'setTessellationOutputWindingOrder:';
    function vertexBuffers: MTLPipelineBufferDescriptorArray; message 'vertexBuffers';
    function fragmentBuffers: MTLPipelineBufferDescriptorArray; message 'fragmentBuffers';
    function supportIndirectCommandBuffers: ObjCBOOL; message 'supportIndirectCommandBuffers';
    procedure setSupportIndirectCommandBuffers(newValue: ObjCBOOL); message 'setSupportIndirectCommandBuffers:';
    function binaryArchives: NSArray; message 'binaryArchives';
    procedure setBinaryArchives(newValue: NSArray); message 'setBinaryArchives:';
    function vertexPreloadedLibraries: NSArray; message 'vertexPreloadedLibraries';
    procedure setVertexPreloadedLibraries(newValue: NSArray); message 'setVertexPreloadedLibraries:';
    function fragmentPreloadedLibraries: NSArray; message 'fragmentPreloadedLibraries';
    procedure setFragmentPreloadedLibraries(newValue: NSArray); message 'setFragmentPreloadedLibraries:';
    function vertexLinkedFunctions: MTLLinkedFunctions; message 'vertexLinkedFunctions';
    procedure setVertexLinkedFunctions(newValue: MTLLinkedFunctions); message 'setVertexLinkedFunctions:';
    function fragmentLinkedFunctions: MTLLinkedFunctions; message 'fragmentLinkedFunctions';
    procedure setFragmentLinkedFunctions(newValue: MTLLinkedFunctions); message 'setFragmentLinkedFunctions:';
    function supportAddingVertexBinaryFunctions: ObjCBOOL; message 'supportAddingVertexBinaryFunctions';
    procedure setSupportAddingVertexBinaryFunctions(newValue: ObjCBOOL); message 'setSupportAddingVertexBinaryFunctions:';
    function supportAddingFragmentBinaryFunctions: ObjCBOOL; message 'supportAddingFragmentBinaryFunctions';
    procedure setSupportAddingFragmentBinaryFunctions(newValue: ObjCBOOL); message 'setSupportAddingFragmentBinaryFunctions:';
    function maxVertexCallStackDepth: NSUInteger; message 'maxVertexCallStackDepth';
    procedure setMaxVertexCallStackDepth(newValue: NSUInteger); message 'setMaxVertexCallStackDepth:';
    function maxFragmentCallStackDepth: NSUInteger; message 'maxFragmentCallStackDepth';
    procedure setMaxFragmentCallStackDepth(newValue: NSUInteger); message 'setMaxFragmentCallStackDepth:';
    function shaderValidation: MTLShaderValidation; message 'shaderValidation';
    procedure setShaderValidation(newValue: MTLShaderValidation); message 'setShaderValidation:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLRenderPassDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    class function renderPassDescriptor: MTLRenderPassDescriptor; message 'renderPassDescriptor';
    procedure setSamplePositions_count(positions: MTLSamplePositionPtr; count: NSUInteger); message 'setSamplePositions:count:';
    function getSamplePositions_count(positions: MTLSamplePositionPtr; count: NSUInteger): NSUInteger; message 'getSamplePositions:count:';
    function colorAttachments: MTLRenderPassColorAttachmentDescriptorArray; message 'colorAttachments';
    function depthAttachment: MTLRenderPassDepthAttachmentDescriptor; message 'depthAttachment';
    procedure setDepthAttachment(newValue: MTLRenderPassDepthAttachmentDescriptor); message 'setDepthAttachment:';
    function stencilAttachment: MTLRenderPassStencilAttachmentDescriptor; message 'stencilAttachment';
    procedure setStencilAttachment(newValue: MTLRenderPassStencilAttachmentDescriptor); message 'setStencilAttachment:';
    function visibilityResultBuffer: MTLBufferProtocol; message 'visibilityResultBuffer';
    procedure setVisibilityResultBuffer(newValue: MTLBufferProtocol); message 'setVisibilityResultBuffer:';
    function renderTargetArrayLength: NSUInteger; message 'renderTargetArrayLength';
    procedure setRenderTargetArrayLength(newValue: NSUInteger); message 'setRenderTargetArrayLength:';
    function imageblockSampleLength: NSUInteger; message 'imageblockSampleLength';
    procedure setImageblockSampleLength(newValue: NSUInteger); message 'setImageblockSampleLength:';
    function threadgroupMemoryLength: NSUInteger; message 'threadgroupMemoryLength';
    procedure setThreadgroupMemoryLength(newValue: NSUInteger); message 'setThreadgroupMemoryLength:';
    function tileWidth: NSUInteger; message 'tileWidth';
    procedure setTileWidth(newValue: NSUInteger); message 'setTileWidth:';
    function tileHeight: NSUInteger; message 'tileHeight';
    procedure setTileHeight(newValue: NSUInteger); message 'setTileHeight:';
    function defaultRasterSampleCount: NSUInteger; message 'defaultRasterSampleCount';
    procedure setDefaultRasterSampleCount(newValue: NSUInteger); message 'setDefaultRasterSampleCount:';
    function renderTargetWidth: NSUInteger; message 'renderTargetWidth';
    procedure setRenderTargetWidth(newValue: NSUInteger); message 'setRenderTargetWidth:';
    function renderTargetHeight: NSUInteger; message 'renderTargetHeight';
    procedure setRenderTargetHeight(newValue: NSUInteger); message 'setRenderTargetHeight:';
    function rasterizationRateMap: MTLRasterizationRateMapProtocol; message 'rasterizationRateMap';
    procedure setRasterizationRateMap(newValue: MTLRasterizationRateMapProtocol); message 'setRasterizationRateMap:';
    function sampleBufferAttachments: MTLRenderPassSampleBufferAttachmentDescriptorArray; message 'sampleBufferAttachments';
    function visibilityResultType: MTLVisibilityResultType; message 'visibilityResultType';
    procedure setVisibilityResultType(newValue: MTLVisibilityResultType); message 'setVisibilityResultType:';
    function supportColorAttachmentMapping: ObjCBOOL; message 'supportColorAttachmentMapping';
    procedure setSupportColorAttachmentMapping(newValue: ObjCBOOL); message 'setSupportColorAttachmentMapping:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLComputePassDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    class function computePassDescriptor: MTLComputePassDescriptor; message 'computePassDescriptor';
    function dispatchType: MTLDispatchType; message 'dispatchType';
    procedure setDispatchType(newValue: MTLDispatchType); message 'setDispatchType:';
    function sampleBufferAttachments: MTLComputePassSampleBufferAttachmentDescriptorArray; message 'sampleBufferAttachments';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLBlitPassDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    class function blitPassDescriptor: MTLBlitPassDescriptor; message 'blitPassDescriptor';
    function sampleBufferAttachments: MTLBlitPassSampleBufferAttachmentDescriptorArray; message 'sampleBufferAttachments';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLComputePipelineDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    procedure reset; message 'reset';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function computeFunction: MTLFunctionProtocol; message 'computeFunction';
    procedure setComputeFunction(newValue: MTLFunctionProtocol); message 'setComputeFunction:';
    function threadGroupSizeIsMultipleOfThreadExecutionWidth: ObjCBOOL; message 'threadGroupSizeIsMultipleOfThreadExecutionWidth';
    procedure setThreadGroupSizeIsMultipleOfThreadExecutionWidth(newValue: ObjCBOOL); message 'setThreadGroupSizeIsMultipleOfThreadExecutionWidth:';
    function maxTotalThreadsPerThreadgroup: NSUInteger; message 'maxTotalThreadsPerThreadgroup';
    procedure setMaxTotalThreadsPerThreadgroup(newValue: NSUInteger); message 'setMaxTotalThreadsPerThreadgroup:';
    function stageInputDescriptor: MTLStageInputOutputDescriptor; message 'stageInputDescriptor';
    procedure setStageInputDescriptor(newValue: MTLStageInputOutputDescriptor); message 'setStageInputDescriptor:';
    function buffers: MTLPipelineBufferDescriptorArray; message 'buffers';
    function supportIndirectCommandBuffers: ObjCBOOL; message 'supportIndirectCommandBuffers';
    procedure setSupportIndirectCommandBuffers(newValue: ObjCBOOL); message 'setSupportIndirectCommandBuffers:';
    function insertLibraries: NSArray; message 'insertLibraries';
    procedure setInsertLibraries(newValue: NSArray); message 'setInsertLibraries:';
    function preloadedLibraries: NSArray; message 'preloadedLibraries';
    procedure setPreloadedLibraries(newValue: NSArray); message 'setPreloadedLibraries:';
    function binaryArchives: NSArray; message 'binaryArchives';
    procedure setBinaryArchives(newValue: NSArray); message 'setBinaryArchives:';
    function linkedFunctions: MTLLinkedFunctions; message 'linkedFunctions';
    procedure setLinkedFunctions(newValue: MTLLinkedFunctions); message 'setLinkedFunctions:';
    function supportAddingBinaryFunctions: ObjCBOOL; message 'supportAddingBinaryFunctions';
    procedure setSupportAddingBinaryFunctions(newValue: ObjCBOOL); message 'setSupportAddingBinaryFunctions:';
    function maxCallStackDepth: NSUInteger; message 'maxCallStackDepth';
    procedure setMaxCallStackDepth(newValue: NSUInteger); message 'setMaxCallStackDepth:';
    function shaderValidation: MTLShaderValidation; message 'shaderValidation';
    procedure setShaderValidation(newValue: MTLShaderValidation); message 'setShaderValidation:';
    function requiredThreadsPerThreadgroup: MTLSize; message 'requiredThreadsPerThreadgroup';
    procedure setRequiredThreadsPerThreadgroup(newValue: MTLSize); message 'setRequiredThreadsPerThreadgroup:';
    function forwardProgressUsage: MTLForwardProgressUsage; message 'forwardProgressUsage';
    procedure setForwardProgressUsage(newValue: MTLForwardProgressUsage); message 'setForwardProgressUsage:';
    function contentionRelief: MTLContentionRelief; message 'contentionRelief';
    procedure setContentionRelief(newValue: MTLContentionRelief); message 'setContentionRelief:';
    function optimizeForPersistentKernel: ObjCBOOL; message 'optimizeForPersistentKernel';
    procedure setOptimizeForPersistentKernel(newValue: ObjCBOOL); message 'setOptimizeForPersistentKernel:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLCommandQueueDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function maxCommandBufferCount: NSUInteger; message 'maxCommandBufferCount';
    procedure setMaxCommandBufferCount(newValue: NSUInteger); message 'setMaxCommandBufferCount:';
    function logState: MTLLogStateProtocol; message 'logState';
    procedure setLogState(newValue: MTLLogStateProtocol); message 'setLogState:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLHeapDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function size: NSUInteger; message 'size';
    procedure setSize(newValue: NSUInteger); message 'setSize:';
    function storageMode: MTLStorageMode; message 'storageMode';
    procedure setStorageMode(newValue: MTLStorageMode); message 'setStorageMode:';
    function cpuCacheMode: MTLCPUCacheMode; message 'cpuCacheMode';
    procedure setCpuCacheMode(newValue: MTLCPUCacheMode); message 'setCpuCacheMode:';
    function sparsePageSize: MTLSparsePageSize; message 'sparsePageSize';
    procedure setSparsePageSize(newValue: MTLSparsePageSize); message 'setSparsePageSize:';
    function hazardTrackingMode: MTLHazardTrackingMode; message 'hazardTrackingMode';
    procedure setHazardTrackingMode(newValue: MTLHazardTrackingMode); message 'setHazardTrackingMode:';
    function resourceOptions: MTLResourceOptions; message 'resourceOptions';
    procedure setResourceOptions(newValue: MTLResourceOptions); message 'setResourceOptions:';
    function type_: MTLHeapType; message 'type';
    procedure setType(newValue: MTLHeapType); message 'setType:';
    function maxCompatiblePlacementSparsePageSize: MTLSparsePageSize; message 'maxCompatiblePlacementSparsePageSize';
    procedure setMaxCompatiblePlacementSparsePageSize(newValue: MTLSparsePageSize); message 'setMaxCompatiblePlacementSparsePageSize:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLIndirectCommandBufferDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function commandTypes: MTLIndirectCommandType; message 'commandTypes';
    procedure setCommandTypes(newValue: MTLIndirectCommandType); message 'setCommandTypes:';
    function inheritPipelineState: ObjCBOOL; message 'inheritPipelineState';
    procedure setInheritPipelineState(newValue: ObjCBOOL); message 'setInheritPipelineState:';
    function inheritBuffers: ObjCBOOL; message 'inheritBuffers';
    procedure setInheritBuffers(newValue: ObjCBOOL); message 'setInheritBuffers:';
    function inheritDepthStencilState: ObjCBOOL; message 'inheritDepthStencilState';
    procedure setInheritDepthStencilState(newValue: ObjCBOOL); message 'setInheritDepthStencilState:';
    function inheritDepthBias: ObjCBOOL; message 'inheritDepthBias';
    procedure setInheritDepthBias(newValue: ObjCBOOL); message 'setInheritDepthBias:';
    function inheritDepthClipMode: ObjCBOOL; message 'inheritDepthClipMode';
    procedure setInheritDepthClipMode(newValue: ObjCBOOL); message 'setInheritDepthClipMode:';
    function inheritCullMode: ObjCBOOL; message 'inheritCullMode';
    procedure setInheritCullMode(newValue: ObjCBOOL); message 'setInheritCullMode:';
    function inheritFrontFacingWinding: ObjCBOOL; message 'inheritFrontFacingWinding';
    procedure setInheritFrontFacingWinding(newValue: ObjCBOOL); message 'setInheritFrontFacingWinding:';
    function inheritTriangleFillMode: ObjCBOOL; message 'inheritTriangleFillMode';
    procedure setInheritTriangleFillMode(newValue: ObjCBOOL); message 'setInheritTriangleFillMode:';
    function maxVertexBufferBindCount: NSUInteger; message 'maxVertexBufferBindCount';
    procedure setMaxVertexBufferBindCount(newValue: NSUInteger); message 'setMaxVertexBufferBindCount:';
    function maxFragmentBufferBindCount: NSUInteger; message 'maxFragmentBufferBindCount';
    procedure setMaxFragmentBufferBindCount(newValue: NSUInteger); message 'setMaxFragmentBufferBindCount:';
    function maxKernelBufferBindCount: NSUInteger; message 'maxKernelBufferBindCount';
    procedure setMaxKernelBufferBindCount(newValue: NSUInteger); message 'setMaxKernelBufferBindCount:';
    function maxKernelThreadgroupMemoryBindCount: NSUInteger; message 'maxKernelThreadgroupMemoryBindCount';
    procedure setMaxKernelThreadgroupMemoryBindCount(newValue: NSUInteger); message 'setMaxKernelThreadgroupMemoryBindCount:';
    function maxObjectBufferBindCount: NSUInteger; message 'maxObjectBufferBindCount';
    procedure setMaxObjectBufferBindCount(newValue: NSUInteger); message 'setMaxObjectBufferBindCount:';
    function maxMeshBufferBindCount: NSUInteger; message 'maxMeshBufferBindCount';
    procedure setMaxMeshBufferBindCount(newValue: NSUInteger); message 'setMaxMeshBufferBindCount:';
    function maxObjectThreadgroupMemoryBindCount: NSUInteger; message 'maxObjectThreadgroupMemoryBindCount';
    procedure setMaxObjectThreadgroupMemoryBindCount(newValue: NSUInteger); message 'setMaxObjectThreadgroupMemoryBindCount:';
    function supportRayTracing: ObjCBOOL; message 'supportRayTracing';
    procedure setSupportRayTracing(newValue: ObjCBOOL); message 'setSupportRayTracing:';
    function supportDynamicAttributeStride: ObjCBOOL; message 'supportDynamicAttributeStride';
    procedure setSupportDynamicAttributeStride(newValue: ObjCBOOL); message 'setSupportDynamicAttributeStride:';
    function supportColorAttachmentMapping: ObjCBOOL; message 'supportColorAttachmentMapping';
    procedure setSupportColorAttachmentMapping(newValue: ObjCBOOL); message 'setSupportColorAttachmentMapping:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLSharedEventHandle = objcclass external (NSObject, NSSecureCodingProtocol)
    function label_: NSString; message 'label';
    procedure encodeWithCoder(aCoder: NSCoder); message 'encodeWithCoder:';
    function initWithCoder(aDecoder: NSCoder): id; message 'initWithCoder:';
    class function supportsSecureCoding: ObjCBOOL; message 'supportsSecureCoding';
  end;

  MTLBinaryArchiveDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function url: NSURL; message 'url';
    procedure setUrl(newValue: NSURL); message 'setUrl:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLAccelerationStructureDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function usage: MTLAccelerationStructureUsage; message 'usage';
    procedure setUsage(newValue: MTLAccelerationStructureUsage); message 'setUsage:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLVisibleFunctionTableDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    class function visibleFunctionTableDescriptor: MTLVisibleFunctionTableDescriptor; message 'visibleFunctionTableDescriptor';
    function functionCount: NSUInteger; message 'functionCount';
    procedure setFunctionCount(newValue: NSUInteger); message 'setFunctionCount:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLIntersectionFunctionTableDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    class function intersectionFunctionTableDescriptor: MTLIntersectionFunctionTableDescriptor; message 'intersectionFunctionTableDescriptor';
    function functionCount: NSUInteger; message 'functionCount';
    procedure setFunctionCount(newValue: NSUInteger); message 'setFunctionCount:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLStitchedLibraryDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function functionGraphs: NSArray; message 'functionGraphs';
    procedure setFunctionGraphs(newValue: NSArray); message 'setFunctionGraphs:';
    function functions: NSArray; message 'functions';
    procedure setFunctions(newValue: NSArray); message 'setFunctions:';
    function binaryArchives: NSArray; message 'binaryArchives';
    procedure setBinaryArchives(newValue: NSArray); message 'setBinaryArchives:';
    function options: MTLStitchedLibraryOptions; message 'options';
    procedure setOptions(newValue: MTLStitchedLibraryOptions); message 'setOptions:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLLogStateDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function level: MTLLogLevel; message 'level';
    procedure setLevel(newValue: MTLLogLevel); message 'setLevel:';
    function bufferSize: NSInteger; message 'bufferSize';
    procedure setBufferSize(newValue: NSInteger); message 'setBufferSize:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLResidencySetDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function initialCapacity: NSUInteger; message 'initialCapacity';
    procedure setInitialCapacity(newValue: NSUInteger); message 'setInitialCapacity:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4CommandQueueDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function feedbackQueue: dispatch_queue_t; message 'feedbackQueue';
    procedure setFeedbackQueue(newValue: dispatch_queue_t); message 'setFeedbackQueue:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4CommandAllocatorDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4ArgumentTableDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function maxBufferBindCount: NSUInteger; message 'maxBufferBindCount';
    procedure setMaxBufferBindCount(newValue: NSUInteger); message 'setMaxBufferBindCount:';
    function maxTextureBindCount: NSUInteger; message 'maxTextureBindCount';
    procedure setMaxTextureBindCount(newValue: NSUInteger); message 'setMaxTextureBindCount:';
    function maxSamplerStateBindCount: NSUInteger; message 'maxSamplerStateBindCount';
    procedure setMaxSamplerStateBindCount(newValue: NSUInteger); message 'setMaxSamplerStateBindCount:';
    function initializeBindings: ObjCBOOL; message 'initializeBindings';
    procedure setInitializeBindings(newValue: ObjCBOOL); message 'setInitializeBindings:';
    function supportAttributeStrides: ObjCBOOL; message 'supportAttributeStrides';
    procedure setSupportAttributeStrides(newValue: ObjCBOOL); message 'setSupportAttributeStrides:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLResourceViewPoolDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function resourceViewCount: NSUInteger; message 'resourceViewCount';
    procedure setResourceViewCount(newValue: NSUInteger); message 'setResourceViewCount:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4PipelineDataSetSerializerDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function configuration: MTL4PipelineDataSetSerializerConfiguration; message 'configuration';
    procedure setConfiguration(newValue: MTL4PipelineDataSetSerializerConfiguration); message 'setConfiguration:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLIOCommandQueueDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function maxCommandBufferCount: NSUInteger; message 'maxCommandBufferCount';
    procedure setMaxCommandBufferCount(newValue: NSUInteger); message 'setMaxCommandBufferCount:';
    function priority: MTLIOPriority; message 'priority';
    procedure setPriority(newValue: MTLIOPriority); message 'setPriority:';
    function type_: MTLIOCommandQueueType; message 'type';
    procedure setType(newValue: MTLIOCommandQueueType); message 'setType:';
    function maxCommandsInFlight: NSUInteger; message 'maxCommandsInFlight';
    procedure setMaxCommandsInFlight(newValue: NSUInteger); message 'setMaxCommandsInFlight:';
    function scratchBufferAllocator: MTLIOScratchBufferAllocatorProtocol; message 'scratchBufferAllocator';
    procedure setScratchBufferAllocator(newValue: MTLIOScratchBufferAllocatorProtocol); message 'setScratchBufferAllocator:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLArgumentDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    class function argumentDescriptor: MTLArgumentDescriptor; message 'argumentDescriptor';
    function dataType: MTLDataType; message 'dataType';
    procedure setDataType(newValue: MTLDataType); message 'setDataType:';
    function index: NSUInteger; message 'index';
    procedure setIndex(newValue: NSUInteger); message 'setIndex:';
    function arrayLength: NSUInteger; message 'arrayLength';
    procedure setArrayLength(newValue: NSUInteger); message 'setArrayLength:';
    function access: MTLBindingAccess; message 'access';
    procedure setAccess(newValue: MTLBindingAccess); message 'setAccess:';
    function textureType: MTLTextureType; message 'textureType';
    procedure setTextureType(newValue: MTLTextureType); message 'setTextureType:';
    function constantBlockAlignment: NSUInteger; message 'constantBlockAlignment';
    procedure setConstantBlockAlignment(newValue: NSUInteger); message 'setConstantBlockAlignment:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLArchitecture = objcclass external (NSObject, NSCopyingProtocol)
    function name: NSString; message 'name';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLResourceStatePassSampleBufferAttachmentDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function sampleBuffer: MTLCounterSampleBufferProtocol; message 'sampleBuffer';
    procedure setSampleBuffer(newValue: MTLCounterSampleBufferProtocol); message 'setSampleBuffer:';
    function startOfEncoderSampleIndex: NSUInteger; message 'startOfEncoderSampleIndex';
    procedure setStartOfEncoderSampleIndex(newValue: NSUInteger); message 'setStartOfEncoderSampleIndex:';
    function endOfEncoderSampleIndex: NSUInteger; message 'endOfEncoderSampleIndex';
    procedure setEndOfEncoderSampleIndex(newValue: NSUInteger); message 'setEndOfEncoderSampleIndex:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLResourceStatePassSampleBufferAttachmentDescriptorArray = objcclass external (NSObject)
    function objectAtIndexedSubscript(attachmentIndex: NSUInteger): MTLResourceStatePassSampleBufferAttachmentDescriptor; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(attachment: MTLResourceStatePassSampleBufferAttachmentDescriptor; attachmentIndex: NSUInteger); message 'setObject:atIndexedSubscript:';
  end;

  MTLResourceStatePassDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    class function resourceStatePassDescriptor: MTLResourceStatePassDescriptor; message 'resourceStatePassDescriptor';
    function sampleBufferAttachments: MTLResourceStatePassSampleBufferAttachmentDescriptorArray; message 'sampleBufferAttachments';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLRenderPassAttachmentDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function texture: MTLTextureProtocol; message 'texture';
    procedure setTexture(newValue: MTLTextureProtocol); message 'setTexture:';
    function level: NSUInteger; message 'level';
    procedure setLevel(newValue: NSUInteger); message 'setLevel:';
    function slice: NSUInteger; message 'slice';
    procedure setSlice(newValue: NSUInteger); message 'setSlice:';
    function depthPlane: NSUInteger; message 'depthPlane';
    procedure setDepthPlane(newValue: NSUInteger); message 'setDepthPlane:';
    function resolveTexture: MTLTextureProtocol; message 'resolveTexture';
    procedure setResolveTexture(newValue: MTLTextureProtocol); message 'setResolveTexture:';
    function resolveLevel: NSUInteger; message 'resolveLevel';
    procedure setResolveLevel(newValue: NSUInteger); message 'setResolveLevel:';
    function resolveSlice: NSUInteger; message 'resolveSlice';
    procedure setResolveSlice(newValue: NSUInteger); message 'setResolveSlice:';
    function resolveDepthPlane: NSUInteger; message 'resolveDepthPlane';
    procedure setResolveDepthPlane(newValue: NSUInteger); message 'setResolveDepthPlane:';
    function loadAction: MTLLoadAction; message 'loadAction';
    procedure setLoadAction(newValue: MTLLoadAction); message 'setLoadAction:';
    function storeAction: MTLStoreAction; message 'storeAction';
    procedure setStoreAction(newValue: MTLStoreAction); message 'setStoreAction:';
    function storeActionOptions: MTLStoreActionOptions; message 'storeActionOptions';
    procedure setStoreActionOptions(newValue: MTLStoreActionOptions); message 'setStoreActionOptions:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLRenderPassColorAttachmentDescriptor = objcclass external (MTLRenderPassAttachmentDescriptor)
    function clearColor: MTLClearColor; message 'clearColor';
    procedure setClearColor(newValue: MTLClearColor); message 'setClearColor:';
  end;

  MTLRenderPassDepthAttachmentDescriptor = objcclass external (MTLRenderPassAttachmentDescriptor)
    function clearDepth: double; message 'clearDepth';
    procedure setClearDepth(newValue: double); message 'setClearDepth:';
    function depthResolveFilter: MTLMultisampleDepthResolveFilter; message 'depthResolveFilter';
    procedure setDepthResolveFilter(newValue: MTLMultisampleDepthResolveFilter); message 'setDepthResolveFilter:';
  end;

  MTLRenderPassStencilAttachmentDescriptor = objcclass external (MTLRenderPassAttachmentDescriptor)
    function clearStencil: cuint32; message 'clearStencil';
    procedure setClearStencil(newValue: cuint32); message 'setClearStencil:';
    function stencilResolveFilter: MTLMultisampleStencilResolveFilter; message 'stencilResolveFilter';
    procedure setStencilResolveFilter(newValue: MTLMultisampleStencilResolveFilter); message 'setStencilResolveFilter:';
  end;

  MTLRenderPassColorAttachmentDescriptorArray = objcclass external (NSObject)
    function objectAtIndexedSubscript(attachmentIndex: NSUInteger): MTLRenderPassColorAttachmentDescriptor; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(attachment: MTLRenderPassColorAttachmentDescriptor; attachmentIndex: NSUInteger); message 'setObject:atIndexedSubscript:';
  end;

  MTLRenderPassSampleBufferAttachmentDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function sampleBuffer: MTLCounterSampleBufferProtocol; message 'sampleBuffer';
    procedure setSampleBuffer(newValue: MTLCounterSampleBufferProtocol); message 'setSampleBuffer:';
    function startOfVertexSampleIndex: NSUInteger; message 'startOfVertexSampleIndex';
    procedure setStartOfVertexSampleIndex(newValue: NSUInteger); message 'setStartOfVertexSampleIndex:';
    function endOfVertexSampleIndex: NSUInteger; message 'endOfVertexSampleIndex';
    procedure setEndOfVertexSampleIndex(newValue: NSUInteger); message 'setEndOfVertexSampleIndex:';
    function startOfFragmentSampleIndex: NSUInteger; message 'startOfFragmentSampleIndex';
    procedure setStartOfFragmentSampleIndex(newValue: NSUInteger); message 'setStartOfFragmentSampleIndex:';
    function endOfFragmentSampleIndex: NSUInteger; message 'endOfFragmentSampleIndex';
    procedure setEndOfFragmentSampleIndex(newValue: NSUInteger); message 'setEndOfFragmentSampleIndex:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLRenderPassSampleBufferAttachmentDescriptorArray = objcclass external (NSObject)
    function objectAtIndexedSubscript(attachmentIndex: NSUInteger): MTLRenderPassSampleBufferAttachmentDescriptor; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(attachment: MTLRenderPassSampleBufferAttachmentDescriptor; attachmentIndex: NSUInteger); message 'setObject:atIndexedSubscript:';
  end;

  MTLBlitPassSampleBufferAttachmentDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function sampleBuffer: MTLCounterSampleBufferProtocol; message 'sampleBuffer';
    procedure setSampleBuffer(newValue: MTLCounterSampleBufferProtocol); message 'setSampleBuffer:';
    function startOfEncoderSampleIndex: NSUInteger; message 'startOfEncoderSampleIndex';
    procedure setStartOfEncoderSampleIndex(newValue: NSUInteger); message 'setStartOfEncoderSampleIndex:';
    function endOfEncoderSampleIndex: NSUInteger; message 'endOfEncoderSampleIndex';
    procedure setEndOfEncoderSampleIndex(newValue: NSUInteger); message 'setEndOfEncoderSampleIndex:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLBlitPassSampleBufferAttachmentDescriptorArray = objcclass external (NSObject)
    function objectAtIndexedSubscript(attachmentIndex: NSUInteger): MTLBlitPassSampleBufferAttachmentDescriptor; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(attachment: MTLBlitPassSampleBufferAttachmentDescriptor; attachmentIndex: NSUInteger); message 'setObject:atIndexedSubscript:';
  end;

  MTLAccelerationStructurePassDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    class function accelerationStructurePassDescriptor: MTLAccelerationStructurePassDescriptor; message 'accelerationStructurePassDescriptor';
    function sampleBufferAttachments: MTLAccelerationStructurePassSampleBufferAttachmentDescriptorArray; message 'sampleBufferAttachments';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLCommandBufferDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function retainedReferences: ObjCBOOL; message 'retainedReferences';
    procedure setRetainedReferences(newValue: ObjCBOOL); message 'setRetainedReferences:';
    function errorOptions: MTLCommandBufferErrorOption; message 'errorOptions';
    procedure setErrorOptions(newValue: MTLCommandBufferErrorOption); message 'setErrorOptions:';
    function logState: MTLLogStateProtocol; message 'logState';
    procedure setLogState(newValue: MTLLogStateProtocol); message 'setLogState:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLComputePassSampleBufferAttachmentDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function sampleBuffer: MTLCounterSampleBufferProtocol; message 'sampleBuffer';
    procedure setSampleBuffer(newValue: MTLCounterSampleBufferProtocol); message 'setSampleBuffer:';
    function startOfEncoderSampleIndex: NSUInteger; message 'startOfEncoderSampleIndex';
    procedure setStartOfEncoderSampleIndex(newValue: NSUInteger); message 'setStartOfEncoderSampleIndex:';
    function endOfEncoderSampleIndex: NSUInteger; message 'endOfEncoderSampleIndex';
    procedure setEndOfEncoderSampleIndex(newValue: NSUInteger); message 'setEndOfEncoderSampleIndex:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLComputePassSampleBufferAttachmentDescriptorArray = objcclass external (NSObject)
    function objectAtIndexedSubscript(attachmentIndex: NSUInteger): MTLComputePassSampleBufferAttachmentDescriptor; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(attachment: MTLComputePassSampleBufferAttachmentDescriptor; attachmentIndex: NSUInteger); message 'setObject:atIndexedSubscript:';
  end;

  MTLStencilDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function stencilCompareFunction: MTLCompareFunction; message 'stencilCompareFunction';
    procedure setStencilCompareFunction(newValue: MTLCompareFunction); message 'setStencilCompareFunction:';
    function stencilFailureOperation: MTLStencilOperation; message 'stencilFailureOperation';
    procedure setStencilFailureOperation(newValue: MTLStencilOperation); message 'setStencilFailureOperation:';
    function depthFailureOperation: MTLStencilOperation; message 'depthFailureOperation';
    procedure setDepthFailureOperation(newValue: MTLStencilOperation); message 'setDepthFailureOperation:';
    function depthStencilPassOperation: MTLStencilOperation; message 'depthStencilPassOperation';
    procedure setDepthStencilPassOperation(newValue: MTLStencilOperation); message 'setDepthStencilPassOperation:';
    function readMask: cuint32; message 'readMask';
    procedure setReadMask(newValue: cuint32); message 'setReadMask:';
    function writeMask: cuint32; message 'writeMask';
    procedure setWriteMask(newValue: cuint32); message 'setWriteMask:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLVertexBufferLayoutDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function stride: NSUInteger; message 'stride';
    procedure setStride(newValue: NSUInteger); message 'setStride:';
    function stepFunction: MTLVertexStepFunction; message 'stepFunction';
    procedure setStepFunction(newValue: MTLVertexStepFunction); message 'setStepFunction:';
    function stepRate: NSUInteger; message 'stepRate';
    procedure setStepRate(newValue: NSUInteger); message 'setStepRate:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLVertexBufferLayoutDescriptorArray = objcclass external (NSObject)
    function objectAtIndexedSubscript(index: NSUInteger): MTLVertexBufferLayoutDescriptor; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(bufferDesc: MTLVertexBufferLayoutDescriptor; index: NSUInteger); message 'setObject:atIndexedSubscript:';
  end;

  MTLVertexAttributeDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function format: MTLVertexFormat; message 'format';
    procedure setFormat(newValue: MTLVertexFormat); message 'setFormat:';
    function offset: NSUInteger; message 'offset';
    procedure setOffset(newValue: NSUInteger); message 'setOffset:';
    function bufferIndex: NSUInteger; message 'bufferIndex';
    procedure setBufferIndex(newValue: NSUInteger); message 'setBufferIndex:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLVertexAttributeDescriptorArray = objcclass external (NSObject)
    function objectAtIndexedSubscript(index: NSUInteger): MTLVertexAttributeDescriptor; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(attributeDesc: MTLVertexAttributeDescriptor; index: NSUInteger); message 'setObject:atIndexedSubscript:';
  end;

  MTLVertexDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    class function vertexDescriptor: MTLVertexDescriptor; message 'vertexDescriptor';
    procedure reset; message 'reset';
    function layouts: MTLVertexBufferLayoutDescriptorArray; message 'layouts';
    function attributes: MTLVertexAttributeDescriptorArray; message 'attributes';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLBufferLayoutDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function stride: NSUInteger; message 'stride';
    procedure setStride(newValue: NSUInteger); message 'setStride:';
    function stepFunction: MTLStepFunction; message 'stepFunction';
    procedure setStepFunction(newValue: MTLStepFunction); message 'setStepFunction:';
    function stepRate: NSUInteger; message 'stepRate';
    procedure setStepRate(newValue: NSUInteger); message 'setStepRate:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLBufferLayoutDescriptorArray = objcclass external (NSObject)
    function objectAtIndexedSubscript(index: NSUInteger): MTLBufferLayoutDescriptor; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(bufferDesc: MTLBufferLayoutDescriptor; index: NSUInteger); message 'setObject:atIndexedSubscript:';
  end;

  MTLAttributeDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function format: MTLAttributeFormat; message 'format';
    procedure setFormat(newValue: MTLAttributeFormat); message 'setFormat:';
    function offset: NSUInteger; message 'offset';
    procedure setOffset(newValue: NSUInteger); message 'setOffset:';
    function bufferIndex: NSUInteger; message 'bufferIndex';
    procedure setBufferIndex(newValue: NSUInteger); message 'setBufferIndex:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLAttributeDescriptorArray = objcclass external (NSObject)
    function objectAtIndexedSubscript(index: NSUInteger): MTLAttributeDescriptor; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(attributeDesc: MTLAttributeDescriptor; index: NSUInteger); message 'setObject:atIndexedSubscript:';
  end;

  MTLStageInputOutputDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    class function stageInputOutputDescriptor: MTLStageInputOutputDescriptor; message 'stageInputOutputDescriptor';
    procedure reset; message 'reset';
    function layouts: MTLBufferLayoutDescriptorArray; message 'layouts';
    function attributes: MTLAttributeDescriptorArray; message 'attributes';
    function indexType: MTLIndexType; message 'indexType';
    procedure setIndexType(newValue: MTLIndexType); message 'setIndexType:';
    function indexBufferIndex: NSUInteger; message 'indexBufferIndex';
    procedure setIndexBufferIndex(newValue: NSUInteger); message 'setIndexBufferIndex:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLPipelineBufferDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function mutability: MTLMutability; message 'mutability';
    procedure setMutability(newValue: MTLMutability); message 'setMutability:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLPipelineBufferDescriptorArray = objcclass external (NSObject)
    function objectAtIndexedSubscript(bufferIndex: NSUInteger): MTLPipelineBufferDescriptor; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(buffer: MTLPipelineBufferDescriptor; bufferIndex: NSUInteger); message 'setObject:atIndexedSubscript:';
  end;

  MTLLinkedFunctions = objcclass external (NSObject, NSCopyingProtocol)
    class function linkedFunctions: MTLLinkedFunctions; message 'linkedFunctions';
    function functions: NSArray; message 'functions';
    procedure setFunctions(newValue: NSArray); message 'setFunctions:';
    function binaryFunctions: NSArray; message 'binaryFunctions';
    procedure setBinaryFunctions(newValue: NSArray); message 'setBinaryFunctions:';
    function groups: NSDictionary; message 'groups';
    procedure setGroups(newValue: NSDictionary); message 'setGroups:';
    function privateFunctions: NSArray; message 'privateFunctions';
    procedure setPrivateFunctions(newValue: NSArray); message 'setPrivateFunctions:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLLogicalToPhysicalColorAttachmentMap = objcclass external (NSObject, NSCopyingProtocol)
    procedure setPhysicalIndex_forLogicalIndex(physicalIndex: NSUInteger; logicalIndex: NSUInteger); message 'setPhysicalIndex:forLogicalIndex:';
    function getPhysicalIndexForLogicalIndex(logicalIndex: NSUInteger): NSUInteger; message 'getPhysicalIndexForLogicalIndex:';
    procedure reset; message 'reset';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLRenderPipelineColorAttachmentDescriptorArray = objcclass external (NSObject)
    function objectAtIndexedSubscript(attachmentIndex: NSUInteger): MTLRenderPipelineColorAttachmentDescriptor; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(attachment: MTLRenderPipelineColorAttachmentDescriptor; attachmentIndex: NSUInteger); message 'setObject:atIndexedSubscript:';
  end;

  MTLRenderPipelineFunctionsDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function vertexAdditionalBinaryFunctions: NSArray; message 'vertexAdditionalBinaryFunctions';
    procedure setVertexAdditionalBinaryFunctions(newValue: NSArray); message 'setVertexAdditionalBinaryFunctions:';
    function fragmentAdditionalBinaryFunctions: NSArray; message 'fragmentAdditionalBinaryFunctions';
    procedure setFragmentAdditionalBinaryFunctions(newValue: NSArray); message 'setFragmentAdditionalBinaryFunctions:';
    function tileAdditionalBinaryFunctions: NSArray; message 'tileAdditionalBinaryFunctions';
    procedure setTileAdditionalBinaryFunctions(newValue: NSArray); message 'setTileAdditionalBinaryFunctions:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4RenderPipelineBinaryFunctionsDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    procedure reset; message 'reset';
    function vertexAdditionalBinaryFunctions: NSArray; message 'vertexAdditionalBinaryFunctions';
    procedure setVertexAdditionalBinaryFunctions(newValue: NSArray); message 'setVertexAdditionalBinaryFunctions:';
    function fragmentAdditionalBinaryFunctions: NSArray; message 'fragmentAdditionalBinaryFunctions';
    procedure setFragmentAdditionalBinaryFunctions(newValue: NSArray); message 'setFragmentAdditionalBinaryFunctions:';
    function tileAdditionalBinaryFunctions: NSArray; message 'tileAdditionalBinaryFunctions';
    procedure setTileAdditionalBinaryFunctions(newValue: NSArray); message 'setTileAdditionalBinaryFunctions:';
    function objectAdditionalBinaryFunctions: NSArray; message 'objectAdditionalBinaryFunctions';
    procedure setObjectAdditionalBinaryFunctions(newValue: NSArray); message 'setObjectAdditionalBinaryFunctions:';
    function meshAdditionalBinaryFunctions: NSArray; message 'meshAdditionalBinaryFunctions';
    procedure setMeshAdditionalBinaryFunctions(newValue: NSArray); message 'setMeshAdditionalBinaryFunctions:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLTileRenderPipelineColorAttachmentDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function pixelFormat: MTLPixelFormat; message 'pixelFormat';
    procedure setPixelFormat(newValue: MTLPixelFormat); message 'setPixelFormat:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLTileRenderPipelineColorAttachmentDescriptorArray = objcclass external (NSObject)
    function objectAtIndexedSubscript(attachmentIndex: NSUInteger): MTLTileRenderPipelineColorAttachmentDescriptor; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(attachment: MTLTileRenderPipelineColorAttachmentDescriptor; attachmentIndex: NSUInteger); message 'setObject:atIndexedSubscript:';
  end;

  MTLAccelerationStructureGeometryDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function intersectionFunctionTableOffset: NSUInteger; message 'intersectionFunctionTableOffset';
    procedure setIntersectionFunctionTableOffset(newValue: NSUInteger); message 'setIntersectionFunctionTableOffset:';
    function opaque: ObjCBOOL; message 'opaque';
    procedure setOpaque(newValue: ObjCBOOL); message 'setOpaque:';
    function allowDuplicateIntersectionFunctionInvocation: ObjCBOOL; message 'allowDuplicateIntersectionFunctionInvocation';
    procedure setAllowDuplicateIntersectionFunctionInvocation(newValue: ObjCBOOL); message 'setAllowDuplicateIntersectionFunctionInvocation:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function primitiveDataBuffer: MTLBufferProtocol; message 'primitiveDataBuffer';
    procedure setPrimitiveDataBuffer(newValue: MTLBufferProtocol); message 'setPrimitiveDataBuffer:';
    function primitiveDataBufferOffset: NSUInteger; message 'primitiveDataBufferOffset';
    procedure setPrimitiveDataBufferOffset(newValue: NSUInteger); message 'setPrimitiveDataBufferOffset:';
    function primitiveDataStride: NSUInteger; message 'primitiveDataStride';
    procedure setPrimitiveDataStride(newValue: NSUInteger); message 'setPrimitiveDataStride:';
    function primitiveDataElementSize: NSUInteger; message 'primitiveDataElementSize';
    procedure setPrimitiveDataElementSize(newValue: NSUInteger); message 'setPrimitiveDataElementSize:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLPrimitiveAccelerationStructureDescriptor = objcclass external (MTLAccelerationStructureDescriptor)
    class function descriptor: id; message 'descriptor';
    function geometryDescriptors: NSArray; message 'geometryDescriptors';
    procedure setGeometryDescriptors(newValue: NSArray); message 'setGeometryDescriptors:';
    function motionStartBorderMode: MTLMotionBorderMode; message 'motionStartBorderMode';
    procedure setMotionStartBorderMode(newValue: MTLMotionBorderMode); message 'setMotionStartBorderMode:';
    function motionEndBorderMode: MTLMotionBorderMode; message 'motionEndBorderMode';
    procedure setMotionEndBorderMode(newValue: MTLMotionBorderMode); message 'setMotionEndBorderMode:';
    function motionStartTime: single; message 'motionStartTime';
    procedure setMotionStartTime(newValue: single); message 'setMotionStartTime:';
    function motionEndTime: single; message 'motionEndTime';
    procedure setMotionEndTime(newValue: single); message 'setMotionEndTime:';
    function motionKeyframeCount: NSUInteger; message 'motionKeyframeCount';
    procedure setMotionKeyframeCount(newValue: NSUInteger); message 'setMotionKeyframeCount:';
  end;

  MTLAccelerationStructureTriangleGeometryDescriptor = objcclass external (MTLAccelerationStructureGeometryDescriptor)
    class function descriptor: id; message 'descriptor';
    function vertexBuffer: MTLBufferProtocol; message 'vertexBuffer';
    procedure setVertexBuffer(newValue: MTLBufferProtocol); message 'setVertexBuffer:';
    function vertexBufferOffset: NSUInteger; message 'vertexBufferOffset';
    procedure setVertexBufferOffset(newValue: NSUInteger); message 'setVertexBufferOffset:';
    function vertexFormat: MTLAttributeFormat; message 'vertexFormat';
    procedure setVertexFormat(newValue: MTLAttributeFormat); message 'setVertexFormat:';
    function vertexStride: NSUInteger; message 'vertexStride';
    procedure setVertexStride(newValue: NSUInteger); message 'setVertexStride:';
    function indexBuffer: MTLBufferProtocol; message 'indexBuffer';
    procedure setIndexBuffer(newValue: MTLBufferProtocol); message 'setIndexBuffer:';
    function indexBufferOffset: NSUInteger; message 'indexBufferOffset';
    procedure setIndexBufferOffset(newValue: NSUInteger); message 'setIndexBufferOffset:';
    function indexType: MTLIndexType; message 'indexType';
    procedure setIndexType(newValue: MTLIndexType); message 'setIndexType:';
    function triangleCount: NSUInteger; message 'triangleCount';
    procedure setTriangleCount(newValue: NSUInteger); message 'setTriangleCount:';
    function transformationMatrixBuffer: MTLBufferProtocol; message 'transformationMatrixBuffer';
    procedure setTransformationMatrixBuffer(newValue: MTLBufferProtocol); message 'setTransformationMatrixBuffer:';
    function transformationMatrixBufferOffset: NSUInteger; message 'transformationMatrixBufferOffset';
    procedure setTransformationMatrixBufferOffset(newValue: NSUInteger); message 'setTransformationMatrixBufferOffset:';
    function transformationMatrixLayout: MTLMatrixLayout; message 'transformationMatrixLayout';
    procedure setTransformationMatrixLayout(newValue: MTLMatrixLayout); message 'setTransformationMatrixLayout:';
  end;

  MTLAccelerationStructureBoundingBoxGeometryDescriptor = objcclass external (MTLAccelerationStructureGeometryDescriptor)
    class function descriptor: id; message 'descriptor';
    function boundingBoxBuffer: MTLBufferProtocol; message 'boundingBoxBuffer';
    procedure setBoundingBoxBuffer(newValue: MTLBufferProtocol); message 'setBoundingBoxBuffer:';
    function boundingBoxBufferOffset: NSUInteger; message 'boundingBoxBufferOffset';
    procedure setBoundingBoxBufferOffset(newValue: NSUInteger); message 'setBoundingBoxBufferOffset:';
    function boundingBoxStride: NSUInteger; message 'boundingBoxStride';
    procedure setBoundingBoxStride(newValue: NSUInteger); message 'setBoundingBoxStride:';
    function boundingBoxCount: NSUInteger; message 'boundingBoxCount';
    procedure setBoundingBoxCount(newValue: NSUInteger); message 'setBoundingBoxCount:';
  end;

  MTLMotionKeyframeData = objcclass external (NSObject)
    class function data: id; message 'data';
    function buffer: MTLBufferProtocol; message 'buffer';
    procedure setBuffer(newValue: MTLBufferProtocol); message 'setBuffer:';
    function offset: NSUInteger; message 'offset';
    procedure setOffset(newValue: NSUInteger); message 'setOffset:';
  end;

  MTLAccelerationStructureMotionTriangleGeometryDescriptor = objcclass external (MTLAccelerationStructureGeometryDescriptor)
    class function descriptor: id; message 'descriptor';
    function vertexBuffers: NSArray; message 'vertexBuffers';
    procedure setVertexBuffers(newValue: NSArray); message 'setVertexBuffers:';
    function vertexFormat: MTLAttributeFormat; message 'vertexFormat';
    procedure setVertexFormat(newValue: MTLAttributeFormat); message 'setVertexFormat:';
    function vertexStride: NSUInteger; message 'vertexStride';
    procedure setVertexStride(newValue: NSUInteger); message 'setVertexStride:';
    function indexBuffer: MTLBufferProtocol; message 'indexBuffer';
    procedure setIndexBuffer(newValue: MTLBufferProtocol); message 'setIndexBuffer:';
    function indexBufferOffset: NSUInteger; message 'indexBufferOffset';
    procedure setIndexBufferOffset(newValue: NSUInteger); message 'setIndexBufferOffset:';
    function indexType: MTLIndexType; message 'indexType';
    procedure setIndexType(newValue: MTLIndexType); message 'setIndexType:';
    function triangleCount: NSUInteger; message 'triangleCount';
    procedure setTriangleCount(newValue: NSUInteger); message 'setTriangleCount:';
    function transformationMatrixBuffer: MTLBufferProtocol; message 'transformationMatrixBuffer';
    procedure setTransformationMatrixBuffer(newValue: MTLBufferProtocol); message 'setTransformationMatrixBuffer:';
    function transformationMatrixBufferOffset: NSUInteger; message 'transformationMatrixBufferOffset';
    procedure setTransformationMatrixBufferOffset(newValue: NSUInteger); message 'setTransformationMatrixBufferOffset:';
    function transformationMatrixLayout: MTLMatrixLayout; message 'transformationMatrixLayout';
    procedure setTransformationMatrixLayout(newValue: MTLMatrixLayout); message 'setTransformationMatrixLayout:';
  end;

  MTLAccelerationStructureMotionBoundingBoxGeometryDescriptor = objcclass external (MTLAccelerationStructureGeometryDescriptor)
    class function descriptor: id; message 'descriptor';
    function boundingBoxBuffers: NSArray; message 'boundingBoxBuffers';
    procedure setBoundingBoxBuffers(newValue: NSArray); message 'setBoundingBoxBuffers:';
    function boundingBoxStride: NSUInteger; message 'boundingBoxStride';
    procedure setBoundingBoxStride(newValue: NSUInteger); message 'setBoundingBoxStride:';
    function boundingBoxCount: NSUInteger; message 'boundingBoxCount';
    procedure setBoundingBoxCount(newValue: NSUInteger); message 'setBoundingBoxCount:';
  end;

  MTLAccelerationStructureCurveGeometryDescriptor = objcclass external (MTLAccelerationStructureGeometryDescriptor)
    class function descriptor: id; message 'descriptor';
    function controlPointBuffer: MTLBufferProtocol; message 'controlPointBuffer';
    procedure setControlPointBuffer(newValue: MTLBufferProtocol); message 'setControlPointBuffer:';
    function controlPointBufferOffset: NSUInteger; message 'controlPointBufferOffset';
    procedure setControlPointBufferOffset(newValue: NSUInteger); message 'setControlPointBufferOffset:';
    function controlPointCount: NSUInteger; message 'controlPointCount';
    procedure setControlPointCount(newValue: NSUInteger); message 'setControlPointCount:';
    function controlPointStride: NSUInteger; message 'controlPointStride';
    procedure setControlPointStride(newValue: NSUInteger); message 'setControlPointStride:';
    function controlPointFormat: MTLAttributeFormat; message 'controlPointFormat';
    procedure setControlPointFormat(newValue: MTLAttributeFormat); message 'setControlPointFormat:';
    function radiusBuffer: MTLBufferProtocol; message 'radiusBuffer';
    procedure setRadiusBuffer(newValue: MTLBufferProtocol); message 'setRadiusBuffer:';
    function radiusBufferOffset: NSUInteger; message 'radiusBufferOffset';
    procedure setRadiusBufferOffset(newValue: NSUInteger); message 'setRadiusBufferOffset:';
    function radiusFormat: MTLAttributeFormat; message 'radiusFormat';
    procedure setRadiusFormat(newValue: MTLAttributeFormat); message 'setRadiusFormat:';
    function radiusStride: NSUInteger; message 'radiusStride';
    procedure setRadiusStride(newValue: NSUInteger); message 'setRadiusStride:';
    function indexBuffer: MTLBufferProtocol; message 'indexBuffer';
    procedure setIndexBuffer(newValue: MTLBufferProtocol); message 'setIndexBuffer:';
    function indexBufferOffset: NSUInteger; message 'indexBufferOffset';
    procedure setIndexBufferOffset(newValue: NSUInteger); message 'setIndexBufferOffset:';
    function indexType: MTLIndexType; message 'indexType';
    procedure setIndexType(newValue: MTLIndexType); message 'setIndexType:';
    function segmentCount: NSUInteger; message 'segmentCount';
    procedure setSegmentCount(newValue: NSUInteger); message 'setSegmentCount:';
    function segmentControlPointCount: NSUInteger; message 'segmentControlPointCount';
    procedure setSegmentControlPointCount(newValue: NSUInteger); message 'setSegmentControlPointCount:';
    function curveType: MTLCurveType; message 'curveType';
    procedure setCurveType(newValue: MTLCurveType); message 'setCurveType:';
    function curveBasis: MTLCurveBasis; message 'curveBasis';
    procedure setCurveBasis(newValue: MTLCurveBasis); message 'setCurveBasis:';
    function curveEndCaps: MTLCurveEndCaps; message 'curveEndCaps';
    procedure setCurveEndCaps(newValue: MTLCurveEndCaps); message 'setCurveEndCaps:';
  end;

  MTLAccelerationStructureMotionCurveGeometryDescriptor = objcclass external (MTLAccelerationStructureGeometryDescriptor)
    class function descriptor: id; message 'descriptor';
    function controlPointBuffers: NSArray; message 'controlPointBuffers';
    procedure setControlPointBuffers(newValue: NSArray); message 'setControlPointBuffers:';
    function controlPointCount: NSUInteger; message 'controlPointCount';
    procedure setControlPointCount(newValue: NSUInteger); message 'setControlPointCount:';
    function controlPointStride: NSUInteger; message 'controlPointStride';
    procedure setControlPointStride(newValue: NSUInteger); message 'setControlPointStride:';
    function controlPointFormat: MTLAttributeFormat; message 'controlPointFormat';
    procedure setControlPointFormat(newValue: MTLAttributeFormat); message 'setControlPointFormat:';
    function radiusBuffers: NSArray; message 'radiusBuffers';
    procedure setRadiusBuffers(newValue: NSArray); message 'setRadiusBuffers:';
    function radiusFormat: MTLAttributeFormat; message 'radiusFormat';
    procedure setRadiusFormat(newValue: MTLAttributeFormat); message 'setRadiusFormat:';
    function radiusStride: NSUInteger; message 'radiusStride';
    procedure setRadiusStride(newValue: NSUInteger); message 'setRadiusStride:';
    function indexBuffer: MTLBufferProtocol; message 'indexBuffer';
    procedure setIndexBuffer(newValue: MTLBufferProtocol); message 'setIndexBuffer:';
    function indexBufferOffset: NSUInteger; message 'indexBufferOffset';
    procedure setIndexBufferOffset(newValue: NSUInteger); message 'setIndexBufferOffset:';
    function indexType: MTLIndexType; message 'indexType';
    procedure setIndexType(newValue: MTLIndexType); message 'setIndexType:';
    function segmentCount: NSUInteger; message 'segmentCount';
    procedure setSegmentCount(newValue: NSUInteger); message 'setSegmentCount:';
    function segmentControlPointCount: NSUInteger; message 'segmentControlPointCount';
    procedure setSegmentControlPointCount(newValue: NSUInteger); message 'setSegmentControlPointCount:';
    function curveType: MTLCurveType; message 'curveType';
    procedure setCurveType(newValue: MTLCurveType); message 'setCurveType:';
    function curveBasis: MTLCurveBasis; message 'curveBasis';
    procedure setCurveBasis(newValue: MTLCurveBasis); message 'setCurveBasis:';
    function curveEndCaps: MTLCurveEndCaps; message 'curveEndCaps';
    procedure setCurveEndCaps(newValue: MTLCurveEndCaps); message 'setCurveEndCaps:';
  end;

  MTLInstanceAccelerationStructureDescriptor = objcclass external (MTLAccelerationStructureDescriptor)
    class function descriptor: id; message 'descriptor';
    function instanceDescriptorBuffer: MTLBufferProtocol; message 'instanceDescriptorBuffer';
    procedure setInstanceDescriptorBuffer(newValue: MTLBufferProtocol); message 'setInstanceDescriptorBuffer:';
    function instanceDescriptorBufferOffset: NSUInteger; message 'instanceDescriptorBufferOffset';
    procedure setInstanceDescriptorBufferOffset(newValue: NSUInteger); message 'setInstanceDescriptorBufferOffset:';
    function instanceDescriptorStride: NSUInteger; message 'instanceDescriptorStride';
    procedure setInstanceDescriptorStride(newValue: NSUInteger); message 'setInstanceDescriptorStride:';
    function instanceCount: NSUInteger; message 'instanceCount';
    procedure setInstanceCount(newValue: NSUInteger); message 'setInstanceCount:';
    function instancedAccelerationStructures: NSArray; message 'instancedAccelerationStructures';
    procedure setInstancedAccelerationStructures(newValue: NSArray); message 'setInstancedAccelerationStructures:';
    function instanceDescriptorType: MTLAccelerationStructureInstanceDescriptorType; message 'instanceDescriptorType';
    procedure setInstanceDescriptorType(newValue: MTLAccelerationStructureInstanceDescriptorType); message 'setInstanceDescriptorType:';
    function motionTransformBuffer: MTLBufferProtocol; message 'motionTransformBuffer';
    procedure setMotionTransformBuffer(newValue: MTLBufferProtocol); message 'setMotionTransformBuffer:';
    function motionTransformBufferOffset: NSUInteger; message 'motionTransformBufferOffset';
    procedure setMotionTransformBufferOffset(newValue: NSUInteger); message 'setMotionTransformBufferOffset:';
    function motionTransformCount: NSUInteger; message 'motionTransformCount';
    procedure setMotionTransformCount(newValue: NSUInteger); message 'setMotionTransformCount:';
    function instanceTransformationMatrixLayout: MTLMatrixLayout; message 'instanceTransformationMatrixLayout';
    procedure setInstanceTransformationMatrixLayout(newValue: MTLMatrixLayout); message 'setInstanceTransformationMatrixLayout:';
    function motionTransformType: MTLTransformType; message 'motionTransformType';
    procedure setMotionTransformType(newValue: MTLTransformType); message 'setMotionTransformType:';
    function motionTransformStride: NSUInteger; message 'motionTransformStride';
    procedure setMotionTransformStride(newValue: NSUInteger); message 'setMotionTransformStride:';
  end;

  MTLIndirectInstanceAccelerationStructureDescriptor = objcclass external (MTLAccelerationStructureDescriptor)
    class function descriptor: id; message 'descriptor';
    function instanceDescriptorBuffer: MTLBufferProtocol; message 'instanceDescriptorBuffer';
    procedure setInstanceDescriptorBuffer(newValue: MTLBufferProtocol); message 'setInstanceDescriptorBuffer:';
    function instanceDescriptorBufferOffset: NSUInteger; message 'instanceDescriptorBufferOffset';
    procedure setInstanceDescriptorBufferOffset(newValue: NSUInteger); message 'setInstanceDescriptorBufferOffset:';
    function instanceDescriptorStride: NSUInteger; message 'instanceDescriptorStride';
    procedure setInstanceDescriptorStride(newValue: NSUInteger); message 'setInstanceDescriptorStride:';
    function maxInstanceCount: NSUInteger; message 'maxInstanceCount';
    procedure setMaxInstanceCount(newValue: NSUInteger); message 'setMaxInstanceCount:';
    function instanceCountBuffer: MTLBufferProtocol; message 'instanceCountBuffer';
    procedure setInstanceCountBuffer(newValue: MTLBufferProtocol); message 'setInstanceCountBuffer:';
    function instanceCountBufferOffset: NSUInteger; message 'instanceCountBufferOffset';
    procedure setInstanceCountBufferOffset(newValue: NSUInteger); message 'setInstanceCountBufferOffset:';
    function instanceDescriptorType: MTLAccelerationStructureInstanceDescriptorType; message 'instanceDescriptorType';
    procedure setInstanceDescriptorType(newValue: MTLAccelerationStructureInstanceDescriptorType); message 'setInstanceDescriptorType:';
    function motionTransformBuffer: MTLBufferProtocol; message 'motionTransformBuffer';
    procedure setMotionTransformBuffer(newValue: MTLBufferProtocol); message 'setMotionTransformBuffer:';
    function motionTransformBufferOffset: NSUInteger; message 'motionTransformBufferOffset';
    procedure setMotionTransformBufferOffset(newValue: NSUInteger); message 'setMotionTransformBufferOffset:';
    function maxMotionTransformCount: NSUInteger; message 'maxMotionTransformCount';
    procedure setMaxMotionTransformCount(newValue: NSUInteger); message 'setMaxMotionTransformCount:';
    function motionTransformCountBuffer: MTLBufferProtocol; message 'motionTransformCountBuffer';
    procedure setMotionTransformCountBuffer(newValue: MTLBufferProtocol); message 'setMotionTransformCountBuffer:';
    function motionTransformCountBufferOffset: NSUInteger; message 'motionTransformCountBufferOffset';
    procedure setMotionTransformCountBufferOffset(newValue: NSUInteger); message 'setMotionTransformCountBufferOffset:';
    function instanceTransformationMatrixLayout: MTLMatrixLayout; message 'instanceTransformationMatrixLayout';
    procedure setInstanceTransformationMatrixLayout(newValue: MTLMatrixLayout); message 'setInstanceTransformationMatrixLayout:';
    function motionTransformType: MTLTransformType; message 'motionTransformType';
    procedure setMotionTransformType(newValue: MTLTransformType); message 'setMotionTransformType:';
    function motionTransformStride: NSUInteger; message 'motionTransformStride';
    procedure setMotionTransformStride(newValue: NSUInteger); message 'setMotionTransformStride:';
  end;

  MTL4RenderPassDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    procedure setSamplePositions_count(positions: MTLSamplePositionPtr; count: NSUInteger); message 'setSamplePositions:count:';
    function getSamplePositions_count(positions: MTLSamplePositionPtr; count: NSUInteger): NSUInteger; message 'getSamplePositions:count:';
    function colorAttachments: MTLRenderPassColorAttachmentDescriptorArray; message 'colorAttachments';
    function depthAttachment: MTLRenderPassDepthAttachmentDescriptor; message 'depthAttachment';
    procedure setDepthAttachment(newValue: MTLRenderPassDepthAttachmentDescriptor); message 'setDepthAttachment:';
    function stencilAttachment: MTLRenderPassStencilAttachmentDescriptor; message 'stencilAttachment';
    procedure setStencilAttachment(newValue: MTLRenderPassStencilAttachmentDescriptor); message 'setStencilAttachment:';
    function renderTargetArrayLength: NSUInteger; message 'renderTargetArrayLength';
    procedure setRenderTargetArrayLength(newValue: NSUInteger); message 'setRenderTargetArrayLength:';
    function imageblockSampleLength: NSUInteger; message 'imageblockSampleLength';
    procedure setImageblockSampleLength(newValue: NSUInteger); message 'setImageblockSampleLength:';
    function threadgroupMemoryLength: NSUInteger; message 'threadgroupMemoryLength';
    procedure setThreadgroupMemoryLength(newValue: NSUInteger); message 'setThreadgroupMemoryLength:';
    function tileWidth: NSUInteger; message 'tileWidth';
    procedure setTileWidth(newValue: NSUInteger); message 'setTileWidth:';
    function tileHeight: NSUInteger; message 'tileHeight';
    procedure setTileHeight(newValue: NSUInteger); message 'setTileHeight:';
    function defaultRasterSampleCount: NSUInteger; message 'defaultRasterSampleCount';
    procedure setDefaultRasterSampleCount(newValue: NSUInteger); message 'setDefaultRasterSampleCount:';
    function renderTargetWidth: NSUInteger; message 'renderTargetWidth';
    procedure setRenderTargetWidth(newValue: NSUInteger); message 'setRenderTargetWidth:';
    function renderTargetHeight: NSUInteger; message 'renderTargetHeight';
    procedure setRenderTargetHeight(newValue: NSUInteger); message 'setRenderTargetHeight:';
    function rasterizationRateMap: MTLRasterizationRateMapProtocol; message 'rasterizationRateMap';
    procedure setRasterizationRateMap(newValue: MTLRasterizationRateMapProtocol); message 'setRasterizationRateMap:';
    function visibilityResultBuffer: MTLBufferProtocol; message 'visibilityResultBuffer';
    procedure setVisibilityResultBuffer(newValue: MTLBufferProtocol); message 'setVisibilityResultBuffer:';
    function visibilityResultType: MTLVisibilityResultType; message 'visibilityResultType';
    procedure setVisibilityResultType(newValue: MTLVisibilityResultType); message 'setVisibilityResultType:';
    function supportColorAttachmentMapping: ObjCBOOL; message 'supportColorAttachmentMapping';
    procedure setSupportColorAttachmentMapping(newValue: ObjCBOOL); message 'setSupportColorAttachmentMapping:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4CommandBufferOptions = objcclass external (NSObject, NSCopyingProtocol)
    function logState: MTLLogStateProtocol; message 'logState';
    procedure setLogState(newValue: MTLLogStateProtocol); message 'setLogState:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLSharedEventListener = objcclass external (NSObject)
    function init: id; message 'init';
    function initWithDispatchQueue(dispatchQueue_: dispatch_queue_t): id; message 'initWithDispatchQueue:';
    class function sharedListener: MTLSharedEventListener; message 'sharedListener';
    function dispatchQueue: dispatch_queue_t; message 'dispatchQueue';
  end;

  MTL4CommitOptions = objcclass external (NSObject)
    procedure addFeedbackHandler(block: MTL4CommitFeedbackHandler); message 'addFeedbackHandler:';
  end;

  MTLCaptureDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function captureObject: id; message 'captureObject';
    procedure setCaptureObject(newValue: id); message 'setCaptureObject:';
    function destination: MTLCaptureDestination; message 'destination';
    procedure setDestination(newValue: MTLCaptureDestination); message 'setDestination:';
    function outputURL: NSURL; message 'outputURL';
    procedure setOutputURL(newValue: NSURL); message 'setOutputURL:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLCaptureManager = objcclass external (NSObject)
    class function sharedCaptureManager: MTLCaptureManager; message 'sharedCaptureManager';
    function init: id; message 'init';
    function newCaptureScopeWithDevice(device: MTLDeviceProtocol): MTLCaptureScopeProtocol; message 'newCaptureScopeWithDevice:';
    function newCaptureScopeWithCommandQueue(commandQueue: MTLCommandQueueProtocol): MTLCaptureScopeProtocol; message 'newCaptureScopeWithCommandQueue:';
    function newCaptureScopeWithMTL4CommandQueue(commandQueue: MTL4CommandQueueProtocol): MTLCaptureScopeProtocol; message 'newCaptureScopeWithMTL4CommandQueue:';
    function supportsDestination(destination: MTLCaptureDestination): ObjCBOOL; message 'supportsDestination:';
    function startCaptureWithDescriptor_error(descriptor: MTLCaptureDescriptor; error: NSErrorPtr): ObjCBOOL; message 'startCaptureWithDescriptor:error:';
    procedure startCaptureWithDevice(device: MTLDeviceProtocol); message 'startCaptureWithDevice:';
    procedure startCaptureWithCommandQueue(commandQueue: MTLCommandQueueProtocol); message 'startCaptureWithCommandQueue:';
    procedure startCaptureWithScope(captureScope: MTLCaptureScopeProtocol); message 'startCaptureWithScope:';
    procedure stopCapture; message 'stopCapture';
    function defaultCaptureScope: MTLCaptureScopeProtocol; message 'defaultCaptureScope';
    procedure setDefaultCaptureScope(newValue: MTLCaptureScopeProtocol); message 'setDefaultCaptureScope:';
    function isCapturing: ObjCBOOL; message 'isCapturing';
  end;

  MTLAccelerationStructurePassSampleBufferAttachmentDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function sampleBuffer: MTLCounterSampleBufferProtocol; message 'sampleBuffer';
    procedure setSampleBuffer(newValue: MTLCounterSampleBufferProtocol); message 'setSampleBuffer:';
    function startOfEncoderSampleIndex: NSUInteger; message 'startOfEncoderSampleIndex';
    procedure setStartOfEncoderSampleIndex(newValue: NSUInteger); message 'setStartOfEncoderSampleIndex:';
    function endOfEncoderSampleIndex: NSUInteger; message 'endOfEncoderSampleIndex';
    procedure setEndOfEncoderSampleIndex(newValue: NSUInteger); message 'setEndOfEncoderSampleIndex:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLAccelerationStructurePassSampleBufferAttachmentDescriptorArray = objcclass external (NSObject)
    function objectAtIndexedSubscript(attachmentIndex: NSUInteger): MTLAccelerationStructurePassSampleBufferAttachmentDescriptor; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(attachment: MTLAccelerationStructurePassSampleBufferAttachmentDescriptor; attachmentIndex: NSUInteger); message 'setObject:atIndexedSubscript:';
  end;

  MTLRasterizationRateSampleArray = objcclass external (NSObject)
    function objectAtIndexedSubscript(index: NSUInteger): NSNumber; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(value: NSNumber; index: NSUInteger); message 'setObject:atIndexedSubscript:';
  end;

  MTLRasterizationRateLayerArray = objcclass external (NSObject)
    function objectAtIndexedSubscript(layerIndex: NSUInteger): MTLRasterizationRateLayerDescriptor; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(layer: MTLRasterizationRateLayerDescriptor; layerIndex: NSUInteger); message 'setObject:atIndexedSubscript:';
  end;

  MTLFunctionStitchingAttributeAlwaysInline = objcclass external (NSObject, MTLFunctionStitchingAttributeProtocol)
  end;

  MTLFunctionStitchingInputNode = objcclass external (NSObject, MTLFunctionStitchingNodeProtocol)
    function initWithArgumentIndex(argument: NSUInteger): id; message 'initWithArgumentIndex:';
    function argumentIndex: NSUInteger; message 'argumentIndex';
    procedure setArgumentIndex(newValue: NSUInteger); message 'setArgumentIndex:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLFunctionStitchingFunctionNode = objcclass external (NSObject, MTLFunctionStitchingNodeProtocol)
    function initWithName_arguments_controlDependencies(name_: NSString; arguments_: NSArray; controlDependencies_: NSArray): id; message 'initWithName:arguments:controlDependencies:';
    function name: NSString; message 'name';
    procedure setName(newValue: NSString); message 'setName:';
    function arguments: NSArray; message 'arguments';
    procedure setArguments(newValue: NSArray); message 'setArguments:';
    function controlDependencies: NSArray; message 'controlDependencies';
    procedure setControlDependencies(newValue: NSArray); message 'setControlDependencies:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTLFunctionStitchingGraph = objcclass external (NSObject, NSCopyingProtocol)
    function initWithFunctionName_nodes_outputNode_attributes(functionName_: NSString; nodes_: NSArray; outputNode_: MTLFunctionStitchingFunctionNode; attributes_: NSArray): id; message 'initWithFunctionName:nodes:outputNode:attributes:';
    function functionName: NSString; message 'functionName';
    procedure setFunctionName(newValue: NSString); message 'setFunctionName:';
    function nodes: NSArray; message 'nodes';
    procedure setNodes(newValue: NSArray); message 'setNodes:';
    function outputNode: MTLFunctionStitchingFunctionNode; message 'outputNode';
    procedure setOutputNode(newValue: MTLFunctionStitchingFunctionNode); message 'setOutputNode:';
    function attributes: NSArray; message 'attributes';
    procedure setAttributes(newValue: NSArray); message 'setAttributes:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4AccelerationStructureDescriptor = objcclass external (MTLAccelerationStructureDescriptor)
  end;

  MTL4AccelerationStructureGeometryDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function intersectionFunctionTableOffset: NSUInteger; message 'intersectionFunctionTableOffset';
    procedure setIntersectionFunctionTableOffset(newValue: NSUInteger); message 'setIntersectionFunctionTableOffset:';
    function opaque: ObjCBOOL; message 'opaque';
    procedure setOpaque(newValue: ObjCBOOL); message 'setOpaque:';
    function allowDuplicateIntersectionFunctionInvocation: ObjCBOOL; message 'allowDuplicateIntersectionFunctionInvocation';
    procedure setAllowDuplicateIntersectionFunctionInvocation(newValue: ObjCBOOL); message 'setAllowDuplicateIntersectionFunctionInvocation:';
    function label_: NSString; message 'label';
    procedure setLabel(newValue: NSString); message 'setLabel:';
    function primitiveDataBuffer: MTL4BufferRange; message 'primitiveDataBuffer';
    procedure setPrimitiveDataBuffer(newValue: MTL4BufferRange); message 'setPrimitiveDataBuffer:';
    function primitiveDataStride: NSUInteger; message 'primitiveDataStride';
    procedure setPrimitiveDataStride(newValue: NSUInteger); message 'setPrimitiveDataStride:';
    function primitiveDataElementSize: NSUInteger; message 'primitiveDataElementSize';
    procedure setPrimitiveDataElementSize(newValue: NSUInteger); message 'setPrimitiveDataElementSize:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4PrimitiveAccelerationStructureDescriptor = objcclass external (MTL4AccelerationStructureDescriptor)
    function geometryDescriptors: NSArray; message 'geometryDescriptors';
    procedure setGeometryDescriptors(newValue: NSArray); message 'setGeometryDescriptors:';
    function motionStartBorderMode: MTLMotionBorderMode; message 'motionStartBorderMode';
    procedure setMotionStartBorderMode(newValue: MTLMotionBorderMode); message 'setMotionStartBorderMode:';
    function motionEndBorderMode: MTLMotionBorderMode; message 'motionEndBorderMode';
    procedure setMotionEndBorderMode(newValue: MTLMotionBorderMode); message 'setMotionEndBorderMode:';
    function motionStartTime: single; message 'motionStartTime';
    procedure setMotionStartTime(newValue: single); message 'setMotionStartTime:';
    function motionEndTime: single; message 'motionEndTime';
    procedure setMotionEndTime(newValue: single); message 'setMotionEndTime:';
    function motionKeyframeCount: NSUInteger; message 'motionKeyframeCount';
    procedure setMotionKeyframeCount(newValue: NSUInteger); message 'setMotionKeyframeCount:';
  end;

  MTL4AccelerationStructureTriangleGeometryDescriptor = objcclass external (MTL4AccelerationStructureGeometryDescriptor)
    function vertexBuffer: MTL4BufferRange; message 'vertexBuffer';
    procedure setVertexBuffer(newValue: MTL4BufferRange); message 'setVertexBuffer:';
    function vertexFormat: MTLAttributeFormat; message 'vertexFormat';
    procedure setVertexFormat(newValue: MTLAttributeFormat); message 'setVertexFormat:';
    function vertexStride: NSUInteger; message 'vertexStride';
    procedure setVertexStride(newValue: NSUInteger); message 'setVertexStride:';
    function indexBuffer: MTL4BufferRange; message 'indexBuffer';
    procedure setIndexBuffer(newValue: MTL4BufferRange); message 'setIndexBuffer:';
    function indexType: MTLIndexType; message 'indexType';
    procedure setIndexType(newValue: MTLIndexType); message 'setIndexType:';
    function triangleCount: NSUInteger; message 'triangleCount';
    procedure setTriangleCount(newValue: NSUInteger); message 'setTriangleCount:';
    function transformationMatrixBuffer: MTL4BufferRange; message 'transformationMatrixBuffer';
    procedure setTransformationMatrixBuffer(newValue: MTL4BufferRange); message 'setTransformationMatrixBuffer:';
    function transformationMatrixLayout: MTLMatrixLayout; message 'transformationMatrixLayout';
    procedure setTransformationMatrixLayout(newValue: MTLMatrixLayout); message 'setTransformationMatrixLayout:';
  end;

  MTL4AccelerationStructureBoundingBoxGeometryDescriptor = objcclass external (MTL4AccelerationStructureGeometryDescriptor)
    function boundingBoxBuffer: MTL4BufferRange; message 'boundingBoxBuffer';
    procedure setBoundingBoxBuffer(newValue: MTL4BufferRange); message 'setBoundingBoxBuffer:';
    function boundingBoxStride: NSUInteger; message 'boundingBoxStride';
    procedure setBoundingBoxStride(newValue: NSUInteger); message 'setBoundingBoxStride:';
    function boundingBoxCount: NSUInteger; message 'boundingBoxCount';
    procedure setBoundingBoxCount(newValue: NSUInteger); message 'setBoundingBoxCount:';
  end;

  MTL4AccelerationStructureMotionTriangleGeometryDescriptor = objcclass external (MTL4AccelerationStructureGeometryDescriptor)
    function vertexBuffers: MTL4BufferRange; message 'vertexBuffers';
    procedure setVertexBuffers(newValue: MTL4BufferRange); message 'setVertexBuffers:';
    function vertexFormat: MTLAttributeFormat; message 'vertexFormat';
    procedure setVertexFormat(newValue: MTLAttributeFormat); message 'setVertexFormat:';
    function vertexStride: NSUInteger; message 'vertexStride';
    procedure setVertexStride(newValue: NSUInteger); message 'setVertexStride:';
    function indexBuffer: MTL4BufferRange; message 'indexBuffer';
    procedure setIndexBuffer(newValue: MTL4BufferRange); message 'setIndexBuffer:';
    function indexType: MTLIndexType; message 'indexType';
    procedure setIndexType(newValue: MTLIndexType); message 'setIndexType:';
    function triangleCount: NSUInteger; message 'triangleCount';
    procedure setTriangleCount(newValue: NSUInteger); message 'setTriangleCount:';
    function transformationMatrixBuffer: MTL4BufferRange; message 'transformationMatrixBuffer';
    procedure setTransformationMatrixBuffer(newValue: MTL4BufferRange); message 'setTransformationMatrixBuffer:';
    function transformationMatrixLayout: MTLMatrixLayout; message 'transformationMatrixLayout';
    procedure setTransformationMatrixLayout(newValue: MTLMatrixLayout); message 'setTransformationMatrixLayout:';
  end;

  MTL4AccelerationStructureMotionBoundingBoxGeometryDescriptor = objcclass external (MTL4AccelerationStructureGeometryDescriptor)
    function boundingBoxBuffers: MTL4BufferRange; message 'boundingBoxBuffers';
    procedure setBoundingBoxBuffers(newValue: MTL4BufferRange); message 'setBoundingBoxBuffers:';
    function boundingBoxStride: NSUInteger; message 'boundingBoxStride';
    procedure setBoundingBoxStride(newValue: NSUInteger); message 'setBoundingBoxStride:';
    function boundingBoxCount: NSUInteger; message 'boundingBoxCount';
    procedure setBoundingBoxCount(newValue: NSUInteger); message 'setBoundingBoxCount:';
  end;

  MTL4AccelerationStructureCurveGeometryDescriptor = objcclass external (MTL4AccelerationStructureGeometryDescriptor)
    function controlPointBuffer: MTL4BufferRange; message 'controlPointBuffer';
    procedure setControlPointBuffer(newValue: MTL4BufferRange); message 'setControlPointBuffer:';
    function controlPointCount: NSUInteger; message 'controlPointCount';
    procedure setControlPointCount(newValue: NSUInteger); message 'setControlPointCount:';
    function controlPointStride: NSUInteger; message 'controlPointStride';
    procedure setControlPointStride(newValue: NSUInteger); message 'setControlPointStride:';
    function controlPointFormat: MTLAttributeFormat; message 'controlPointFormat';
    procedure setControlPointFormat(newValue: MTLAttributeFormat); message 'setControlPointFormat:';
    function radiusBuffer: MTL4BufferRange; message 'radiusBuffer';
    procedure setRadiusBuffer(newValue: MTL4BufferRange); message 'setRadiusBuffer:';
    function radiusFormat: MTLAttributeFormat; message 'radiusFormat';
    procedure setRadiusFormat(newValue: MTLAttributeFormat); message 'setRadiusFormat:';
    function radiusStride: NSUInteger; message 'radiusStride';
    procedure setRadiusStride(newValue: NSUInteger); message 'setRadiusStride:';
    function indexBuffer: MTL4BufferRange; message 'indexBuffer';
    procedure setIndexBuffer(newValue: MTL4BufferRange); message 'setIndexBuffer:';
    function indexType: MTLIndexType; message 'indexType';
    procedure setIndexType(newValue: MTLIndexType); message 'setIndexType:';
    function segmentCount: NSUInteger; message 'segmentCount';
    procedure setSegmentCount(newValue: NSUInteger); message 'setSegmentCount:';
    function segmentControlPointCount: NSUInteger; message 'segmentControlPointCount';
    procedure setSegmentControlPointCount(newValue: NSUInteger); message 'setSegmentControlPointCount:';
    function curveType: MTLCurveType; message 'curveType';
    procedure setCurveType(newValue: MTLCurveType); message 'setCurveType:';
    function curveBasis: MTLCurveBasis; message 'curveBasis';
    procedure setCurveBasis(newValue: MTLCurveBasis); message 'setCurveBasis:';
    function curveEndCaps: MTLCurveEndCaps; message 'curveEndCaps';
    procedure setCurveEndCaps(newValue: MTLCurveEndCaps); message 'setCurveEndCaps:';
  end;

  MTL4AccelerationStructureMotionCurveGeometryDescriptor = objcclass external (MTL4AccelerationStructureGeometryDescriptor)
    function controlPointBuffers: MTL4BufferRange; message 'controlPointBuffers';
    procedure setControlPointBuffers(newValue: MTL4BufferRange); message 'setControlPointBuffers:';
    function controlPointCount: NSUInteger; message 'controlPointCount';
    procedure setControlPointCount(newValue: NSUInteger); message 'setControlPointCount:';
    function controlPointStride: NSUInteger; message 'controlPointStride';
    procedure setControlPointStride(newValue: NSUInteger); message 'setControlPointStride:';
    function controlPointFormat: MTLAttributeFormat; message 'controlPointFormat';
    procedure setControlPointFormat(newValue: MTLAttributeFormat); message 'setControlPointFormat:';
    function radiusBuffers: MTL4BufferRange; message 'radiusBuffers';
    procedure setRadiusBuffers(newValue: MTL4BufferRange); message 'setRadiusBuffers:';
    function radiusFormat: MTLAttributeFormat; message 'radiusFormat';
    procedure setRadiusFormat(newValue: MTLAttributeFormat); message 'setRadiusFormat:';
    function radiusStride: NSUInteger; message 'radiusStride';
    procedure setRadiusStride(newValue: NSUInteger); message 'setRadiusStride:';
    function indexBuffer: MTL4BufferRange; message 'indexBuffer';
    procedure setIndexBuffer(newValue: MTL4BufferRange); message 'setIndexBuffer:';
    function indexType: MTLIndexType; message 'indexType';
    procedure setIndexType(newValue: MTLIndexType); message 'setIndexType:';
    function segmentCount: NSUInteger; message 'segmentCount';
    procedure setSegmentCount(newValue: NSUInteger); message 'setSegmentCount:';
    function segmentControlPointCount: NSUInteger; message 'segmentControlPointCount';
    procedure setSegmentControlPointCount(newValue: NSUInteger); message 'setSegmentControlPointCount:';
    function curveType: MTLCurveType; message 'curveType';
    procedure setCurveType(newValue: MTLCurveType); message 'setCurveType:';
    function curveBasis: MTLCurveBasis; message 'curveBasis';
    procedure setCurveBasis(newValue: MTLCurveBasis); message 'setCurveBasis:';
    function curveEndCaps: MTLCurveEndCaps; message 'curveEndCaps';
    procedure setCurveEndCaps(newValue: MTLCurveEndCaps); message 'setCurveEndCaps:';
  end;

  MTL4InstanceAccelerationStructureDescriptor = objcclass external (MTL4AccelerationStructureDescriptor)
    function instanceDescriptorBuffer: MTL4BufferRange; message 'instanceDescriptorBuffer';
    procedure setInstanceDescriptorBuffer(newValue: MTL4BufferRange); message 'setInstanceDescriptorBuffer:';
    function instanceDescriptorStride: NSUInteger; message 'instanceDescriptorStride';
    procedure setInstanceDescriptorStride(newValue: NSUInteger); message 'setInstanceDescriptorStride:';
    function instanceCount: NSUInteger; message 'instanceCount';
    procedure setInstanceCount(newValue: NSUInteger); message 'setInstanceCount:';
    function instanceDescriptorType: MTLAccelerationStructureInstanceDescriptorType; message 'instanceDescriptorType';
    procedure setInstanceDescriptorType(newValue: MTLAccelerationStructureInstanceDescriptorType); message 'setInstanceDescriptorType:';
    function motionTransformBuffer: MTL4BufferRange; message 'motionTransformBuffer';
    procedure setMotionTransformBuffer(newValue: MTL4BufferRange); message 'setMotionTransformBuffer:';
    function motionTransformCount: NSUInteger; message 'motionTransformCount';
    procedure setMotionTransformCount(newValue: NSUInteger); message 'setMotionTransformCount:';
    function instanceTransformationMatrixLayout: MTLMatrixLayout; message 'instanceTransformationMatrixLayout';
    procedure setInstanceTransformationMatrixLayout(newValue: MTLMatrixLayout); message 'setInstanceTransformationMatrixLayout:';
    function motionTransformType: MTLTransformType; message 'motionTransformType';
    procedure setMotionTransformType(newValue: MTLTransformType); message 'setMotionTransformType:';
    function motionTransformStride: NSUInteger; message 'motionTransformStride';
    procedure setMotionTransformStride(newValue: NSUInteger); message 'setMotionTransformStride:';
  end;

  MTL4IndirectInstanceAccelerationStructureDescriptor = objcclass external (MTL4AccelerationStructureDescriptor)
    function instanceDescriptorBuffer: MTL4BufferRange; message 'instanceDescriptorBuffer';
    procedure setInstanceDescriptorBuffer(newValue: MTL4BufferRange); message 'setInstanceDescriptorBuffer:';
    function instanceDescriptorStride: NSUInteger; message 'instanceDescriptorStride';
    procedure setInstanceDescriptorStride(newValue: NSUInteger); message 'setInstanceDescriptorStride:';
    function maxInstanceCount: NSUInteger; message 'maxInstanceCount';
    procedure setMaxInstanceCount(newValue: NSUInteger); message 'setMaxInstanceCount:';
    function instanceCountBuffer: MTL4BufferRange; message 'instanceCountBuffer';
    procedure setInstanceCountBuffer(newValue: MTL4BufferRange); message 'setInstanceCountBuffer:';
    function instanceDescriptorType: MTLAccelerationStructureInstanceDescriptorType; message 'instanceDescriptorType';
    procedure setInstanceDescriptorType(newValue: MTLAccelerationStructureInstanceDescriptorType); message 'setInstanceDescriptorType:';
    function motionTransformBuffer: MTL4BufferRange; message 'motionTransformBuffer';
    procedure setMotionTransformBuffer(newValue: MTL4BufferRange); message 'setMotionTransformBuffer:';
    function maxMotionTransformCount: NSUInteger; message 'maxMotionTransformCount';
    procedure setMaxMotionTransformCount(newValue: NSUInteger); message 'setMaxMotionTransformCount:';
    function motionTransformCountBuffer: MTL4BufferRange; message 'motionTransformCountBuffer';
    procedure setMotionTransformCountBuffer(newValue: MTL4BufferRange); message 'setMotionTransformCountBuffer:';
    function instanceTransformationMatrixLayout: MTLMatrixLayout; message 'instanceTransformationMatrixLayout';
    procedure setInstanceTransformationMatrixLayout(newValue: MTLMatrixLayout); message 'setInstanceTransformationMatrixLayout:';
    function motionTransformType: MTLTransformType; message 'motionTransformType';
    procedure setMotionTransformType(newValue: MTLTransformType); message 'setMotionTransformType:';
    function motionTransformStride: NSUInteger; message 'motionTransformStride';
    procedure setMotionTransformStride(newValue: NSUInteger); message 'setMotionTransformStride:';
  end;

  MTL4LibraryFunctionDescriptor = objcclass external (MTL4FunctionDescriptor)
    function name: NSString; message 'name';
    procedure setName(newValue: NSString); message 'setName:';
    function library_: MTLLibraryProtocol; message 'library';
    procedure setLibrary(newValue: MTLLibraryProtocol); message 'setLibrary:';
  end;

  MTL4SpecializedFunctionDescriptor = objcclass external (MTL4FunctionDescriptor)
    function functionDescriptor: MTL4FunctionDescriptor; message 'functionDescriptor';
    procedure setFunctionDescriptor(newValue: MTL4FunctionDescriptor); message 'setFunctionDescriptor:';
    function specializedName: NSString; message 'specializedName';
    procedure setSpecializedName(newValue: NSString); message 'setSpecializedName:';
    function constantValues: MTLFunctionConstantValues; message 'constantValues';
    procedure setConstantValues(newValue: MTLFunctionConstantValues); message 'setConstantValues:';
  end;

  MTL4StitchedFunctionDescriptor = objcclass external (MTL4FunctionDescriptor)
    function functionGraph: MTLFunctionStitchingGraph; message 'functionGraph';
    procedure setFunctionGraph(newValue: MTLFunctionStitchingGraph); message 'setFunctionGraph:';
    function functionDescriptors: NSArray; message 'functionDescriptors';
    procedure setFunctionDescriptors(newValue: NSArray); message 'setFunctionDescriptors:';
  end;

  MTL4PipelineOptions = objcclass external (NSObject, NSCopyingProtocol)
    function shaderValidation: MTLShaderValidation; message 'shaderValidation';
    procedure setShaderValidation(newValue: MTLShaderValidation); message 'setShaderValidation:';
    function shaderReflection: MTL4ShaderReflection; message 'shaderReflection';
    procedure setShaderReflection(newValue: MTL4ShaderReflection); message 'setShaderReflection:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4StaticLinkingDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    function functionDescriptors: NSArray; message 'functionDescriptors';
    procedure setFunctionDescriptors(newValue: NSArray); message 'setFunctionDescriptors:';
    function privateFunctionDescriptors: NSArray; message 'privateFunctionDescriptors';
    procedure setPrivateFunctionDescriptors(newValue: NSArray); message 'setPrivateFunctionDescriptors:';
    function groups: NSDictionary; message 'groups';
    procedure setGroups(newValue: NSDictionary); message 'setGroups:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4RenderPipelineColorAttachmentDescriptor = objcclass external (NSObject, NSCopyingProtocol)
    procedure reset; message 'reset';
    function pixelFormat: MTLPixelFormat; message 'pixelFormat';
    procedure setPixelFormat(newValue: MTLPixelFormat); message 'setPixelFormat:';
    function blendingState: MTL4BlendState; message 'blendingState';
    procedure setBlendingState(newValue: MTL4BlendState); message 'setBlendingState:';
    function sourceRGBBlendFactor: MTLBlendFactor; message 'sourceRGBBlendFactor';
    procedure setSourceRGBBlendFactor(newValue: MTLBlendFactor); message 'setSourceRGBBlendFactor:';
    function destinationRGBBlendFactor: MTLBlendFactor; message 'destinationRGBBlendFactor';
    procedure setDestinationRGBBlendFactor(newValue: MTLBlendFactor); message 'setDestinationRGBBlendFactor:';
    function rgbBlendOperation: MTLBlendOperation; message 'rgbBlendOperation';
    procedure setRgbBlendOperation(newValue: MTLBlendOperation); message 'setRgbBlendOperation:';
    function sourceAlphaBlendFactor: MTLBlendFactor; message 'sourceAlphaBlendFactor';
    procedure setSourceAlphaBlendFactor(newValue: MTLBlendFactor); message 'setSourceAlphaBlendFactor:';
    function destinationAlphaBlendFactor: MTLBlendFactor; message 'destinationAlphaBlendFactor';
    procedure setDestinationAlphaBlendFactor(newValue: MTLBlendFactor); message 'setDestinationAlphaBlendFactor:';
    function alphaBlendOperation: MTLBlendOperation; message 'alphaBlendOperation';
    procedure setAlphaBlendOperation(newValue: MTLBlendOperation); message 'setAlphaBlendOperation:';
    function writeMask: MTLColorWriteMask; message 'writeMask';
    procedure setWriteMask(newValue: MTLColorWriteMask); message 'setWriteMask:';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4RenderPipelineColorAttachmentDescriptorArray = objcclass external (NSObject, NSCopyingProtocol)
    function objectAtIndexedSubscript(attachmentIndex: NSUInteger): MTL4RenderPipelineColorAttachmentDescriptor; message 'objectAtIndexedSubscript:';
    procedure setObject_atIndexedSubscript(attachment: MTL4RenderPipelineColorAttachmentDescriptor; attachmentIndex: NSUInteger); message 'setObject:atIndexedSubscript:';
    procedure reset; message 'reset';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
  end;

  MTL4MachineLearningPipelineReflection = objcclass external (NSObject)
    function bindings: NSArray; message 'bindings';
  end;

  MTL4TileRenderPipelineDescriptor = objcclass external (MTL4PipelineDescriptor)
    procedure reset; message 'reset';
    function tileFunctionDescriptor: MTL4FunctionDescriptor; message 'tileFunctionDescriptor';
    procedure setTileFunctionDescriptor(newValue: MTL4FunctionDescriptor); message 'setTileFunctionDescriptor:';
    function rasterSampleCount: NSUInteger; message 'rasterSampleCount';
    procedure setRasterSampleCount(newValue: NSUInteger); message 'setRasterSampleCount:';
    function colorAttachments: MTLTileRenderPipelineColorAttachmentDescriptorArray; message 'colorAttachments';
    function threadgroupSizeMatchesTileSize: ObjCBOOL; message 'threadgroupSizeMatchesTileSize';
    procedure setThreadgroupSizeMatchesTileSize(newValue: ObjCBOOL); message 'setThreadgroupSizeMatchesTileSize:';
    function maxTotalThreadsPerThreadgroup: NSUInteger; message 'maxTotalThreadsPerThreadgroup';
    procedure setMaxTotalThreadsPerThreadgroup(newValue: NSUInteger); message 'setMaxTotalThreadsPerThreadgroup:';
    function requiredThreadsPerThreadgroup: MTLSize; message 'requiredThreadsPerThreadgroup';
    procedure setRequiredThreadsPerThreadgroup(newValue: MTLSize); message 'setRequiredThreadsPerThreadgroup:';
    function staticLinkingDescriptor: MTL4StaticLinkingDescriptor; message 'staticLinkingDescriptor';
    procedure setStaticLinkingDescriptor(newValue: MTL4StaticLinkingDescriptor); message 'setStaticLinkingDescriptor:';
    function supportBinaryLinking: ObjCBOOL; message 'supportBinaryLinking';
    procedure setSupportBinaryLinking(newValue: ObjCBOOL); message 'setSupportBinaryLinking:';
  end;

  MTL4MeshRenderPipelineDescriptor = objcclass external (MTL4PipelineDescriptor)
    procedure reset; message 'reset';
    function objectFunctionDescriptor: MTL4FunctionDescriptor; message 'objectFunctionDescriptor';
    procedure setObjectFunctionDescriptor(newValue: MTL4FunctionDescriptor); message 'setObjectFunctionDescriptor:';
    function meshFunctionDescriptor: MTL4FunctionDescriptor; message 'meshFunctionDescriptor';
    procedure setMeshFunctionDescriptor(newValue: MTL4FunctionDescriptor); message 'setMeshFunctionDescriptor:';
    function fragmentFunctionDescriptor: MTL4FunctionDescriptor; message 'fragmentFunctionDescriptor';
    procedure setFragmentFunctionDescriptor(newValue: MTL4FunctionDescriptor); message 'setFragmentFunctionDescriptor:';
    function maxTotalThreadsPerObjectThreadgroup: NSUInteger; message 'maxTotalThreadsPerObjectThreadgroup';
    procedure setMaxTotalThreadsPerObjectThreadgroup(newValue: NSUInteger); message 'setMaxTotalThreadsPerObjectThreadgroup:';
    function maxTotalThreadsPerMeshThreadgroup: NSUInteger; message 'maxTotalThreadsPerMeshThreadgroup';
    procedure setMaxTotalThreadsPerMeshThreadgroup(newValue: NSUInteger); message 'setMaxTotalThreadsPerMeshThreadgroup:';
    function requiredThreadsPerObjectThreadgroup: MTLSize; message 'requiredThreadsPerObjectThreadgroup';
    procedure setRequiredThreadsPerObjectThreadgroup(newValue: MTLSize); message 'setRequiredThreadsPerObjectThreadgroup:';
    function requiredThreadsPerMeshThreadgroup: MTLSize; message 'requiredThreadsPerMeshThreadgroup';
    procedure setRequiredThreadsPerMeshThreadgroup(newValue: MTLSize); message 'setRequiredThreadsPerMeshThreadgroup:';
    function objectThreadgroupSizeIsMultipleOfThreadExecutionWidth: ObjCBOOL; message 'objectThreadgroupSizeIsMultipleOfThreadExecutionWidth';
    procedure setObjectThreadgroupSizeIsMultipleOfThreadExecutionWidth(newValue: ObjCBOOL); message 'setObjectThreadgroupSizeIsMultipleOfThreadExecutionWidth:';
    function meshThreadgroupSizeIsMultipleOfThreadExecutionWidth: ObjCBOOL; message 'meshThreadgroupSizeIsMultipleOfThreadExecutionWidth';
    procedure setMeshThreadgroupSizeIsMultipleOfThreadExecutionWidth(newValue: ObjCBOOL); message 'setMeshThreadgroupSizeIsMultipleOfThreadExecutionWidth:';
    function payloadMemoryLength: NSUInteger; message 'payloadMemoryLength';
    procedure setPayloadMemoryLength(newValue: NSUInteger); message 'setPayloadMemoryLength:';
    function maxTotalThreadgroupsPerMeshGrid: NSUInteger; message 'maxTotalThreadgroupsPerMeshGrid';
    procedure setMaxTotalThreadgroupsPerMeshGrid(newValue: NSUInteger); message 'setMaxTotalThreadgroupsPerMeshGrid:';
    function rasterSampleCount: NSUInteger; message 'rasterSampleCount';
    procedure setRasterSampleCount(newValue: NSUInteger); message 'setRasterSampleCount:';
    function alphaToCoverageState: MTL4AlphaToCoverageState; message 'alphaToCoverageState';
    procedure setAlphaToCoverageState(newValue: MTL4AlphaToCoverageState); message 'setAlphaToCoverageState:';
    function alphaToOneState: MTL4AlphaToOneState; message 'alphaToOneState';
    procedure setAlphaToOneState(newValue: MTL4AlphaToOneState); message 'setAlphaToOneState:';
    function isRasterizationEnabled: ObjCBOOL; message 'isRasterizationEnabled';
    procedure setRasterizationEnabled(newValue: ObjCBOOL); message 'setRasterizationEnabled:';
    function maxVertexAmplificationCount: NSUInteger; message 'maxVertexAmplificationCount';
    procedure setMaxVertexAmplificationCount(newValue: NSUInteger); message 'setMaxVertexAmplificationCount:';
    function colorAttachments: MTL4RenderPipelineColorAttachmentDescriptorArray; message 'colorAttachments';
    function objectStaticLinkingDescriptor: MTL4StaticLinkingDescriptor; message 'objectStaticLinkingDescriptor';
    procedure setObjectStaticLinkingDescriptor(newValue: MTL4StaticLinkingDescriptor); message 'setObjectStaticLinkingDescriptor:';
    function meshStaticLinkingDescriptor: MTL4StaticLinkingDescriptor; message 'meshStaticLinkingDescriptor';
    procedure setMeshStaticLinkingDescriptor(newValue: MTL4StaticLinkingDescriptor); message 'setMeshStaticLinkingDescriptor:';
    function fragmentStaticLinkingDescriptor: MTL4StaticLinkingDescriptor; message 'fragmentStaticLinkingDescriptor';
    procedure setFragmentStaticLinkingDescriptor(newValue: MTL4StaticLinkingDescriptor); message 'setFragmentStaticLinkingDescriptor:';
    function supportObjectBinaryLinking: ObjCBOOL; message 'supportObjectBinaryLinking';
    procedure setSupportObjectBinaryLinking(newValue: ObjCBOOL); message 'setSupportObjectBinaryLinking:';
    function supportMeshBinaryLinking: ObjCBOOL; message 'supportMeshBinaryLinking';
    procedure setSupportMeshBinaryLinking(newValue: ObjCBOOL); message 'setSupportMeshBinaryLinking:';
    function supportFragmentBinaryLinking: ObjCBOOL; message 'supportFragmentBinaryLinking';
    procedure setSupportFragmentBinaryLinking(newValue: ObjCBOOL); message 'setSupportFragmentBinaryLinking:';
    function colorAttachmentMappingState: MTL4LogicalToPhysicalColorAttachmentMappingState; message 'colorAttachmentMappingState';
    procedure setColorAttachmentMappingState(newValue: MTL4LogicalToPhysicalColorAttachmentMappingState); message 'setColorAttachmentMappingState:';
    function supportIndirectCommandBuffers: MTL4IndirectCommandBufferSupportState; message 'supportIndirectCommandBuffers';
    procedure setSupportIndirectCommandBuffers(newValue: MTL4IndirectCommandBufferSupportState); message 'setSupportIndirectCommandBuffers:';
  end;

  CAMetalLayer = objcclass external (CALayer)
    function nextDrawable: CAMetalDrawableProtocol; message 'nextDrawable';
    function device: MTLDeviceProtocol; message 'device';
    procedure setDevice(newValue: MTLDeviceProtocol); message 'setDevice:';
    function preferredDevice: MTLDeviceProtocol; message 'preferredDevice';
    function pixelFormat: MTLPixelFormat; message 'pixelFormat';
    procedure setPixelFormat(newValue: MTLPixelFormat); message 'setPixelFormat:';
    function framebufferOnly: ObjCBOOL; message 'framebufferOnly';
    procedure setFramebufferOnly(newValue: ObjCBOOL); message 'setFramebufferOnly:';
    function drawableSize: CGSize; message 'drawableSize';
    procedure setDrawableSize(newValue: CGSize); message 'setDrawableSize:';
    function maximumDrawableCount: NSUInteger; message 'maximumDrawableCount';
    procedure setMaximumDrawableCount(newValue: NSUInteger); message 'setMaximumDrawableCount:';
    function presentsWithTransaction: ObjCBOOL; message 'presentsWithTransaction';
    procedure setPresentsWithTransaction(newValue: ObjCBOOL); message 'setPresentsWithTransaction:';
    function colorspace: CGColorSpaceRef; message 'colorspace';
    procedure setColorspace(newValue: CGColorSpaceRef); message 'setColorspace:';
    function wantsExtendedDynamicRangeContent: ObjCBOOL; message 'wantsExtendedDynamicRangeContent';
    procedure setWantsExtendedDynamicRangeContent(newValue: ObjCBOOL); message 'setWantsExtendedDynamicRangeContent:';
    function EDRMetadata: CAEDRMetadata; message 'EDRMetadata';
    procedure setEDRMetadata(newValue: CAEDRMetadata); message 'setEDRMetadata:';
    function displaySyncEnabled: ObjCBOOL; message 'displaySyncEnabled';
    procedure setDisplaySyncEnabled(newValue: ObjCBOOL); message 'setDisplaySyncEnabled:';
    function allowsNextDrawableTimeout: ObjCBOOL; message 'allowsNextDrawableTimeout';
    procedure setAllowsNextDrawableTimeout(newValue: ObjCBOOL); message 'setAllowsNextDrawableTimeout:';
    function developerHUDProperties: NSDictionary; message 'developerHUDProperties';
    procedure setDeveloperHUDProperties(newValue: NSDictionary); message 'setDeveloperHUDProperties:';
    function residencySet: MTLResidencySetProtocol; message 'residencySet';
  end;

  CAMetalDisplayLink = objcclass external (NSObject)
    function initWithMetalLayer(layer: CAMetalLayer): id; message 'initWithMetalLayer:';
    procedure addToRunLoop_forMode(runloop: NSRunLoop; mode: NSString); message 'addToRunLoop:forMode:';
    procedure removeFromRunLoop_forMode(runloop: NSRunLoop; mode: NSString); message 'removeFromRunLoop:forMode:';
    procedure invalidate; message 'invalidate';
    function delegate: CAMetalDisplayLinkDelegateProtocol; message 'delegate';
    procedure setDelegate(newValue: CAMetalDisplayLinkDelegateProtocol); message 'setDelegate:';
    function preferredFrameLatency: single; message 'preferredFrameLatency';
    procedure setPreferredFrameLatency(newValue: single); message 'setPreferredFrameLatency:';
    function preferredFrameRateRange: CAFrameRateRange; message 'preferredFrameRateRange';
    procedure setPreferredFrameRateRange(newValue: CAFrameRateRange); message 'setPreferredFrameRateRange:';
    function isPaused: ObjCBOOL; message 'isPaused';
    procedure setPaused(newValue: ObjCBOOL); message 'setPaused:';
  end;

  CAMetalDisplayLinkUpdate = objcclass external (NSObject)
    function drawable: CAMetalDrawableProtocol; message 'drawable';
    function targetTimestamp: CFTimeInterval; message 'targetTimestamp';
    function targetPresentationTimestamp: CFTimeInterval; message 'targetPresentationTimestamp';
  end;

  CAEDRMetadata = objcclass external (NSObject, NSCopyingProtocol, NSSecureCodingProtocol)
    class function new: id; message 'new';
    function init: id; message 'init';
    class function HDR10MetadataWithDisplayInfo_contentInfo_opticalOutputScale(displayData: NSData; contentData: NSData; scale: single): CAEDRMetadata; message 'HDR10MetadataWithDisplayInfo:contentInfo:opticalOutputScale:';
    class function HDR10MetadataWithMinLuminance_maxLuminance_opticalOutputScale(minNits: single; maxNits: single; scale: single): CAEDRMetadata; message 'HDR10MetadataWithMinLuminance:maxLuminance:opticalOutputScale:';
    class function HLGMetadataWithAmbientViewingEnvironment(data: NSData): CAEDRMetadata; message 'HLGMetadataWithAmbientViewingEnvironment:';
    class function HLGMetadata: CAEDRMetadata; message 'HLGMetadata';
    class function isAvailable: ObjCBOOL; message 'isAvailable';
    function copyWithZone(zone: NSZonePtr): id; message 'copyWithZone:';
    procedure encodeWithCoder(aCoder: NSCoder); message 'encodeWithCoder:';
    function initWithCoder(aDecoder: NSCoder): id; message 'initWithCoder:';
    class function supportsSecureCoding: ObjCBOOL; message 'supportsSecureCoding';
  end;

function MTLCreateSystemDefaultDevice: MTLDeviceProtocol; cdecl; external;
function MTLCopyAllDevices: NSArray; cdecl; external;
function MTLCopyAllDevicesWithObserver(observer: idPtr; handler: MTLDeviceNotificationHandler): NSArray; cdecl; external;
procedure MTLRemoveDeviceObserver(observer: id); cdecl; external;
function MTLIOCompressionContextDefaultChunkSize: size_t; cdecl; external;
function MTLIOCreateCompressionContext(path: PAnsiChar; type_: MTLIOCompressionMethod; chunkSize: size_t): MTLIOCompressionContext; cdecl; external;
procedure MTLIOCompressionContextAppendData(context: MTLIOCompressionContext; data: pointer; size: size_t); cdecl; external;
function MTLIOFlushAndDestroyCompressionContext(context: MTLIOCompressionContext): MTLIOCompressionStatus; cdecl; external;
function CAFrameRateRangeMake(minimum: single; maximum: single; preferred: single): CAFrameRateRange; cdecl; external;
function CAFrameRateRangeIsEqualToRange(range: CAFrameRateRange; other: CAFrameRateRange): cbool; cdecl; external;

var
  MTLTensorDomain: NSString; cvar; external;
  MTLLibraryErrorDomain: NSString; cvar; external;
  MTLCommonCounterTimestamp: MTLCommonCounter; cvar; external;
  MTLCommonCounterTessellationInputPatches: MTLCommonCounter; cvar; external;
  MTLCommonCounterVertexInvocations: MTLCommonCounter; cvar; external;
  MTLCommonCounterPostTessellationVertexInvocations: MTLCommonCounter; cvar; external;
  MTLCommonCounterClipperInvocations: MTLCommonCounter; cvar; external;
  MTLCommonCounterClipperPrimitivesOut: MTLCommonCounter; cvar; external;
  MTLCommonCounterFragmentInvocations: MTLCommonCounter; cvar; external;
  MTLCommonCounterFragmentsPassed: MTLCommonCounter; cvar; external;
  MTLCommonCounterComputeKernelInvocations: MTLCommonCounter; cvar; external;
  MTLCommonCounterTotalCycles: MTLCommonCounter; cvar; external;
  MTLCommonCounterVertexCycles: MTLCommonCounter; cvar; external;
  MTLCommonCounterTessellationCycles: MTLCommonCounter; cvar; external;
  MTLCommonCounterPostTessellationVertexCycles: MTLCommonCounter; cvar; external;
  MTLCommonCounterFragmentCycles: MTLCommonCounter; cvar; external;
  MTLCommonCounterRenderTargetWriteCycles: MTLCommonCounter; cvar; external;
  MTLCommonCounterSetTimestamp: MTLCommonCounterSet; cvar; external;
  MTLCommonCounterSetStageUtilization: MTLCommonCounterSet; cvar; external;
  MTLCommonCounterSetStatistic: MTLCommonCounterSet; cvar; external;
  MTLCounterErrorDomain: NSString; cvar; external;
  MTLDeviceWasAddedNotification: MTLDeviceNotificationName; cvar; external;
  MTLDeviceRemovalRequestedNotification: MTLDeviceNotificationName; cvar; external;
  MTLDeviceWasRemovedNotification: MTLDeviceNotificationName; cvar; external;
  MTLDeviceErrorDomain: NSString; cvar; external;
  MTLCommandBufferErrorDomain: NSString; cvar; external;
  MTLCommandBufferEncoderInfoErrorKey: NSString; cvar; external;
  MTL4CommandQueueErrorDomain: NSString; cvar; external;
  MTLCaptureErrorDomain: NSString; cvar; external;
  MTLDynamicLibraryDomain: NSString; cvar; external;
  MTLLogStateErrorDomain: NSString; cvar; external;
  MTLBinaryArchiveDomain: NSString; cvar; external;
  MTLIOErrorDomain: NSString; cvar; external;
  CAFrameRateRangeDefault: CAFrameRateRange; cvar; external;

{$define INTERFACE}
{$i metalinline.inc}
{$undef INTERFACE}

implementation

{$i metalinline.inc}

end.
