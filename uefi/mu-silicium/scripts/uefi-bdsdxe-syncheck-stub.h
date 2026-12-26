#ifndef STUB_H
#define STUB_H
#include <stddef.h>
typedef unsigned long long UINTN; typedef unsigned char UINT8; typedef unsigned short UINT16;
typedef unsigned int UINT32; typedef unsigned long long UINT64; typedef char CHAR8;
typedef unsigned short CHAR16; typedef unsigned char BOOLEAN; typedef UINTN EFI_STATUS;
typedef void *EFI_HANDLE; typedef unsigned long long EFI_LBA;
#define STATIC static
#define IN
#define OUT
#define CONST const
#define VOID void
#define TRUE 1
#define FALSE 0
#define EFI_SUCCESS 0
#define EFI_NOT_FOUND 14
#define EFI_ERROR(s) ((long long)(s) < 0)
#define NULL ((void*)0)
#define ARRAY_SIZE(a) (sizeof(a)/sizeof((a)[0]))
typedef struct { UINT32 Data1; UINT16 Data2, Data3; UINT8 Data4[8]; } EFI_GUID;
typedef struct { UINT16 Year, Month, Day, Hour, Minute, Second; } EFI_TIME;
typedef struct { UINT8 Type; UINT8 SubType; UINT8 Length[2]; } EFI_DEVICE_PATH_PROTOCOL;
typedef struct { EFI_DEVICE_PATH_PROTOCOL Header; UINT32 PartitionNumber; UINT64 PartitionStart[1];
  UINT64 PartitionSize[1]; UINT8 Signature[16]; UINT8 MBRType; UINT8 SignatureType; } HARDDRIVE_DEVICE_PATH;
#define MEDIA_DEVICE_PATH 4
#define MEDIA_HARDDRIVE_DP 1
#define SIGNATURE_TYPE_GUID 2
typedef struct {
  EFI_GUID PartitionTypeGUID; EFI_GUID UniquePartitionGUID;
  EFI_LBA StartingLBA; EFI_LBA EndingLBA; UINT64 Attributes; CHAR16 PartitionName[36];
} EFI_PARTITION_INFO_GPT_T;
typedef struct {
  UINT32 Revision; UINT32 Type; UINT32 System;
  union {
    UINT8 Mbr[8];
    EFI_PARTITION_INFO_GPT_T Gpt;
  } Info;
} EFI_PARTITION_INFO_PROTOCOL;
#define PARTITION_TYPE_GPT 2
typedef struct {
  UINTN BlockSize; EFI_LBA LastBlock; BOOLEAN MediaPresent; UINT32 MediaId;
} MEDIA_T;
typedef struct {
  UINT32 MediaId; MEDIA_T *Media;
  EFI_STATUS (*ReadBlocks)(void *This, UINT32 Id, EFI_LBA Lba, UINTN Bytes, void *Buf);
  EFI_STATUS (*WriteBlocks)(void *This, UINT32 Id, EFI_LBA Lba, UINTN Bytes, void *Buf);
} EFI_BLOCK_IO;
typedef enum { AllHandles, ByRegisterNotify, ByProtocol } EFI_LOCATE_SEARCH_TYPE;
typedef struct {
  EFI_STATUS (*LocateHandleBuffer)(EFI_LOCATE_SEARCH_TYPE T, EFI_GUID *G, void *S, UINTN *C, EFI_HANDLE **H);
  EFI_STATUS (*HandleProtocol)(EFI_HANDLE H, EFI_GUID *G, void **I);
  EFI_STATUS (*ConnectController)(EFI_HANDLE H, void *a, void *b, BOOLEAN r);
  EFI_STATUS (*LoadImage)(BOOLEAN b, EFI_HANDLE p, EFI_DEVICE_PATH_PROTOCOL *d, void *s, UINTN sz, EFI_HANDLE *i);
} EFI_BOOT_SERVICES_STUB;
extern EFI_BOOT_SERVICES_STUB *gBS;
extern EFI_HANDLE gImageHandle;
extern EFI_GUID gEfiBlockIoProtocolGuid, gEfiSimpleFileSystemProtocolGuid, gEfiPartitionInfoProtocolGuid;
UINTN AsciiSPrint(CHAR8 *Buf, UINTN Sz, const CHAR8 *Fmt, ...);
UINTN SerialPortWrite(UINT8 *Buf, UINTN Len);
void ZeroMem(void *Buf, UINTN Sz);
void CopyMem(void *Dst, const void *Src, UINTN Sz);
int CompareMem(const void *a, const void *b, UINTN n);
BOOLEAN CompareGuid(const EFI_GUID *a, const EFI_GUID *b);
void FreePool(void *Buf);
void *AllocatePool(UINTN Sz);
EFI_DEVICE_PATH_PROTOCOL *DevicePathFromHandle(EFI_HANDLE H);
EFI_DEVICE_PATH_PROTOCOL *FileDevicePath(EFI_HANDLE H, CHAR16 *Path);
BOOLEAN IsDevicePathEnd(EFI_DEVICE_PATH_PROTOCOL *Dp);
UINT8 DevicePathType(EFI_DEVICE_PATH_PROTOCOL *Dp);
UINT8 DevicePathSubType(EFI_DEVICE_PATH_PROTOCOL *Dp);
EFI_DEVICE_PATH_PROTOCOL *NextDevicePathNode(EFI_DEVICE_PATH_PROTOCOL *Dp);
#endif
