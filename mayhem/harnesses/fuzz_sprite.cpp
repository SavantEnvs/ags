// Sprite file (acsprset.spr): header, index rebuild and every sprite's (compressed) pixel data, as the
// engine's sprite cache and `spritepak -l/-e` read it.
#include "common.h"
#include "ac/spritefile.h"
#include "gfx/bitmapdata.h"
using namespace AGS::Common;

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    SpriteFile sf;
    std::vector<SpriteDatHeader> metrics;
    HError err = sf.OpenFile(InputStream(data, size), nullptr, metrics);
    if (!err)
        return 0;
    const sprkey_t top = sf.GetTopmostSprite();
    for (sprkey_t i = 0; i <= top && i < 4096; ++i)
    {
        if (!sf.DoesSpriteExist(i))
            continue;
        PixelBuffer pb;
        sf.LoadSprite(i, pb);
        SpriteDatHeader hdr;
        std::vector<uint8_t> raw;
        sf.LoadRawData(i, hdr, raw);
    }
    return 0;
}
