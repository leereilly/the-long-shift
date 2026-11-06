#include "game.h"
#include "nes.h"
#include <string.h>

#define TITLE 0
#define LOG 1
#define OPTIONS 2
#define HELP 3
#define STORY 4
#define BRIEF 5
#define RESULTS 6
#define PAUSE 7
#define END_RESULTS 8
#define PILOT 9

Game game;
Progress progress;
uint8_t save_buffer[SAVE_SIZE];
uint8_t screen, selection, playing, flight, pilot;
uint8_t buttons, previous_buttons, pressed;
uint8_t sprites, old_column, story_page;
uint8_t effect, effect_time, music_tick, music_note;
uint16_t entropy, story_time;
uint8_t hud[9];
uint8_t fuel_hud[9], speed_hud[9], time_hud[9];
uint8_t hud_reset;
uint8_t hud_pending;
uint8_t story_replay;
uint8_t cached_flight, cache_valid;

static const uint8_t palette[32] = {
    0x0f,0x07,0x17,0x28, 0x0f,0x07,0x27,0x38,
    0x0f,0x07,0x17,0x28, 0x0f,0x07,0x27,0x38,
    0x0f,0x07,0x27,0x38, 0x0f,0x07,0x17,0x28,
    0x0f,0x07,0x28,0x38, 0x0f,0x07,0x17,0x27
};
static const char *const pilots[3] = {"STARMAN", "ROOKIE", "CAPTAIN"};
static const uint16_t notes[16] = {
    427,339,285,339, 380,302,254,302,
    453,339,285,226, 380,302,254,339
};
static const char *const world_names[5] = {
    "LEARNING TO SHIFT", "TIGHT SQUEEZE", "GRAVITY SUCKS",
    "SPECIAL DELIVERY", "SHIFT GETS REAL"
};
static const char *const crash_tips[5] = {
    "", "TURN BEFORE THE WALL.", "COAST MORE. BURN LESS.",
    "GIVE YOUR CRATE MORE ROOM.", "KEEP AHEAD OF THE STORM."
};

static void address(uint16_t a)
{
    PPU_ADDR = (uint8_t)(a >> 8);
    PPU_ADDR = (uint8_t)a;
}

static void text(uint8_t x, uint8_t y, const char *s)
{
    address(0x2000U + (uint16_t)y * 32 + x);
    while (*s) PPU_DATA = (uint8_t)*s++;
}

static void number(uint8_t x, uint8_t y, uint16_t value, uint8_t digits)
{
    uint8_t i;
    for (i = 0; i < digits; ++i) {
        hud[digits - i - 1] = '0' + value % 10;
        value /= 10;
    }
    hud[digits] = 0;
    text(x, y, (const char *)hud);
}

static void video_off(void)
{
    frame_ready = 0;
    PPU_MASK = 0;
    column_pending = 0;
    PPU_CTRL = 0x88;
    (void)PPU_STATUS;
}

static void video_on(void)
{
    video_mask = 0x1e;
    video_wait();
}

static void clear_screen(void)
{
    uint16_t i;
    video_off();
    hide_sprites();
    scroll_x = scroll_nt = 0;
    address(0x2000);
    for (i = 0; i < 2048; ++i) PPU_DATA = 0;
}

static void persist(void)
{
    uint8_t i;
    volatile uint8_t *ram;
    save_encode(&progress, save_buffer);
    ram = (volatile uint8_t *)0x6000;
    for (i = 0; i < SAVE_SIZE; ++i) ram[i] = save_buffer[i];
}

static void sound_init(void)
{
    APU(0x15) = 0x0f;
    APU(0x17) = 0x40;
    APU(0) = 0x30;
    APU(1) = 0x08;
    APU(4) = 0x30;
    APU(5) = 0x08;
    APU(8) = 0x80;
    APU(12) = 0x30;
}

static void sound_event(uint8_t events)
{
    if (!progress.sfx) return;
    if (events & EVENT_CRASH) {
        effect = 4;
        effect_time = 24;
    } else if (events & EVENT_DONE) {
        effect = 3;
        effect_time = 36;
    } else if (events & (EVENT_STAR | EVENT_DELIVERY | EVENT_CARGO)) {
        effect = 2;
        effect_time = 14;
    } else if (!effect_time && (events & (EVENT_BURN | EVENT_NEAR))) {
        effect = 1;
        effect_time = 4;
    }
}

static void sound_step(void)
{
    uint16_t period;
    uint8_t volume;
    if (progress.music && screen != PAUSE) {
        if (!music_tick) {
            period = notes[music_note];
            APU(0) = 0xb4;
            APU(2) = (uint8_t)period;
            APU(3) = 0x08 | (uint8_t)(period >> 8);
            if (!(music_note & 3)) {
                period *= 2;
                APU(8) = 0xa0;
                APU(10) = (uint8_t)period;
                APU(11) = 0x08 | (uint8_t)(period >> 8);
            }
            music_note = (music_note + 1) & 15;
            music_tick = playing ? 14 : 20;
        }
        --music_tick;
    } else {
        APU(0) = 0x30;
        APU(8) = 0x80;
        music_tick = 0;
    }
    if (!progress.sfx) {
        APU(4) = APU(12) = 0x30;
        effect_time = 0;
        return;
    }
    if (effect_time) {
        --effect_time;
        volume = effect_time > 10 ? 10 : effect_time;
        period = 160;
        if (effect == 4) {
            APU(12) = 0x30 | volume;
            APU(14) = 12 - (effect_time >> 3);
            APU(15) = 0x08;
            APU(4) = 0x30;
            return;
        }
        if (effect == 3) period = 400 - (36 - effect_time) * 8;
        if (effect == 2) period = 220 - (14 - effect_time) * 8;
        APU(4) = 0xb0 | volume;
        APU(6) = (uint8_t)period;
        APU(7) = 0x08 | (uint8_t)(period >> 8);
    } else {
        APU(4) = 0x30;
    }
    if (playing && game.state == FLYING && game.thrusting) {
        APU(12) = game.fuel < 600 && !game.endless ? 0x36 : 0x33;
        APU(14) = 4;
        APU(15) = 0x08;
    } else if (playing && (buttons & (BUTTON_A | BUTTON_B))) {
        APU(12) = 0x31;
        APU(14) = 0x82;
        APU(15) = 0x08;
    } else APU(12) = 0x30;
}

static void marker(uint8_t row)
{
    text(3, row, ">");
}

static void draw_menu(void)
{
    uint8_t i, mask;
    clear_screen();
    text(4, 3, "S H I F T   H A P P E N S");
    text(6, 5, "TWO BUTTONS. ZERO BRAKES.");
    if (screen == TITLE) {
        text(7, 9, "CAMPAIGN");
        text(7, 11, "FLIGHT LOG");
        text(7, 13, "ENDLESS");
        text(7, 15, "OPTIONS");
        text(7, 17, "HOW TO FLY");
        text(7, 19, "REPLAY INTRO");
        marker(9 + selection * 2);
        text(4, 23, "A: SELECT   B: NEXT");
        text(4, 25, "D-PAD ALSO NAVIGATES MENUS");
        text(4, 27, "NATIVE NES HOMEBREW");
    } else if (screen == PILOT) {
        text(7, 9, "IDENTIFY YOUR PILOT");
        for (i = 0; i < 3; ++i) text(9, 12 + i * 2, pilots[i]);
        marker(12 + selection * 2);
        text(4, 21, "OFFLINE. NO LOGIN REQUIRED.");
        text(4, 25, "A: CONFIRM   B: NEXT");
    } else if (screen == LOG) {
        text(5, 8, "FLIGHT");
        number(12, 8, flight + 1, 2);
        text(5, 10, levels[flight].name);
        text(5, 12, world_names[flight / 4]);
        mask = progress.mastery[flight];
        text(7, 15, "FINISH");
        text(7, 16, "ALL STARS");
        text(7, 17, "PAR TIME");
        text(7, 18, "90 PERCENT FUEL");
        text(7, 19, "BURN TARGET");
        for (i = 0; i < 5; ++i) text(5, 15 + i, mask & (1 << i) ? "+" : "-");
        text(5, 21, "BEST SECONDS:");
        if (progress.best[flight] != NO_RECORD)
            number(20, 21, progress.best[flight] / 60, 3);
        else text(20, 21, "---");
        if (flight <= progress.unlocked) text(4, 24, "A: LAUNCH   B: NEXT FLIGHT");
        else text(4, 24, "LOCKED      B: NEXT FLIGHT");
#ifdef DEBUG_FLIGHTS
        text(4, 24, "DEBUG: A LAUNCHES ANY FLIGHT");
#endif
        text(4, 26, "LEFT/RIGHT: FLIGHT");
        text(4, 27, "START: TITLE");
    } else if (screen == OPTIONS) {
        text(7, 11, "MUSIC:");
        text(17, 11, progress.music ? "ON" : "OFF");
        text(7, 14, "SFX:");
        text(17, 14, progress.sfx ? "ON" : "OFF");
        text(7, 17, "BACK");
        marker(11 + selection * 3);
        text(4, 23, "A: TOGGLE   B: NEXT");
        text(4, 25, "SETTINGS SAVE AUTOMATICALLY");
    } else if (screen == HELP) {
        text(4, 8, "B ALONE: TURN LEFT");
        text(4, 10, "A ALONE: TURN RIGHT");
        text(4, 12, "A+B TOGETHER: THRUST");
        text(4, 14, "NEITHER: COAST");
        text(4, 17, "TO BRAKE: COAST. TURN BACK.");
        text(4, 19, "THEN BURN AGAINST YOUR SPEED.");
        text(4, 22, "WALLS KILL. STARS OPTIONAL.");
        text(4, 24, "RINGS SAFE. DASHED BAY: SLOW.");
        text(4, 27, "A OR START: RETURN");
    } else if (screen == STORY) {
        text(5, 8, "TRANSMISSION / STARMAN");
        if (story_page == 0) {
            text(4, 12, "STILL IN SPACE.");
            text(4, 14, "STILL WAITING FOR A RIDE.");
            text(4, 17, "A NEW UPDATE IS AVAILABLE!");
        } else if (story_page == 1) {
            text(4, 12, "TESLOP UPDATE INSTALLING...");
            text(4, 15, "THRUSTERS: ENABLED");
            text(4, 17, "BRAKES: NOT FOUND");
        } else {
            text(4, 12, "PLEASE COME HOME.");
            text(4, 15, "COLLECT DEBRIS ON THE WAY.");
            text(4, 17, "TRY NOT TO HIT SATELLITES.");
        }
        text(4, 24, "A: NEXT   START: SKIP");
    } else if (screen == BRIEF) {
        text(4, 8, world_names[flight / 4]);
        text(4, 11, "FLIGHT");
        number(11, 11, flight + 1, 2);
        text(4, 13, levels[flight].name);
        text(3, 16, levels[flight].lesson);
        text(4, 20, "PILOT:");
        text(11, 20, pilots[pilot]);
        text(4, 23, "A: LAUNCH   START: TITLE");
        text(4, 26, "B: LEFT   A: RIGHT   A+B: BURN");
    } else if (screen == PAUSE) {
        text(11, 9, "PAUSED");
        text(7, 12, "RESUME");
        text(7, 15, "RETRY");
        text(7, 18, "TITLE");
        marker(12 + selection * 3);
        text(4, 24, "A: SELECT   B: NEXT");
        text(4, 26, "START: RESUME");
    } else if (screen == RESULTS) {
        text(7, 8, "FLIGHT COMPLETE!");
        text(4, 10, levels[game.flight].name);
        text(5, 13, "SECONDS:");
        number(21, 13, game.frames / 60, 3);
        text(5, 15, "FUEL PERCENT:");
        number(21, 15, game.fuel / 60, 3);
        text(5, 17, "BURNS:");
        number(21, 17, game.burns, 3);
        text(5, 19, "MASTERY:");
        mask = progress.mastery[game.flight];
        for (i = 0; i < 5; ++i) text(17 + i * 2, 19, mask & (1 << i) ? "+" : "-");
        if (game.flight == 19) text(4, 21, "WELCOME HOME. YOU MADE IT.");
        text(7, 23, game.flight < 19 ? "NEXT FLIGHT" : "TITLE");
        text(7, 25, "RETRY FLIGHT");
        marker(23 + selection * 2);
        text(4, 28, "SELECT: TITLE");
    } else {
        text(7, 8, "END OF TRANSMISSION");
        text(5, 11, "SCORE:");
        number(18, 11, game.score, 5);
        text(5, 13, "BEST:");
        number(18, 13, progress.endless_best, 5);
        text(5, 15, "SEED:");
        number(18, 15, game.seed, 5);
        text(3, 18, crash_tips[game.reason]);
        text(7, 21, "RETRY SAME COURSE");
        text(7, 23, "NEW COURSE");
        text(7, 25, "TITLE");
        marker(21 + selection * 2);
    }
    video_on();
}

static void terrain_cache(void)
{
    uint8_t c;
    if (game.endless || (cache_valid && cached_flight == game.flight)) return;
    for (c = 0; c < 160; ++c) {
        game_column(&game, c, column_data);
        memcpy((uint8_t *)0x6100 + (uint16_t)c * 24, column_data, 24);
    }
    cached_flight = game.flight;
    cache_valid = 1;
}

static void prepare_column(uint8_t column)
{
    if (!game.endless && column < 160)
        memcpy(column_data, (const uint8_t *)0x6100 + (uint16_t)column * 24, 24);
    else game_column(&game, column, column_data);
}

static void world_column(uint8_t column)
{
    uint8_t row;
    uint16_t a;
    a = 0x2000U + ((column & 32) ? 0x400 : 0) + 192 + (column & 31);
    prepare_column(column);
    PPU_CTRL = 0x8c;
    address(a);
    for (row = 0; row < 24; ++row) PPU_DATA = column_data[row];
    PPU_CTRL = 0x88;
}

static void world_load(void)
{
    uint8_t c, first;
    uint16_t i;
    terrain_cache();
    video_off();
    hide_sprites();
    address(0x2000);
    for (i = 0; i < 2048; ++i) PPU_DATA = 0;
    first = (uint8_t)(game.camera / 8);
    for (c = 0; c < 64; ++c) world_column(first + c);
    old_column = first;
    hud_reset = 1;
    scroll_x = (uint8_t)game.camera;
    scroll_nt = (uint8_t)(game.camera >> 8) & 1;
}

static void stream_world(void)
{
    uint8_t current, column;
    uint16_t a;
    current = (uint8_t)(game.camera / 8);
    if (current != old_column) {
        column = current > old_column ? current + 32 : current;
        a = 0x2000U + ((column & 32) ? 0x400 : 0) + 192 + (column & 31);
        column_hi = (uint8_t)(a >> 8);
        column_lo = (uint8_t)a;
        prepare_column(column);
        column_pending = 1;
        old_column = current;
    }
    scroll_x = (uint8_t)game.camera;
    scroll_nt = (uint8_t)(game.camera >> 8) & 1;
}

static void ring(int16_t x, int16_t y, uint8_t attr)
{
    if (x < -8 || x > 264) return;
    sprite(x - 8, y - 8, 200, attr);
    sprite(x, y - 8, 201, attr);
    sprite(x - 8, y, 202, attr);
    sprite(x, y, 203, attr);
}

static void bay(int16_t x, int16_t y)
{
    if (x < -8 || x > 264) return;
    sprite(x - 8, y - 8, 204, 1);
    sprite(x, y - 8, 205, 1);
    sprite(x - 8, y, 206, 1);
    sprite(x, y, 207, 1);
}

static void decimal3(uint8_t *dest, uint16_t value)
{
    uint8_t digit;
    digit = 0;
    if (value > 999) value = 999;
    while (value >= 100) { value -= 100; ++digit; }
    dest[0] = '0' + digit;
    digit = 0;
    while (value >= 10) { value -= 10; ++digit; }
    dest[1] = '0' + digit;
    dest[2] = '0' + (uint8_t)value;
}

static void decimal5(uint8_t *dest, uint16_t value)
{
    uint8_t digit;
    digit = 0;
    while (value >= 10000) { value -= 10000; ++digit; }
    dest[0] = '0' + digit;
    digit = 0;
    while (value >= 1000) { value -= 1000; ++digit; }
    dest[1] = '0' + digit;
    decimal3(dest + 2, value);
}

static void render_hud(void)
{
    uint8_t stars, update;
    if (!(game.phase & 7)) hud_pending |= 1;
    if ((game.phase & 7) == 2) hud_pending |= 2;
    if ((game.phase & 7) == 4) hud_pending |= 4;
    update = 0;
    if (!column_pending) {
        if (hud_pending & 1) update = 1;
        else if (hud_pending & 2) update = 2;
        else if (hud_pending & 4) update = 4;
    }
    if (!game.frames) update = 7;
    hud_pending &= ~update;
    if (update & 1) {
        memcpy(fuel_hud, "F000%   ", 9);
        decimal3(fuel_hud + 1, game.fuel / 60);
        if (!hud_reset) hud_copy(0, fuel_hud);
    }
    if (update & 2) {
        memcpy(speed_hud, "V000  *0", 9);
        decimal3(speed_hud + 1, game_speed(&game));
        stars = !!(game.stars & 1) + !!(game.stars & 2) + !!(game.stars & 4);
        speed_hud[7] = '0' + stars;
        if (!hud_reset) hud_copy(8, speed_hud);
    }
    if (update & 4) {
        if (game.endless) {
            memcpy(time_hud, "S00000X0", 9);
            decimal5(time_hud + 1, game.score);
            time_hud[7] = '0' + game.multiplier;
        } else {
            memcpy(time_hud, "T000 F00", 9);
            decimal3(time_hud + 1, game.frames / 60);
            time_hud[6] = '0' + (game.flight + 1) / 10;
            time_hud[7] = '0' + (game.flight + 1) % 10;
        }
        if (!hud_reset) hud_copy(16, time_hud);
    }
    if (hud_reset) {
        sprites = 0;
        sprite_text(12, 8, (const char *)fuel_hud);
        sprite_text(12, 18, (const char *)speed_hud);
        sprite_text(12, 28, (const char *)time_hud);
        hud_reset = 0;
    }
    sprites = 24;
    sprite(228, 38, 'B', buttons & BUTTON_B ? 0 : 1);
    sprite(240, 38, 'A', buttons & BUTTON_A ? 0 : 1);
}

static void render_game(void)
{
    int16_t x, y, hx, hy;
    uint8_t tile, i, a;
    render_hud();
    x = game.x / 16 - game.camera;
    y = game.y / 16;
    a = ((uint8_t)(game.angle + 8) >> 4) & 15;
    tile = 128 + a * 4;
    if (game.state != DEAD) {
        sprite(x - 8, y - 8, tile, 0);
        sprite(x, y - 8, tile + 1, 0);
        sprite(x - 8, y, tile + 2, 0);
        sprite(x, y, tile + 3, 0);
        if (game.thrusting) {
            a = game.angle >> 3;
            sprite(x - sine[(a + 8) & 31] - 4,
                   y - sine[a] - 4, 192 + (game.phase & 1), 2);
        }
    } else {
        for (i = 0; i < 8; ++i) {
            a = i * 4;
            hx = x + sine[(a + 8) & 31] * (30 - game.timer) / 12;
            hy = y + sine[a] * (30 - game.timer) / 12;
            sprite(hx - 4, hy - 4, 194, 2);
        }
    }
    for (i = 0; i < STAR_COUNT; ++i)
        if (!(game.stars & (1 << i)))
            sprite(game.star_x[i] - game.camera - 4, game.star_y[i] - 4, 193, 2);
    if (!game.endless) {
        ring(game.exit_x - game.camera, game.course->exit_y,
             game.delivered ? 2 : 3);
        if ((game.course->flags & FLAG_PRECISION) && game.phase & 16)
            sprite(game.exit_x - game.camera - 4,
                   game.course->exit_y + 12, '!', 2);
        if (!game.delivered) {
            x = game.cargo_x / 16 - game.camera;
            y = game.cargo_y / 16;
            sprite(x - 4, y - 4, 195, 1);
            bay(game.exit_x - 48 - game.camera, game.course->exit_y);
            if (game.attached) {
                hx = (game.x / 16 - game.camera - x) / 4;
                hy = (game.y / 16 - y) / 4;
                sprite(x + hx - 4, y + hy - 4, 194, 1);
                sprite(x + hx * 2 - 4, y + hy * 2 - 4, 194, 1);
                sprite(x + hx * 3 - 4, y + hy * 3 - 4, 194, 1);
            }
        }
        x = (int16_t)game.course->mover_x * 16 - game.camera;
        if ((game.course->flags & FLAG_MOVER) && x > -40 && x < 296) {
            for (i = 0; i < 5; ++i) {
                sprite(game.hazard_x[i] - game.camera - 4,
                       game.hazard_y[i] - 4, 198, 3);
            }
        }
    } else {
        x = game.storm - game.camera;
        for (i = 0; i < 8; ++i) sprite(x, 56 + i * 21, 197, 3);
    }
    sprite_tail();
}

static void launch(uint8_t endless, uint16_t seed)
{
    game_begin(&game, endless ? 0 : flight, endless, seed);
    playing = 1;
    screen = TITLE;
    effect_time = 0;
    world_load();
    render_game();
    video_on();
}

static void resume(void)
{
    playing = 1;
    screen = TITLE;
    world_load();
    render_game();
    video_on();
}

static void menu(uint8_t next)
{
    playing = 0;
    screen = next;
    selection = 0;
    draw_menu();
}

static void menu_step(void)
{
    uint8_t count, action, redraw;
    count = 1;
    if (screen == TITLE) count = 6;
    if (screen == PILOT || screen == OPTIONS || screen == PAUSE || screen == END_RESULTS) count = 3;
    if (screen == RESULTS) count = 2;
    redraw = 0;
    if (count > 1) {
        if (pressed & (BUTTON_B | BUTTON_DOWN)) {
            selection = (selection + 1) % count;
            redraw = 1;
        } else if (pressed & BUTTON_UP) {
            selection = selection ? selection - 1 : count - 1;
            redraw = 1;
        }
    }
    action = pressed & BUTTON_A;
    if (screen == TITLE) {
        if (action || (pressed & BUTTON_START)) {
            if (selection == 0) {
                flight = progress.unlocked;
                if (!progress.mastery[0]) {
                    story_replay = 0;
                    story_page = 0;
                    story_time = 0;
                    menu(STORY);
                } else menu(PILOT);
            } else if (selection == 1) {
                flight = 0;
                menu(LOG);
            } else if (selection == 2) launch(1, entropy);
            else if (selection == 3) menu(OPTIONS);
            else if (selection == 4) menu(HELP);
            else {
                story_replay = 1;
                story_page = 0;
                story_time = 0;
                flight = 0;
                menu(STORY);
            }
            return;
        }
    } else if (screen == LOG) {
        if (pressed & (BUTTON_B | BUTTON_RIGHT)) {
            flight = (flight + 1) % LEVEL_COUNT;
            redraw = 1;
        } else if (pressed & BUTTON_LEFT) {
            flight = flight ? flight - 1 : LEVEL_COUNT - 1;
            redraw = 1;
        }
        if (pressed & BUTTON_START) { menu(TITLE); return; }
        if (action) {
#ifdef DEBUG_FLIGHTS
            menu(BRIEF);
#else
            if (flight <= progress.unlocked) menu(BRIEF);
#endif
            return;
        }
    } else if (screen == PILOT) {
        if (action) { pilot = selection; menu(BRIEF); return; }
        if (pressed & BUTTON_START) { menu(TITLE); return; }
    } else if (screen == OPTIONS) {
        if (action) {
            if (selection == 0) progress.music = !progress.music;
            else if (selection == 1) progress.sfx = !progress.sfx;
            else { menu(TITLE); return; }
            persist();
            redraw = 1;
        }
        if (pressed & BUTTON_START) { menu(TITLE); return; }
    } else if (screen == HELP) {
        if (action || (pressed & BUTTON_START)) { menu(TITLE); return; }
    } else if (screen == STORY) {
        ++story_time;
        if (pressed & BUTTON_START) { menu(story_replay ? TITLE : PILOT); return; }
        if (action || story_time >= 300) {
            story_time = 0;
            if (++story_page >= 3) { menu(story_replay ? TITLE : PILOT); return; }
            redraw = 1;
        }
    } else if (screen == BRIEF) {
        if (action) { launch(0, 1); return; }
        if (pressed & BUTTON_START) { menu(TITLE); return; }
    } else if (screen == PAUSE) {
        if (pressed & BUTTON_START) { resume(); return; }
        if (action) {
            if (selection == 0) resume();
            else if (selection == 1) launch(game.endless, game.seed);
            else { progress_award(&progress, &game); persist(); menu(TITLE); }
            return;
        }
    } else if (screen == RESULTS) {
        if (pressed & BUTTON_SELECT) { menu(TITLE); return; }
        if (action) {
            if (!selection && game.flight == 19) { menu(TITLE); return; }
            flight = game.flight + (selection == 0);
            if (selection) launch(0, 1);
            else menu(BRIEF);
            return;
        }
    } else if (screen == END_RESULTS && action) {
        if (selection == 0) launch(1, game.seed);
        else if (selection == 1) launch(1, entropy);
        else menu(TITLE);
        return;
    }
    if (redraw) {
        sound_event(EVENT_NEAR);
        draw_menu();
    }
}

void main(void)
{
    uint8_t i;
    uint16_t old_section;
    sound_init();
    video_off();
    address(0x3f00);
    for (i = 0; i < 32; ++i) PPU_DATA = palette[i];
    for (i = 0; i < SAVE_SIZE; ++i)
        save_buffer[i] = ((volatile uint8_t *)0x6000)[i];
    if (!save_decode(&progress, save_buffer)) progress_default(&progress);
    entropy = 0x531f;
    PPU_CTRL = 0x88;
    menu(TITLE);
    for (;;) {
        buttons = pad_read();
        pressed = buttons & ~previous_buttons;
        previous_buttons = buttons;
        entropy = entropy * 5U + 1U;
        if (playing) {
            if (pressed & BUTTON_START) {
                menu(PAUSE);
            } else {
                old_section = game.section;
                game_step(&game, buttons);
                sound_event(game.events);
                if (game.events & EVENT_CRASH) {
                    if (progress.deaths < 65535U) ++progress.deaths;
                }
                if (game.state == COMPLETE) {
                    progress_award(&progress, &game);
                    persist();
                    menu(RESULTS);
                } else if (game.state == DEAD && !game.timer) {
                    if (game.endless) {
                        progress_award(&progress, &game);
                        persist();
                        menu(END_RESULTS);
                    } else {
                        launch(0, 1);
                    }
                } else {
                    if (old_section != game.section) old_column -= 64;
                    stream_world();
                    render_game();
                }
            }
        } else menu_step();
        sound_step();
        video_wait();
    }
}
