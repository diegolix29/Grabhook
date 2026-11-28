// (hookshot) What vk_fsr4.cpp takes from upstream's menu output module (gpu/vk/menu/output.h there, #1633): the picture the
// game shows and the 3D's size at a share of it. Hookshot keeps the Output resolution rows in vk_menu.cpp, inside its unnamed
// namespace, so these reach them through menu_shown_output and menu_game_size (vk_menu.h)
#pragma once

#include <cstdint>

namespace mkwvk {
struct Out {
    uint32_t w, h;
};

void menu_shown_output(uint32_t* w, uint32_t* h);
void menu_game_size(float scale, uint32_t* w, uint32_t* h);

inline Out shown_output() {
    Out o{0, 0};
    menu_shown_output(&o.w, &o.h);
    return o;
}
inline void game_size(float scale, uint32_t& w, uint32_t& h) { menu_game_size(scale, &w, &h); }
} // namespace mkwvk
