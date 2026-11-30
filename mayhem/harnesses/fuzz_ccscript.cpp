// Compiled script object (SCOM): code, data, strings, fixups, imports, exports and sections, as the
// engine loads globalscript/room/dialog scripts from game data.
#include "common.h"
#include "script/cc_script.h"
#include "script/cc_common.h"
using namespace AGS::Common;

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    auto in = InputStream(data, size);
    ccScript *s = ccScript::CreateFromStream("fuzz", in.get());
    delete s;
    cc_clear_error();
    return 0;
}
