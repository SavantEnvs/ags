// Translation source (.trs) text parser, as `trac in.trs out.tra` runs it.
#include "common.h"
#include "data/tra_file.h"
#include "data/tra_utils.h"
using namespace AGS::Common;

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    Translation tra;
    HError err = AGS::DataUtil::ReadTRS(tra, InputStream(data, size));
    if (!err)
        return 0;
    std::vector<uint8_t> buf;
    AGS::DataUtil::WriteTRA(tra, std::make_unique<Stream>(std::make_unique<VectorStream>(buf, kStream_Write)));
    return 0;
}
