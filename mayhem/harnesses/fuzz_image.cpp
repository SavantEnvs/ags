// Image readers (BMP, PCX, PNG) behind ImageFile::LoadImage. The first byte picks the format,
// standing in for the file extension LoadImage(filename) dispatches on.
#include "common.h"
#include "gfx/image_file.h"
#include "gfx/bitmapdata.h"
using namespace AGS::Common;

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    if (size < 1)
        return -1;
    static const char *exts[] = { "bmp", "pcx", "png" };
    const char *ext = exts[data[0] % 3];
    auto in = InputStream(data + 1, size - 1);
    PixelFormat fmt;
    RGB pal[256];
    PixelBuffer pb = ImageFile::LoadImage(in.get(), ext, &fmt, pal);
    (void)pb;
    return 0;
}
