// Compiled translation (.tra): the format the engine loads via --translation / game setup.
#include "common.h"
#include "data/tra_file.h"
using namespace AGS::Common;

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    TestTraGameID(0, "", InputStream(data, size));
    Translation tra;
    HError err = ReadTraData(tra, InputStream(data, size));
    if (!err)
        return 0;
    // Round-trip what was parsed, as `trac -u` does with the in-memory result.
    std::vector<uint8_t> buf;
    WriteTraData(tra, std::make_unique<Stream>(std::make_unique<VectorStream>(buf, kStream_Write)));
    return 0;
}
