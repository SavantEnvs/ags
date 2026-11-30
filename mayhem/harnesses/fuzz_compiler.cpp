// AGS script compiler: preprocessor then ccCompileText (parser + code generation), as agscc and the
// editor run it on script source.
#include <string>
#include "common.h"
#include "preproc/preprocessor.h"
#include "script/cs_compiler.h"
#include "script/cc_script.h"
#include "script/cc_common.h"
using namespace AGS::Common;

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    std::string text(reinterpret_cast<const char *>(data), size);
    cc_clear_error();
    AGS::Preprocessor::Preprocessor pp;
    pp.DefineMacro("AGS_NEW_STRINGS", "1");
    pp.DefineMacro("AGS_SUPPORTS_IFVER", "1");
    String pre = pp.Preprocess(String(text.c_str()), "fuzz.asc");
    if (pre.IsNullOrSpace() || cc_has_error())
    {
        cc_clear_error();
        return 0;
    }
    ccScript *s = ccCompileText(pre.GetCStr(), "fuzz.asc");
    delete s;
    cc_clear_error();
    return 0;
}
