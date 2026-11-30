// Room file (.crm): header, block list (main, objects, script, properties, compressed masks and
// backgrounds), then the version upgrade pass, as LoadRoom and `crmpak` run it.
#include "common.h"
#include "game/room_file.h"
#include "game/roomdata.h"
using namespace AGS::Common;

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    RoomDataSource src(String(), InputStream(data, size));
    HRoomFileError err = OpenRoomFile(src);
    if (!err)
        return 0;
    RoomDataExt room;
    room.InitDefaults();
    err = ReadRoomData(&room, std::move(src.InputStream), src.DataVersion);
    if (!err)
        return 0;
    // No game sprite table, as `crmpak` (Tools/crmpak/commands.cpp) calls it.
    UpdateRoomData(&room, src.DataVersion, false, nullptr);
    return 0;
}
