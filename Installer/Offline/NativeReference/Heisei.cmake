# Included only in the private generated Heisei project.
if(NOT TARGET harikiri_heisei)
  message(FATAL_ERROR "Expected the Heisei target")
endif()
get_target_property(_hs_all harikiri_heisei SOURCES)
set(_hs_pal "${_hs_all}")
list(FILTER _hs_pal INCLUDE REGEX "/hw_palette[.]c$")
list(LENGTH _hs_pal _hs_count)
if(NOT _hs_count EQUAL 1)
  message(FATAL_ERROR "Expected one native hw_palette.c in the Heisei target")
endif()
file(READ "${_hs_pal}" _hs_code)
string(REPLACE "\r\n" "\n" _hs_code "${_hs_code}")
string(SHA256 _hs_hash "${_hs_code}")
if(NOT _hs_hash STREQUAL "86a8addff58d1c4dda07ab7b0b369feefaa5aee609aa447c4f5b6c2cc4b06147")
  message(FATAL_ERROR "Heisei palette source differs from tested NESRecomp revision 2d20903. Original intact.")
endif()
set(_hs_file "${CMAKE_CURRENT_BINARY_DIR}/heisei_display.c")
file(WRITE "${_hs_file}" "#define hw_palette_init heisei_original_init\n#include \"${_hs_pal}\"\n")
file(APPEND "${_hs_file}" [=[
#undef hw_palette_init
#include <stdlib.h>
void hw_palette_init(void) {
    heisei_original_init();
    const char *original = getenv("HARIKIRI_HEISEI_STOCK");
    if (original && original[0] == '1') return;
    /* Four reference colors, no change to PPU indices or emphasis variants. */
    hw_palette_argb[0x11] = 0xFF0071EEu;
    hw_palette_argb[0x17] = 0xFFCE4E09u;
    hw_palette_argb[0x27] = 0xFFFF9A3Bu;
    hw_palette_argb[0x28] = 0xFFF9BF38u;
}
]=])
list(REMOVE_ITEM _hs_all "${_hs_pal}")
list(APPEND _hs_all "${_hs_file}")
set_property(TARGET harikiri_heisei PROPERTY SOURCES "${_hs_all}")
message(STATUS "Heisei reference colors enabled for harikiri_heisei")
