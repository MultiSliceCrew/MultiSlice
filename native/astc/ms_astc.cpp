#include <stdint.h>
#include <stdlib.h>
#include <string.h>

namespace basisu_astc
{
	namespace astc
	{
		bool decompress_ldr(uint8_t *pDst, const uint8_t *data, bool isSRGB, int blockWidth, int blockHeight, bool rejectVoidExtentNaNInf);
	}
}

extern "C" int msastc_info(const unsigned char *file, int length, int *width, int *height, int *blockWidth, int *blockHeight)
{
	if (file == NULL || length < 16) return 1;
	if (file[0] != 0x13 || file[1] != 0xAB || file[2] != 0xA1 || file[3] != 0x5C) return 2;
	*blockWidth = file[4];
	*blockHeight = file[5];
	*width = file[7] | (file[8] << 8) | (file[9] << 16);
	*height = file[10] | (file[11] << 8) | (file[12] << 16);
	if (*blockWidth < 4 || *blockWidth > 12 || *blockHeight < 4 || *blockHeight > 12 || file[6] != 1) return 3;
	if (*width <= 0 || *height <= 0 || *width > 16384 || *height > 16384) return 4;
	return 0;
}

extern "C" int msastc_decode(const unsigned char *file, int length, unsigned char *out)
{
	int width = 0, height = 0, blockWidth = 0, blockHeight = 0;
	int status = msastc_info(file, length, &width, &height, &blockWidth, &blockHeight);
	if (status != 0) return status;

	const int blocksX = (width + blockWidth - 1) / blockWidth;
	const int blocksY = (height + blockHeight - 1) / blockHeight;
	if (16 + (long long)blocksX * blocksY * 16 > length) return 5;

	uint8_t pixels[12 * 12 * 4];
	const unsigned char *block = file + 16;
	int failed = 0;

	for (int by = 0; by < blocksY; by++)
	{
		for (int bx = 0; bx < blocksX; bx++, block += 16)
		{
			if (!basisu_astc::astc::decompress_ldr(pixels, block, false, blockWidth, blockHeight, false))
			{
				memset(pixels, 0, sizeof(pixels));
				failed++;
			}

			for (int y = 0; y < blockHeight; y++)
			{
				const int py = by * blockHeight + y;
				if (py >= height) break;
				const int columns = (bx * blockWidth + blockWidth > width) ? width - bx * blockWidth : blockWidth;
				memcpy(out + ((size_t)py * width + bx * blockWidth) * 4, pixels + y * blockWidth * 4, (size_t)columns * 4);
			}
		}
	}

	return failed > 0 && failed == blocksX * blocksY ? 6 : 0;
}
