// WFN bitmap font reader (fonts loaded from game data, agsfntN.wfn).
#include "common.h"
#include "font/wfnfont.h"
using namespace AGS::Common;

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    auto in = InputStream(data, size);
    WFNFont font;
    font.ReadFromFile(in.get(), size);
    volatile unsigned sum = 0;
    for (size_t c = 0; c < font.GetCharCount(); ++c)
    {
        const WFNChar &ch = font.GetChar((uint16_t)c);
        sum += ch.Width + ch.Height;
        if (ch.Data && ch.Width > 0 && ch.Height > 0)
            sum += ch.Data[0];
    }
    return 0;
}
