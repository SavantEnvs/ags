// Shared helper for the AGS harnesses: wrap the fuzz input in AGS's own in-memory stream.
#pragma once
#include <cstdint>
#include <cstddef>
#include <memory>
#include <vector>
#include "util/memorystream.h"
#include "util/stream.h"

static inline std::unique_ptr<AGS::Common::Stream> InputStream(const uint8_t *data, size_t size)
{
    return std::make_unique<AGS::Common::Stream>(
        std::make_unique<AGS::Common::MemoryStream>(data, size));
}
