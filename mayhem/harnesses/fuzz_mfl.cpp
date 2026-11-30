// Asset library (MFL: .ags / game exe with attached data) header + table of contents, as the engine's
// AssetManager and `agspak -l` read it.
#include "common.h"
#include "data/multifilelib.h"
using namespace AGS::Common;

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    auto in = InputStream(data, size);
    AssetLibInfo lib;
    MFLUtil::ReadHeader(lib, in.get());
    return 0;
}
