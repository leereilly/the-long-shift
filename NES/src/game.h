#ifndef SHIFT_GAME_H
#define SHIFT_GAME_H

#include <stdint.h>

#ifdef __CC65__
#define FASTCALL __fastcall__
#else
#define FASTCALL
#endif

#define BUTTON_A 0x80
#define BUTTON_B 0x40
#define BUTTON_SELECT 0x20
#define BUTTON_START 0x10
#define BUTTON_UP 0x08
#define BUTTON_DOWN 0x04
#define BUTTON_LEFT 0x02
#define BUTTON_RIGHT 0x01

#define FLYING 0
#define DEAD 1
#define COMPLETE 2
#define EVENT_STAR 1
#define EVENT_CRASH 2
#define EVENT_DONE 4
#define EVENT_CARGO 8
#define EVENT_DELIVERY 16
#define EVENT_BURN 32
#define EVENT_NEAR 64

#define FLAG_PRECISION 1
#define FLAG_CARGO 2
#define FLAG_GRAVITY 4
#define FLAG_MOVER 8
#define FLAG_ROCK 16
#define GATE_COUNT 4
#define STAR_COUNT 3
#define LEVEL_COUNT 20
#define SAVE_SIZE 128
#define NO_RECORD 65535U

typedef struct {
    uint8_t x; /* Metatile coordinates keep authored geometry compact. */
    uint8_t gap;
    uint8_t height;
} Gate;

typedef struct {
    const char *name;
    const char *lesson;
    uint8_t width;
    uint8_t start_y;
    uint8_t exit_y;
    uint8_t flags;
    uint8_t par;
    uint8_t burn_target;
    Gate gates[GATE_COUNT];
    uint8_t star_y[STAR_COUNT];
    uint8_t well_x;
    uint8_t well_y;
    uint8_t mover_x;
    uint8_t mover_y;
} Level;

typedef struct {
    int16_t x, y;
    int16_t vx, vy;
    int16_t cargo_x, cargo_y;
    int16_t cargo_vx, cargo_vy;
    int16_t camera;
    uint16_t frames;
    uint16_t fuel;
    uint16_t score;
    uint16_t forward;
    uint16_t seed;
    uint16_t section;
    int16_t storm;
    uint8_t storm_sub;
    uint8_t angle;
    uint8_t state;
    uint8_t timer;
    uint8_t stars;
    uint8_t burns;
    uint8_t thrusting;
    uint8_t attached;
    uint8_t delivered;
    uint8_t events;
    uint8_t endless;
    uint8_t flight;
    uint8_t near_cooldown;
    uint8_t multiplier;
    uint16_t exhausted;
    uint8_t phase;
    uint8_t reason;
    const Level *course;
    uint16_t star_x[STAR_COUNT];
    uint8_t star_y[STAR_COUNT];
    uint16_t exit_x;
    int16_t gate_x[GATE_COUNT];
    uint8_t gap[GATE_COUNT];
    uint8_t gate_end[GATE_COUNT];
    int16_t hazard_x[5];
    uint8_t hazard_y[5];
    uint16_t near_forward;
} Game;

typedef struct {
    uint8_t unlocked;
    uint8_t music;
    uint8_t sfx;
    uint8_t mastery[LEVEL_COUNT];
    uint16_t best[LEVEL_COUNT];
    uint16_t endless_best;
    uint16_t deaths;
} Progress;

extern const Level levels[LEVEL_COUNT];
extern const int8_t sine[32];

void game_begin(Game *g, uint8_t flight, uint8_t endless, uint16_t seed);
void game_step(Game *g, uint8_t buttons);
uint8_t game_solid(const Game *g, int16_t x, int16_t y, uint8_t radius);
uint8_t game_tile(const Game *g, uint8_t column, uint8_t row);
void game_column(const Game *g, uint8_t column, uint8_t *tiles);
uint8_t game_gap(const Game *g, uint8_t gate);
int16_t game_mover_y(const Game *g);
void game_hazard(const Game *g, uint8_t part, int16_t *x, int16_t *y);
uint16_t game_star_x(const Game *g, uint8_t star);
uint8_t game_star_y(const Game *g, uint8_t star);
uint16_t game_exit_x(const Game *g);
uint8_t FASTCALL game_speed(const Game *g);
void progress_default(Progress *p);
void progress_award(Progress *p, const Game *g);
void save_encode(const Progress *p, uint8_t *bytes);
uint8_t save_decode(Progress *p, const uint8_t *bytes);

#endif
