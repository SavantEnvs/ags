#!/usr/bin/env bash
#
# mayhem/build.sh — build the AGS (Adventure Game Studio) fuzz harnesses and the compiler test suite.
#
# Upstream's root CMake downloads SDL2/SDL_sound/ogg/vorbis/theora/googletest even for a tools-only
# build, so we follow upstream's plain Makefiles instead (Tools/*/Makefile, Compiler/Makefile): the
# same source lists (Tools/CMakeLists.txt TOOLS_COMMON_SOURCES + Tools/data + the minimal allegro, and
# Compiler/CMakeLists.txt COMPILER_*_SOURCES), compiled out of tree under mayhem/build/ (gitignored).
# Nothing here touches the network; googletest comes from the pinned apt package libgtest-dev.
#
#   mayhem/build/fuzz/   sanitized objects ($SANITIZER_FLAGS $DEBUG_FLAGS) + fuzz_* / *-standalone
#   mayhem/build/test/   normal-flag objects + compiler_test (upstream's gtest suite), trac and agscc
set -euo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH

: "${SANITIZER_FLAGS=-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer}"
: "${DEBUG_FLAGS:=-g -gdwarf-3}"
: "${CC:=clang}" ; : "${CXX:=clang++}" ; : "${LIB_FUZZING_ENGINE:=-fsanitize=fuzzer}"
: "${MAYHEM_JOBS:=$(nproc)}"
: "${COVERAGE_FLAGS=}"
: "${SRC:=/mayhem}"
export SANITIZER_FLAGS DEBUG_FLAGS CC CXX LIB_FUZZING_ENGINE MAYHEM_JOBS COVERAGE_FLAGS

cd "$SRC"
OUT="$SRC/mayhem/build"
FUZZ="$OUT/fuzz"
TEST="$OUT/test"
mkdir -p "$FUZZ" "$TEST"

# Upstream Makefile flags (minus -DNDEBUG so the project's own asserts stay live in the fuzz build).
BASEFLAGS="-fsigned-char -fno-strict-aliasing -fwrapv -D_FILE_OFFSET_BITS=64 -DALLEGRO_STATICLINK \
 -I$SRC/Common -I$SRC/Tools -I$SRC/Compiler -I$SRC/libsrc/allegro/include -I$SRC/libsrc/tinyxml2 \
 -I$SRC/libsrc/miniz -I$SRC/libsrc/miniz_ex -I$SRC/libsrc/stb -I$SRC/libsrc/glm -w"

ALLEGRO_SRCS="libsrc/allegro/src/allegro.c libsrc/allegro/src/color.c libsrc/allegro/src/file.c
 libsrc/allegro/src/unicode.c libsrc/allegro/src/unix/ufile.c Tools/data/minallegro_inline.c"

# Tools/CMakeLists.txt: TOOLS_COMMON_SOURCES + libtools' own sources + third-party (miniz, stb, tinyxml2)
TOOLS_SRCS="Common/ac/spritefile.cpp Common/ac/characterinfo.cpp Common/ac/inventoryiteminfo.cpp
 Common/ac/mousecursor.cpp Common/ac/wordsdictionary.cpp Common/data/data_helpers.cpp
 Common/data/data_ext.cpp Common/data/multifilelib.cpp Common/data/tra_file.cpp
 Common/debug/debugmanager.cpp Common/game/customproperties.cpp Common/game/interactions.cpp
 Common/game/room_file.cpp Common/game/room_file_blocks.cpp Common/game/roomdata.cpp
 Common/gfx/bitmapdata.cpp Common/gfx/image_bmp.cpp Common/gfx/image_file.cpp Common/gfx/image_pcx.cpp
 Common/gfx/image_png.cpp Common/gfx/sprite_data_fmt.cpp Common/script/cc_common.cpp
 Common/script/cc_script.cpp Common/util/bufferedstream.cpp Common/util/cmdlineopts.cpp
 Common/util/compress.cpp Common/util/directory.cpp Common/util/file.cpp Common/util/filestream.cpp
 Common/util/ini_util.cpp Common/util/inifile.cpp Common/util/lzw.cpp Common/util/memorystream.cpp
 Common/util/path.cpp Common/util/stdio_compat.c Common/util/stream.cpp Common/util/string.cpp
 Common/util/string_compat.c Common/util/string_utils.cpp Common/util/textstreamreader.cpp
 Common/util/textstreamwriter.cpp Common/font/wfnfont.cpp
 Tools/data/agfreader.cpp Tools/data/data_file_writer.cpp Tools/data/dialogscriptconv.cpp
 Tools/data/cc_script_stubs.cpp Tools/data/game_utils.cpp Tools/data/include_utils.cpp
 Tools/data/mfl_utils.cpp Tools/data/room_utils.cpp Tools/data/script_utils.cpp Tools/data/scriptgen.cpp
 Tools/data/sprite_utils.cpp Tools/data/tra_utils.cpp
 libsrc/miniz/miniz.c libsrc/miniz_ex/miniz_ex.c libsrc/stb/stb_image.c libsrc/tinyxml2/tinyxml2.cpp
 $ALLEGRO_SRCS"

# Compiler/CMakeLists.txt: COMPILER_COMMON_SOURCES + COMPILER_SOURCES (+ minimal allegro, as Compiler/Makefile).
# The fuzz lib adds Compiler/compiler.cpp (agscc's cc_format_error/cc_get_callstack); the test suite has its own.
COMPILER_SRCS="Common/script/cc_common.cpp Common/script/cc_script.cpp Common/util/bufferedstream.cpp
 Common/util/cmdlineopts.cpp Common/util/directory.cpp Common/util/file.cpp Common/util/path.cpp
 Common/util/filestream.cpp Common/util/stdio_compat.c Common/util/stream.cpp Common/util/string.cpp
 Common/util/string_compat.c Common/util/string_utils.cpp Common/util/textstreamreader.cpp
 Common/util/version.cpp
 Compiler/fmem.cpp Compiler/script/cc_compiledscript.cpp Compiler/script/cc_internallist.cpp
 Compiler/script/cc_symboltable.cpp Compiler/script/cc_treemap.cpp Compiler/script/cs_compiler.cpp
 Compiler/script/cs_parser.cpp Compiler/preproc/cc_macrotable.cpp Compiler/preproc/preprocessor.cpp
 $ALLEGRO_SRCS"

# compile_set <outdir> <flags> <sources...>: compiles each source to <outdir>/<path>.o in parallel and
# writes <outdir>/objs.txt. Always recompiles (cheap; ccache makes re-runs fast) so a re-run after an
# edit can never link a stale object.
compile_set() {
  local dir="$1" flags="$2"; shift 2
  : > "$dir/objs.txt"
  local s
  for s in "$@"; do echo "$dir/$s.o" >> "$dir/objs.txt"; done
  printf '%s\n' "$@" | xargs -P "$MAYHEM_JOBS" -I{} bash -c '
    s="{}"; o="'"$dir"'/$s.o"; mkdir -p "$(dirname "$o")"
    case "$s" in
      *.c)   $CC  '"$flags"' -std=gnu11 -c "'"$SRC"'/$s" -o "$o" ;;
      *.cpp) $CXX '"$flags"' -std=c++14 -c "'"$SRC"'/$s" -o "$o" ;;
    esac'
}

# 1) sanitized project objects
# -fsanitize=fuzzer-no-link: SanCov edge instrumentation on the project and harness objects.
# -fno-sanitize=enum: AGS reads format/version/error ids straight from the file into plain enums
# (e.g. tra_file.cpp GetTraBlockName, multifilelib.cpp MFLVersion, spritefile.cpp SpriteFileVersion)
# and then range-checks them; UBSan's enum check aborts on the first byte of nearly every input before
# the range check runs.
# -fno-sanitize=alignment: Common/util/memory.h ReadInt16/ReadInt32 deliberately do unaligned loads
# (`*(int16_t*)ptr`) unless MEMORY_STRICT_ALIGNMENT is set (for strict-alignment CPUs only); every real
# WFN font (e.g. Editor/AGS.Editor/Resources/AGSFNT0.WFN) aborts on it in WFNFont::ReadFromFile.
# Unaligned loads are fine on x86-64. Only these two checks are relaxed; ASan and the rest of UBSan
# stay halting.
FUZZFLAGS="$SANITIZER_FLAGS -fno-sanitize=enum,alignment -fsanitize=fuzzer-no-link $DEBUG_FLAGS -O1 $BASEFLAGS"
mkdir -p "$FUZZ/tools" "$FUZZ/compiler"
# shellcheck disable=SC2086
compile_set "$FUZZ/tools" "$FUZZFLAGS" $TOOLS_SRCS
# shellcheck disable=SC2086
compile_set "$FUZZ/compiler" "$FUZZFLAGS" $COMPILER_SRCS Compiler/compiler.cpp
rm -f "$FUZZ/libtools.a" "$FUZZ/libcompiler.a"
ar rcs "$FUZZ/libtools.a" $(cat "$FUZZ/tools/objs.txt")
ar rcs "$FUZZ/libcompiler.a" $(cat "$FUZZ/compiler/objs.txt")

$CXX $SANITIZER_FLAGS $DEBUG_FLAGS -c "$SRC/mayhem/lsan_off.cc" -o "$FUZZ/lsan_off.o"
$CXX $SANITIZER_FLAGS $DEBUG_FLAGS -c "$SRC/mayhem/libfuzzer_flags.cc" -o "$FUZZ/libfuzzer_flags.o"
$CC $SANITIZER_FLAGS $DEBUG_FLAGS -c "$STANDALONE_FUZZ_MAIN" -o "$FUZZ/standalone_main.o"

# 2) harnesses: fuzz_<name>.cpp -> fuzz binary + -standalone reproducer
TOOLS_HARNESSES="tra trs mfl sprite room ccscript image ini wfn agf"
COMPILER_HARNESSES="compiler"
link_harness() {
  local name="$1" lib="$2"
  $CXX $FUZZFLAGS -std=c++14 -c "$SRC/mayhem/harnesses/fuzz_$name.cpp" -o "$FUZZ/fuzz_$name.o"
  $CXX $SANITIZER_FLAGS $DEBUG_FLAGS $LIB_FUZZING_ENGINE "$FUZZ/fuzz_$name.o" "$FUZZ/lsan_off.o" "$FUZZ/libfuzzer_flags.o" \
    "$lib" -lpthread -o "$OUT/fuzz_$name"
  $CXX $SANITIZER_FLAGS $DEBUG_FLAGS "$FUZZ/standalone_main.o" "$FUZZ/fuzz_$name.o" "$FUZZ/lsan_off.o" \
    "$lib" -lpthread -o "$OUT/fuzz_$name-standalone"
}
for h in $TOOLS_HARNESSES; do link_harness "$h" "$FUZZ/libtools.a"; done
for h in $COMPILER_HARNESSES; do link_harness "$h" "$FUZZ/libcompiler.a"; done

# 3) test suite with NORMAL flags: upstream's compiler_test (Compiler/CMakeLists.txt) against apt gtest,
#    and the trac tool (Tools/trac/Makefile) for a .trs -> .tra -> .trs round trip.
TESTFLAGS="-O1 $COVERAGE_FLAGS $BASEFLAGS"
mkdir -p "$TEST/compiler" "$TEST/tools"
# shellcheck disable=SC2086
compile_set "$TEST/compiler" "$TESTFLAGS" $COMPILER_SRCS Compiler/test/cc_internallist_test.cpp \
  Compiler/test/cc_symboltable_test.cpp Compiler/test/cc_treemap_test.cpp Compiler/test/cs_parser_test.cpp \
  Compiler/test/preprocessor_test.cpp Compiler/test/cc_test_helper.cpp
$CXX $COVERAGE_FLAGS $(cat "$TEST/compiler/objs.txt") -lgtest_main -lgtest -lpthread -o "$OUT/compiler_test"
# agscc (Compiler/Makefile: main.cpp + compiler.cpp + the compiler sources)
mkdir -p "$TEST/agscc"
# shellcheck disable=SC2086
compile_set "$TEST/agscc" "$TESTFLAGS" $COMPILER_SRCS Compiler/compiler.cpp Compiler/main.cpp
$CXX $COVERAGE_FLAGS $(cat "$TEST/agscc/objs.txt") -lpthread -o "$OUT/agscc"
# shellcheck disable=SC2086
compile_set "$TEST/tools" "$TESTFLAGS" $TOOLS_SRCS Tools/trac/main.cpp
$CXX $COVERAGE_FLAGS $(cat "$TEST/tools/objs.txt") -lpthread -o "$OUT/trac"

ls -l "$OUT"/fuzz_* "$OUT/compiler_test" "$OUT/trac" "$OUT/agscc"
