#ifndef SHIFT_NES_H
#define SHIFT_NES_H

#include <stdint.h>

#define PPU_CTRL (*(volatile uint8_t *)0x2000)
#define PPU_MASK (*(volatile uint8_t *)0x2001)
#define PPU_STATUS (*(volatile uint8_t *)0x2002)
#define PPU_ADDR (*(volatile uint8_t *)0x2006)
#define PPU_DATA (*(volatile uint8_t *)0x2007)
#define APU(n) (*(volatile uint8_t *)(0x4000 + (n)))

extern uint8_t oam[256];
extern volatile uint8_t frame_ready, nmi_count;
extern uint8_t scroll_x, scroll_nt, video_mask;
extern uint8_t column_pending, column_hi, column_lo, column_data[24];

void video_wait(void);
uint8_t pad_read(void);
void hide_sprites(void);
void __fastcall__ sprite(int16_t x, int16_t y, uint8_t tile, uint8_t attr);
void __fastcall__ sprite_text(uint8_t x, uint8_t y, const char *s);
void __fastcall__ hud_copy(uint8_t slot, const uint8_t *s);
void sprite_tail(void);

#endif
