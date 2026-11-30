#include <vector>
// libFuzzer flag default for every AGS target: -malloc_limit_mb=256 (libFuzzer's own default is the
// 2048 MB -rss_limit_mb). AGS's readers size their buffers from counts in the file (ccScript
// CreateFromStream, the TRA string blocks, MFL asset tables, image dimensions) and zero-fill them, so
// with the default limit an input that asks for ~1-2 GB takes seconds before it is reported as an OOM
// (tra measured 90 execs in 60 s locally vs 7.8k with this limit; ccscript 1.2k vs 3.0k). With it such
// an input is reported at once as libFuzzer's malloc-limit OOM. No input is filtered or rejected; it
// only moves the existing limit. Linked into the libFuzzer binaries only (not the -standalone
// reproducers, whose driver reads every argument as an input file). It goes in front of the other arguments, so an explicit
// -malloc_limit_mb passed to the binary still wins.
extern "C" int LLVMFuzzerInitialize(int *argc, char ***argv)
{
    static std::vector<char *> args;
    static char flag[] = "-malloc_limit_mb=256";
    args.assign(*argv, *argv + *argc);
    args.insert(args.begin() + (args.empty() ? 0 : 1), flag);
    args.push_back(nullptr);
    *argv = args.data();
    *argc = (int)args.size() - 1;
    return 0;
}
