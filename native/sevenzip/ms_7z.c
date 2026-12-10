#include "Precomp.h"

#include <stdlib.h>
#include <string.h>

#include "7z.h"
#include "7zAlloc.h"
#include "7zCrc.h"
#include "7zFile.h"

#ifdef _WIN32
#include <windows.h>
#endif

#define MS7Z_INPUT_BUFFER ((size_t)1 << 18)
#define MS7Z_END (-2)
#define MS7Z_ERROR_OPEN 200
#define MS7Z_ERROR_TOO_BIG 201

static const ISzAlloc ms7zAlloc = { SzAlloc, SzFree };

typedef struct
{
  CFileInStream archiveStream;
  CLookToRead2 lookStream;
  CSzArEx db;
  UInt32 next;
  UInt32 current;
  UInt32 blockIndex;
  Byte *outBuffer;
  size_t outBufferSize;
  UInt16 *name;
  size_t nameCapacity;
  double maxBlock;
  int fileOpen;
} Ms7zHandle;

static int ms7zCrcReady = 0;

static size_t ms7zUtf8(const UInt16 *src, char *dest, size_t capacity)
{
  size_t out = 0;
  size_t i = 0;
  while (src[i] != 0)
  {
    UInt32 code = src[i++];
    if (code >= 0xD800 && code <= 0xDBFF && src[i] >= 0xDC00 && src[i] <= 0xDFFF)
    {
      code = 0x10000 + ((code - 0xD800) << 10) + (src[i] - 0xDC00);
      i++;
    }
    char bytes[4];
    size_t count;
    if (code < 0x80)
    {
      bytes[0] = (char)code;
      count = 1;
    }
    else if (code < 0x800)
    {
      bytes[0] = (char)(0xC0 | (code >> 6));
      bytes[1] = (char)(0x80 | (code & 0x3F));
      count = 2;
    }
    else if (code < 0x10000)
    {
      bytes[0] = (char)(0xE0 | (code >> 12));
      bytes[1] = (char)(0x80 | ((code >> 6) & 0x3F));
      bytes[2] = (char)(0x80 | (code & 0x3F));
      count = 3;
    }
    else
    {
      bytes[0] = (char)(0xF0 | (code >> 18));
      bytes[1] = (char)(0x80 | ((code >> 12) & 0x3F));
      bytes[2] = (char)(0x80 | ((code >> 6) & 0x3F));
      bytes[3] = (char)(0x80 | (code & 0x3F));
      count = 4;
    }
    if (out + count + 1 > capacity) break;
    memcpy(dest + out, bytes, count);
    out += count;
  }
  dest[out] = 0;
  return out;
}

static WRes ms7zOpenFile(CSzFile *file, const char *path)
{
#ifdef _WIN32
  int length = MultiByteToWideChar(CP_UTF8, 0, path, -1, NULL, 0);
  if (length <= 0) return InFile_Open(file, path);
  WCHAR *wide = (WCHAR *)malloc((size_t)length * sizeof(WCHAR));
  if (wide == NULL) return 1;
  MultiByteToWideChar(CP_UTF8, 0, path, -1, wide, length);
  WRes result = InFile_OpenW(file, wide);
  free(wide);
  return result;
#else
  return InFile_Open(file, path);
#endif
}

void *ms7z_open(const char *path, double maxBlock, int *error)
{
  Ms7zHandle *handle = (Ms7zHandle *)calloc(1, sizeof(Ms7zHandle));
  SRes res;
  if (handle == NULL)
  {
    *error = SZ_ERROR_MEM;
    return NULL;
  }
  if (!ms7zCrcReady)
  {
    CrcGenerateTable();
    ms7zCrcReady = 1;
  }
  if (ms7zOpenFile(&handle->archiveStream.file, path) != 0)
  {
    free(handle);
    *error = MS7Z_ERROR_OPEN;
    return NULL;
  }
  handle->fileOpen = 1;
  FileInStream_CreateVTable(&handle->archiveStream);
  handle->archiveStream.wres = 0;
  LookToRead2_CreateVTable(&handle->lookStream, False);
  handle->lookStream.buf = (Byte *)ISzAlloc_Alloc(&ms7zAlloc, MS7Z_INPUT_BUFFER);
  if (handle->lookStream.buf == NULL)
  {
    File_Close(&handle->archiveStream.file);
    free(handle);
    *error = SZ_ERROR_MEM;
    return NULL;
  }
  handle->lookStream.bufSize = MS7Z_INPUT_BUFFER;
  handle->lookStream.realStream = &handle->archiveStream.vt;
  LookToRead2_INIT(&handle->lookStream)
  SzArEx_Init(&handle->db);
  res = SzArEx_Open(&handle->db, &handle->lookStream.vt, &ms7zAlloc, &ms7zAlloc);
  if (res != SZ_OK)
  {
    SzArEx_Free(&handle->db, &ms7zAlloc);
    ISzAlloc_Free(&ms7zAlloc, handle->lookStream.buf);
    File_Close(&handle->archiveStream.file);
    free(handle);
    *error = res;
    return NULL;
  }
  handle->blockIndex = 0xFFFFFFFF;
  handle->maxBlock = maxBlock;
  *error = 0;
  return handle;
}

int ms7z_count(void *raw)
{
  Ms7zHandle *handle = (Ms7zHandle *)raw;
  return (int)handle->db.NumFiles;
}

int ms7z_next(void *raw, char *name, int capacity, int *isDirectory, double *size)
{
  Ms7zHandle *handle = (Ms7zHandle *)raw;
  size_t length;
  if (handle->next >= handle->db.NumFiles) return MS7Z_END;
  handle->current = handle->next++;
  length = SzArEx_GetFileNameUtf16(&handle->db, handle->current, NULL);
  if (length > handle->nameCapacity || handle->name == NULL)
  {
    free(handle->name);
    handle->name = (UInt16 *)malloc((length + 1) * sizeof(UInt16));
    if (handle->name == NULL)
    {
      handle->nameCapacity = 0;
      return SZ_ERROR_MEM;
    }
    handle->nameCapacity = length;
  }
  SzArEx_GetFileNameUtf16(&handle->db, handle->current, handle->name);
  handle->name[length > 0 ? length - 1 : 0] = 0;
  ms7zUtf8(handle->name, name, (size_t)capacity);
  *isDirectory = SzArEx_IsDir(&handle->db, handle->current) ? 1 : 0;
  *size = *isDirectory ? 0 : (double)SzArEx_GetFileSize(&handle->db, handle->current);
  return 0;
}

int ms7z_read(void *raw, unsigned char **data, double *length)
{
  Ms7zHandle *handle = (Ms7zHandle *)raw;
  size_t offset = 0;
  size_t processed = 0;
  SRes res;
  UInt32 folder = handle->db.FileToFolder[handle->current];
  if (folder != (UInt32)-1 && handle->maxBlock > 0)
  {
    UInt64 unpacked = SzAr_GetFolderUnpackSize(&handle->db.db, folder);
    if ((double)unpacked > handle->maxBlock) return MS7Z_ERROR_TOO_BIG;
  }
  res = SzArEx_Extract(&handle->db, &handle->lookStream.vt, handle->current, &handle->blockIndex, &handle->outBuffer, &handle->outBufferSize, &offset,
    &processed, &ms7zAlloc, &ms7zAlloc);
  if (res != SZ_OK) return res;
  *data = handle->outBuffer == NULL ? NULL : handle->outBuffer + offset;
  *length = (double)processed;
  return 0;
}

void ms7z_close(void *raw)
{
  Ms7zHandle *handle = (Ms7zHandle *)raw;
  if (handle == NULL) return;
  ISzAlloc_Free(&ms7zAlloc, handle->outBuffer);
  SzArEx_Free(&handle->db, &ms7zAlloc);
  ISzAlloc_Free(&ms7zAlloc, handle->lookStream.buf);
  if (handle->fileOpen) File_Close(&handle->archiveStream.file);
  free(handle->name);
  free(handle);
}
