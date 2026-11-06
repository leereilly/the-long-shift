#include "game.h"
#include <string.h>

const int8_t sine[32] = {
    0,2,5,7,8,10,11,12,12,12,11,10,8,7,5,2,
    0,-2,-5,-7,-8,-10,-11,-12,-12,-12,-11,-10,-8,-7,-5,-2
};

static int16_t FASTCALL abs16(int16_t v)
{
    return v < 0 ? -v : v;
}

static uint16_t add_score(uint16_t a, uint16_t b)
{
    return a > 65535U - b ? 65535U : a + b;
}

static uint8_t close_to(int16_t x, int16_t y, int16_t tx, int16_t ty, uint8_t r)
{
    return abs16(x - tx) < r && abs16(y - ty) < r;
}

static uint8_t seeded_gap(const Game *g, uint8_t gate)
{
    uint16_t hash;
    if (!g->endless)
        return g->course->gates[gate].gap;
    hash = g->seed ^ ((g->section + gate) * 109U + 89U);
    hash ^= hash >> 7;
    hash *= 73U;
    return 4 + ((hash >> 3) % 5);
}

uint8_t game_gap(const Game *g, uint8_t gate)
{
    return g->gap[gate];
}

uint16_t game_exit_x(const Game *g)
{
    return g->exit_x;
}

uint16_t game_star_x(const Game *g, uint8_t star)
{
    return g->star_x[star];
}

uint8_t game_star_y(const Game *g, uint8_t star)
{
    return g->star_y[star];
}

int16_t game_mover_y(const Game *g)
{
    uint8_t p;
    p = g->phase;
    if (p & 128)
        p = 255 - p;
    return g->course->mover_y + ((int16_t)p - 64) / 2;
}

void game_hazard(const Game *g, uint8_t part, int16_t *x, int16_t *y)
{
    *x = g->hazard_x[part];
    *y = g->hazard_y[part];
}

static void hazard_cache(Game *g)
{
    int16_t x, y, sx, sy;
    uint8_t a;
    if (g->endless || !(g->course->flags & FLAG_MOVER)) return;
    x = (int16_t)g->course->mover_x * 16;
    y = game_mover_y(g);
    sx = 6;
    sy = 0;
    if ((g->flight & 3) == 3) {
        a = (g->phase >> 3) & 31;
        sx = sine[(a + 8) & 31];
        sy = sine[a];
        y = g->course->mover_y;
    }
    g->hazard_x[0] = x - sx * 2;
    g->hazard_x[1] = x - sx;
    g->hazard_x[2] = x;
    g->hazard_x[3] = x + sx;
    g->hazard_x[4] = x + sx * 2;
    g->hazard_y[0] = (uint8_t)(y - sy * 2);
    g->hazard_y[1] = (uint8_t)(y - sy);
    g->hazard_y[2] = (uint8_t)y;
    g->hazard_y[3] = (uint8_t)(y + sy);
    g->hazard_y[4] = (uint8_t)(y + sy * 2);
}

uint8_t game_solid(const Game *g, int16_t x, int16_t y, uint8_t radius)
{
    const Level *l;
    uint8_t i;
    int16_t gx, dx, dy;
    l = g->course;
    if (y - radius < 48 || y + radius >= 224 || x - radius < 8)
        return 1;
    if (!g->endless && x + radius >= (int16_t)l->width * 16 - 8)
        return 1;
    for (i = 0; i < GATE_COUNT; ++i) {
        gx = g->gate_x[i];
        if (!gx) continue;
        if (x + radius >= gx && x - radius < gx + 16 &&
            (y - radius < (int16_t)g->gap[i] * 16 ||
             y + radius >= g->gate_end[i]))
            return 1;
    }
    if (!g->endless && (l->flags & (FLAG_GRAVITY | FLAG_ROCK))) {
        dx = abs16(x - (int16_t)l->well_x * 16);
        if (dx < 18 + radius) {
            dy = abs16(y - l->well_y);
            if (dy < 18 + radius &&
                dx * dx + dy * dy < (18 + radius) * (18 + radius))
                return 1;
        }
    }
    if (!g->endless && (l->flags & FLAG_MOVER) &&
        abs16(x - (int16_t)l->mover_x * 16) < 40 + radius &&
        abs16(y - g->hazard_y[2]) < 30 + radius) {
        for (i = 0; i < 5; ++i) {
            if (abs16(x - g->hazard_x[i]) < 5 + radius &&
                abs16(y - g->hazard_y[i]) < 5 + radius)
                return 1;
        }
    }
    return 0;
}

uint8_t game_tile(const Game *g, uint8_t column, uint8_t row)
{
    int16_t x, y, dx, dy;
    const Level *l;
    uint8_t i;
    l = g->course;
    x = (int16_t)column * 8 + 4;
    y = (int16_t)row * 8 + 4;
    if (row < 6)
        return 0;
    if (row >= 28 || column == 0 ||
        (!g->endless && column >= l->width * 2 - 1))
        return 128 + (column & 1);
    for (i = 0; i < GATE_COUNT; ++i) {
        dx = g->gate_x[i];
        if (!dx) continue;
        if (x >= dx && x < dx + 16 &&
            (y < (int16_t)g->gap[i] * 16 || y >= g->gate_end[i]))
            return 128 + (column & 1);
    }
    if (!g->endless && (l->flags & (FLAG_GRAVITY | FLAG_ROCK))) {
        dx = abs16(x - (int16_t)l->well_x * 16);
        dy = abs16(y - l->well_y);
        if (dx < 16 && dy < 16)
            return 130 + ((column + row) & 1);
        if ((l->flags & FLAG_GRAVITY) && dx < 64 && dy < 64 &&
            (dx + dy > 64) && ((column + row) & 3) == 0)
            return 132;
    }
    if (((column * 13U + row * 37U) & 127) == 11)
        return 133;
    return 0;
}

void game_column(const Game *g, uint8_t column, uint8_t *tiles)
{
    const Level *l;
    uint8_t row, i, start, end, noise, wall, field;
    int16_t dx, dy;
    l = g->course;
    wall = 128 + (column & 1);
    start = end = 0;
    if (column == 0 || (!g->endless && column >= l->width * 2 - 1)) {
        start = 6;
        end = 28;
    } else {
        for (i = 0; i < GATE_COUNT; ++i) {
            if (g->gate_x[i] && (int16_t)column / 2 == g->gate_x[i] / 16) {
                start = g->gap[i] * 2;
                end = g->gate_end[i] / 8;
                break;
            }
        }
    }
    noise = column * 13 + 6 * 37;
    for (row = 6; row < 30; ++row) {
        tiles[row - 6] = (noise & 127) == 11 ? 133 : 0;
        if (row >= 28) tiles[row - 6] = wall;
        if (end && (start == 6 && end == 28)) tiles[row - 6] = wall;
        else if (end && (row < start || row >= end)) tiles[row - 6] = wall;
        noise += 37;
    }
    if (!g->endless && (l->flags & (FLAG_GRAVITY | FLAG_ROCK))) {
        dx = abs16((int16_t)column * 8 + 4 - (int16_t)l->well_x * 16);
        if (dx < 64) {
            field = l->flags & FLAG_GRAVITY;
            start = l->well_y / 8;
            end = start + (field ? 8 : 2);
            i = field ? 8 : 2;
            start = start >= 6 + i ? start - i : 6;
            if (end > 28) end = 28;
            for (row = start; row < end; ++row) {
                dy = abs16((int16_t)row * 8 + 4 - l->well_y);
                if (dx < 16 && dy < 16)
                    tiles[row - 6] = 130 + ((column + row) & 1);
                else if (field && dy < 64 &&
                         dx + dy > 64 && ((column + row) & 3) == 0)
                    tiles[row - 6] = 132;
            }
        }
    }
}

uint8_t FASTCALL game_speed(const Game *g)
{
    int16_t a, b;
    a = abs16(g->vx);
    b = abs16(g->vy);
    if (a < b) {
        a = b;
        b = abs16(g->vx);
    }
    return (uint8_t)((a + b / 2) / 4);
}

static void course_cache(Game *g)
{
    uint8_t i;
    for (i = 0; i < GATE_COUNT; ++i) {
        g->gate_x[i] = g->endless ? 256 + (int16_t)i * 256 :
                                    (int16_t)g->course->gates[i].x * 16;
        if (g->endless && ((g->section + i) & 3) == 3)
            g->gate_x[i] = 0;
        g->gap[i] = seeded_gap(g, i);
        g->gate_end[i] = g->gap[i] * 16 +
                        (g->endless ? (g->section + i >= 8 ? 80 : 96) :
                         g->course->gates[i].height * 16);
    }
    g->exit_x = (uint16_t)g->course->width * 16 - 48;
    for (i = 0; i < STAR_COUNT; ++i) {
        g->star_x[i] = g->endless ? 208U + (uint16_t)i * 256 :
                       160U + (uint16_t)i * ((g->exit_x - 224) / 2);
        g->star_y[i] = g->endless ? g->gap[i] * 16 + 48 : g->course->star_y[i];
    }
}

void game_begin(Game *g, uint8_t flight, uint8_t endless, uint16_t seed)
{
    memset(g, 0, sizeof(*g));
    if (flight >= LEVEL_COUNT)
        flight = 0;
    g->flight = flight;
    g->course = &levels[flight];
    g->endless = endless;
    g->seed = seed ? seed : 1;
    g->x = 40 * 16;
    g->y = (int16_t)g->course->start_y * 16;
    g->fuel = 6000;
    g->delivered = !(g->course->flags & FLAG_CARGO) || endless;
    g->cargo_x = 112 * 16;
    g->cargo_y = g->y;
    g->multiplier = 1;
    g->forward = 40;
    g->near_forward = 40;
    g->storm = -80;
    course_cache(g);
    hazard_cache(g);
}

static void die(Game *g, uint8_t reason)
{
    g->state = DEAD;
    g->timer = 30;
    g->events |= EVENT_CRASH;
    g->thrusting = 0;
    g->reason = reason;
}

static void gravity(Game *g)
{
    int16_t dx, dy, d;
    dx = (int16_t)g->course->well_x * 16 - g->x / 16;
    dy = g->course->well_y - g->y / 16;
    d = abs16(dx) + abs16(dy);
    if (d > 144 || d < 1)
        return;
    /* Bounded piecewise field avoids division-heavy inverse-square math. */
    g->vx += dx > 0 ? (dx > d / 2 ? 3 : 1) : (dx < -d / 2 ? -3 : -1);
    g->vy += dy > 0 ? (dy > d / 2 ? 3 : 1) : (dy < -d / 2 ? -3 : -1);
}

static void cargo(Game *g)
{
    int16_t dx, dy, px, py;
    if (g->delivered)
        return;
    px = g->x / 16;
    py = g->y / 16;
    if (!g->attached && close_to(px, py, g->cargo_x / 16, g->cargo_y / 16, 20)) {
        g->attached = 1;
        g->events |= EVENT_CARGO;
    }
    if (!g->attached)
        return;
    dx = g->x - g->cargo_x;
    dy = g->y - g->cargo_y;
    if (abs16(dx) + abs16(dy) > 24 * 16) {
        g->cargo_vx += dx / 32;
        g->cargo_vy += dy / 32;
    }
    g->cargo_vx -= g->cargo_vx / 16;
    g->cargo_vy -= g->cargo_vy / 16;
    if (g->cargo_vx > 512) g->cargo_vx = 512;
    if (g->cargo_vx < -512) g->cargo_vx = -512;
    if (g->cargo_vy > 512) g->cargo_vy = 512;
    if (g->cargo_vy < -512) g->cargo_vy = -512;
    g->cargo_x += g->cargo_vx / 16;
    g->cargo_y += g->cargo_vy / 16;
    if (game_solid(g, g->cargo_x / 16, g->cargo_y / 16, 5)) {
        die(g, 3);
        return;
    }
    if (abs16(g->cargo_x / 16 - ((int16_t)g->exit_x - 48)) < 18 &&
        abs16(g->cargo_y / 16 - g->course->exit_y) < 18 &&
        abs16(g->cargo_vx) + abs16(g->cargo_vy) < 280 && game_speed(g) < 95) {
        g->delivered = 1;
        g->attached = 0;
        g->events |= EVENT_DELIVERY;
    }
}

void game_step(Game *g, uint8_t buttons)
{
    const Level *l;
    int16_t px, py, dx, dy, target;
    uint16_t gain;
    uint8_t powered, i;
    g->events = 0;
    if (g->state != FLYING) {
        if (g->timer) --g->timer;
        return;
    }
    l = g->course;
    ++g->phase;
    hazard_cache(g);
    if (g->frames < 65535U) ++g->frames;
    if (g->near_cooldown) --g->near_cooldown;
    powered = (buttons & (BUTTON_A | BUTTON_B)) == (BUTTON_A | BUTTON_B) &&
              (g->fuel || g->endless);
    if ((buttons & (BUTTON_A | BUTTON_B)) == BUTTON_B)
        g->angle -= 3;
    else if ((buttons & (BUTTON_A | BUTTON_B)) == BUTTON_A)
        g->angle += 3;
    if (powered) {
        if (!g->thrusting) {
            if (g->burns < 255) ++g->burns;
            g->events |= EVENT_BURN;
        }
        i = g->angle >> 3;
        g->vx += sine[(i + 8) & 31];
        g->vy += sine[i];
        if (!g->endless) --g->fuel;
    }
    g->thrusting = powered;
    if (!g->endless && (l->flags & FLAG_GRAVITY))
        gravity(g);
    if (!(g->phase & 7)) {
        g->vx -= (g->vx > 0) - (g->vx < 0);
        g->vy -= (g->vy > 0) - (g->vy < 0);
    }
    if (game_speed(g) > 144) {
        g->vx -= g->vx / 32;
        g->vy -= g->vy / 32;
    }
    if (g->vx > 576) g->vx = 576;
    if (g->vx < -576) g->vx = -576;
    if (g->vy > 576) g->vy = 576;
    if (g->vy < -576) g->vy = -576;
    dx = g->vx / 16;
    dy = g->vy / 16;
    /* Each axis moves <= 2.25 pixels, below the smallest collider's diameter. */
    g->x += dx;
    g->y += dy;
    if (game_solid(g, g->x / 16, g->y / 16, 4)) {
        die(g, 1);
        return;
    }
    px = g->x / 16;
    py = g->y / 16;
    if (g->endless) {
        if (px > (int16_t)g->forward) {
            gain = (uint16_t)px - g->forward;
            g->score = add_score(g->score, gain * g->multiplier);
            g->forward = (uint16_t)px;
        }
        g->storm_sub += 4 + (g->section < 32 ? g->section / 2 : 16);
        if (g->storm_sub >= 16) {
            g->storm += g->storm_sub / 16;
            g->storm_sub &= 15;
        }
        if (px < g->storm + 5) {
            die(g, 4);
            return;
        }
    }
    for (i = 0; i < STAR_COUNT; ++i) {
        if (!(g->stars & (1 << i)) &&
            abs16(px - g->star_x[i]) < 12 && abs16(py - g->star_y[i]) < 12) {
            g->stars |= 1 << i;
            g->score = add_score(g->score, 100U * g->multiplier);
            if (g->multiplier < 5) ++g->multiplier;
            g->events |= EVENT_STAR;
        }
    }
    if (g->endless && !g->near_cooldown && game_speed(g) > 80 &&
        px >= (int16_t)g->forward - 1 && px > (int16_t)g->near_forward + 32 &&
        (game_solid(g, px, py, 12))) {
        g->near_cooldown = 120;
        g->near_forward = (uint16_t)px;
        g->score = add_score(g->score, 25U * g->multiplier);
        g->events |= EVENT_NEAR;
    }
    if (!g->endless)
        cargo(g);
    if (g->state != FLYING)
        return;
    if (!g->endless && g->delivered &&
        abs16(px - g->exit_x) < 14 && abs16(py - l->exit_y) < 14 &&
        (!(l->flags & FLAG_PRECISION) || game_speed(g) < 95)) {
        g->state = COMPLETE;
        g->thrusting = 0;
        g->events |= EVENT_DONE;
    }
    if (!g->fuel && !g->endless) {
        if (++g->exhausted >= 300) {
            die(g, 2);
            return;
        }
    }
    if (g->endless && px >= 768) {
        g->x -= 512 * 16;
        g->forward -= 512;
        g->near_forward = g->near_forward > 512 ? g->near_forward - 512 : 0;
        g->storm -= 512;
        if (g->storm < -1024) g->storm = -1024;
        g->section += 2;
        g->stars >>= 2;
        course_cache(g);
        px -= 512;
    }
    target = px - 96;
    if (target < 0) target = 0;
    if (!g->endless && target > (int16_t)l->width * 16 - 256)
        target = (int16_t)l->width * 16 - 256;
    g->camera = target;
}

void progress_default(Progress *p)
{
    uint8_t i;
    memset(p, 0, sizeof(*p));
    p->music = p->sfx = 1;
    for (i = 0; i < LEVEL_COUNT; ++i)
        p->best[i] = NO_RECORD;
}

void progress_award(Progress *p, const Game *g)
{
    uint8_t mask;
    if (g->endless) {
        if (g->score > p->endless_best) p->endless_best = g->score;
        return;
    }
    if (g->state != COMPLETE)
        return;
    mask = 1;
    if (g->stars == 7) mask |= 2;
    if (g->frames <= (uint16_t)levels[g->flight].par * 60) mask |= 4;
    if (g->fuel >= 5400 && g->delivered) mask |= 8;
    if (g->burns <= levels[g->flight].burn_target) mask |= 16;
    p->mastery[g->flight] |= mask;
    if (g->frames < p->best[g->flight]) p->best[g->flight] = g->frames;
    if (g->flight >= p->unlocked && g->flight < LEVEL_COUNT - 1)
        p->unlocked = g->flight + 1;
}

static uint16_t checksum(const uint8_t *bytes)
{
    uint16_t sum;
    uint8_t i;
    sum = 0x51af;
    for (i = 0; i < SAVE_SIZE - 2; ++i)
        sum = (sum << 1) ^ (sum >> 15) ^ bytes[i];
    return sum;
}

void save_encode(const Progress *p, uint8_t *bytes)
{
    uint8_t i;
    uint16_t sum;
    memset(bytes, 0, SAVE_SIZE);
    bytes[0] = 'S'; bytes[1] = 'H'; bytes[2] = 'F'; bytes[3] = 1;
    bytes[4] = p->unlocked; bytes[5] = p->music; bytes[6] = p->sfx;
    bytes[7] = (uint8_t)p->endless_best;
    bytes[8] = (uint8_t)(p->endless_best >> 8);
    bytes[9] = (uint8_t)p->deaths;
    bytes[10] = (uint8_t)(p->deaths >> 8);
    for (i = 0; i < LEVEL_COUNT; ++i) {
        bytes[12 + i] = p->mastery[i];
        bytes[32 + i * 2] = (uint8_t)p->best[i];
        bytes[33 + i * 2] = (uint8_t)(p->best[i] >> 8);
    }
    sum = checksum(bytes);
    bytes[SAVE_SIZE - 2] = (uint8_t)sum;
    bytes[SAVE_SIZE - 1] = (uint8_t)(sum >> 8);
}

uint8_t save_decode(Progress *p, const uint8_t *bytes)
{
    uint8_t i;
    uint16_t sum;
    sum = checksum(bytes);
    if (bytes[0] != 'S' || bytes[1] != 'H' || bytes[2] != 'F' || bytes[3] != 1 ||
        bytes[4] >= LEVEL_COUNT || bytes[5] > 1 || bytes[6] > 1 ||
        bytes[SAVE_SIZE - 2] != (uint8_t)sum ||
        bytes[SAVE_SIZE - 1] != (uint8_t)(sum >> 8))
        return 0;
    for (i = 0; i < LEVEL_COUNT; ++i)
        if (bytes[12 + i] > 31) return 0;
    progress_default(p);
    p->unlocked = bytes[4]; p->music = bytes[5]; p->sfx = bytes[6];
    p->endless_best = bytes[7] | ((uint16_t)bytes[8] << 8);
    p->deaths = bytes[9] | ((uint16_t)bytes[10] << 8);
    for (i = 0; i < LEVEL_COUNT; ++i) {
        p->mastery[i] = bytes[12 + i];
        p->best[i] = bytes[32 + i * 2] | ((uint16_t)bytes[33 + i * 2] << 8);
    }
    return 1;
}
