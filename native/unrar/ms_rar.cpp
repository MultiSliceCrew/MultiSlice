#include "rar.hpp"
#include <stdlib.h>
#include <string.h>

struct MsRarEntryBuffer
{
  unsigned char *data;
  size_t size;
  size_t capacity;
  bool overflow;
};

struct MsRarHandle
{
  HANDLE archive;
  RARHeaderDataEx header;
  MsRarEntryBuffer buffer;
};

static int CALLBACK msRarCallback(UINT message, LPARAM userData, LPARAM p1, LPARAM p2)
{
  MsRarEntryBuffer *buffer = (MsRarEntryBuffer *)userData;
  if (message == UCM_NEEDPASSWORD || message == UCM_NEEDPASSWORDW || message == UCM_CHANGEVOLUME || message == UCM_CHANGEVOLUMEW) return -1;
  if (message == UCM_LARGEDICT) return 0;
  if (message != UCM_PROCESSDATA || buffer == NULL) return 1;
  size_t length = (size_t)p2;
  if (buffer->size + length > buffer->capacity)
  {
    size_t next = buffer->capacity == 0 ? 65536 : buffer->capacity;
    while (next < buffer->size + length) next *= 2;
    unsigned char *grown = (unsigned char *)realloc(buffer->data, next);
    if (grown == NULL)
    {
      buffer->overflow = true;
      return -1;
    }
    buffer->data = grown;
    buffer->capacity = next;
  }
  memcpy(buffer->data + buffer->size, (const void *)p1, length);
  buffer->size += length;
  return 1;
}

extern "C" void *msrar_open(const char *path, int *error)
{
  std::wstring widePath;
  UtfToWide(path, widePath);
  RAROpenArchiveDataEx data;
  memset(&data, 0, sizeof(data));
  data.ArcNameW = (wchar_t *)widePath.c_str();
  data.OpenMode = RAR_OM_EXTRACT;
  HANDLE archive = RAROpenArchiveEx(&data);
  if (archive == NULL || data.OpenResult != ERAR_SUCCESS)
  {
    *error = data.OpenResult == 0 ? ERAR_UNKNOWN : (int)data.OpenResult;
    if (archive != NULL) RARCloseArchive(archive);
    return NULL;
  }
  MsRarHandle *handle = new MsRarHandle();
  memset(&handle->header, 0, sizeof(handle->header));
  handle->archive = archive;
  handle->buffer.data = NULL;
  handle->buffer.size = 0;
  handle->buffer.capacity = 0;
  handle->buffer.overflow = false;
  RARSetCallback(archive, msRarCallback, (LPARAM)&handle->buffer);
  *error = 0;
  return handle;
}

extern "C" int msrar_next(void *raw, char *name, int capacity, int *isDirectory, double *size)
{
  MsRarHandle *handle = (MsRarHandle *)raw;
  memset(&handle->header, 0, sizeof(handle->header));
  int result = RARReadHeaderEx(handle->archive, &handle->header);
  if (result != ERAR_SUCCESS) return result;
  std::string utf;
  WideToUtf(std::wstring(handle->header.FileNameW), utf);
  strncpy(name, utf.c_str(), (size_t)capacity - 1);
  name[capacity - 1] = 0;
  *isDirectory = (handle->header.Flags & RHDF_DIRECTORY) != 0 ? 1 : 0;
  *size = (double)handle->header.UnpSize + (double)handle->header.UnpSizeHigh * 4294967296.0;
  return 0;
}

extern "C" int msrar_read(void *raw, unsigned char **data, int *length)
{
  MsRarHandle *handle = (MsRarHandle *)raw;
  handle->buffer.size = 0;
  handle->buffer.overflow = false;
  int result = RARProcessFileW(handle->archive, RAR_TEST, NULL, NULL);
  if (result != ERAR_SUCCESS) return result;
  if (handle->buffer.overflow || handle->buffer.size > 0x7fffffff) return ERAR_NO_MEMORY;
  *data = handle->buffer.data;
  *length = (int)handle->buffer.size;
  return 0;
}

extern "C" int msrar_skip(void *raw)
{
  MsRarHandle *handle = (MsRarHandle *)raw;
  return RARProcessFileW(handle->archive, RAR_SKIP, NULL, NULL);
}

extern "C" void msrar_close(void *raw)
{
  MsRarHandle *handle = (MsRarHandle *)raw;
  if (handle == NULL) return;
  RARCloseArchive(handle->archive);
  free(handle->buffer.data);
  delete handle;
}
