// Config ini (acsetup.cfg) parser: IniFile line parser and IniUtil config tree, then write back.
#include "common.h"
#include "util/inifile.h"
#include "util/ini_util.h"
using namespace AGS::Common;

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    IniFile ini;
    ini.Read(InputStream(data, size));
    std::vector<uint8_t> buf;
    ini.Write(std::make_unique<Stream>(std::make_unique<VectorStream>(buf, kStream_Write)));
    ConfigTree tree;
    IniUtil::Read(InputStream(data, size), tree);
    return 0;
}
