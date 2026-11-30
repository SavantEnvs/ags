// Game.agf project XML -> compiled game data, as `agf2dta Game.agf game28.dta` runs it, then the
// dialog scripts it holds -> AGS script, as `agf2dlgasc` (Tools/agf2dlgasc/main.cpp) runs it.
// AGFReader::Open only takes a filename, so the input is written to a scratch file under $TMPDIR.
#include <cstdio>
#include <cstdlib>
#include <string>
#include <unistd.h>
#include "common.h"
#include "data/agfreader.h"
#include "data/data_file_writer.h"
#include "data/dialogscriptconv.h"
using namespace AGS::Common;
using namespace AGS;

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    const char *tmp = getenv("TMPDIR");
    std::string path = std::string(tmp && *tmp ? tmp : "/tmp") + "/fuzz_agf_XXXXXX";
    int fd = mkstemp(&path[0]);
    if (fd < 0)
        return 0;
    size_t off = 0;
    while (off < size)
    {
        ssize_t n = write(fd, data + off, size - off);
        if (n <= 0)
            break;
        off += (size_t)n;
    }
    close(fd);

    AGF::AGFReader reader;
    HError err = reader.Open(path.c_str());
    if (err)
    {
        DataUtil::GameData game{};
        AGF::ReadGameData(game, reader);
        std::vector<uint8_t> buf;
        DataUtil::WriteGameData28(game, std::make_unique<Stream>(std::make_unique<VectorStream>(buf, kStream_Write)));

        DataUtil::GameRef game_ref;
        AGF::ReadGameRef(game_ref, reader);
        AGF::Dialogs p_dialogs;
        AGF::Dialog p_dialog;
        std::vector<AGF::DocElem> dlg_elems;
        p_dialogs.GetAll(reader.GetGameRoot(), dlg_elems);
        for (size_t i = 0; i < game_ref.Dialogs.size() && i < dlg_elems.size(); ++i)
        {
            const String dialog_script = p_dialog.ReadScript(dlg_elems[i]);
            DataUtil::DialogScriptConverter conv(dialog_script, game_ref, game_ref.Dialogs[i]);
            String script = conv.Convert();
            (void)script;
        }
    }
    reader.Close();
    unlink(path.c_str());
    return 0;
}
