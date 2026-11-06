#include "game.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>

static void controls(void)
{
    Game g;
    uint8_t angle;
    game_begin(&g, 0, 0, 1);
    game_step(&g, BUTTON_A | BUTTON_B);
    assert(g.vx > 0 && g.vy == 0 && g.angle == 0);
    assert(g.burns == 1 && g.fuel < 6000);
    game_step(&g, BUTTON_A | BUTTON_B);
    assert(g.burns == 1);
    game_step(&g, BUTTON_B);
    assert(g.angle == 253 && g.vx > 0 && !g.thrusting);
    angle = g.angle;
    game_step(&g, 0);
    assert(g.angle == angle && g.vx > 0);
    game_step(&g, BUTTON_A);
    assert(g.angle == 0);
    game_step(&g, BUTTON_A | BUTTON_B);
    assert(g.burns == 2 && g.angle == 0);
    game_step(&g, BUTTON_A);
    assert(g.angle == 3 && !g.thrusting);
}

static void braking_and_fuel(void)
{
    Game g;
    uint16_t fuel;
    game_begin(&g, 0, 0, 1);
    g.vx = 300;
    g.angle = 128;
    fuel = g.fuel;
    game_step(&g, BUTTON_A | BUTTON_B);
    assert(g.vx < 300 && g.vx > 0);
    assert(g.fuel < fuel);
    fuel = g.fuel;
    game_step(&g, BUTTON_A);
    assert(g.fuel == fuel && g.vx > 0);
    g.fuel = 1;
    game_step(&g, BUTTON_A | BUTTON_B);
    assert(g.fuel == 0);
    g.vx = g.vy = 0;
    for (unsigned i = 0; i < 301 && g.state == FLYING; ++i)
        game_step(&g, BUTTON_A | BUTTON_B);
    assert(g.state == DEAD && g.reason == 2);
}

static void collision(void)
{
    Game g;
    game_begin(&g, 4, 0, 1);
    assert(game_solid(&g, 1, 120, 4));
    assert(game_solid(&g, 200, 36, 4));
    assert(!game_solid(&g, 40, 128, 4));
    assert(game_solid(&g, levels[4].gates[0].x * 16, 60, 4));
    assert(!game_solid(&g, levels[4].gates[0].x * 16 + 8,
                       (levels[4].gates[0].gap * 16) + 32, 4));
    g.x = (levels[4].gates[0].x * 16 - 5) * 16;
    g.y = 60 * 16;
    g.vx = 576;
    game_step(&g, 0);
    assert(g.state == DEAD);
}

static void exits_and_cargo(void)
{
    Game g;
    game_begin(&g, 0, 0, 1);
    g.x = (int16_t)(game_exit_x(&g) * 16);
    g.y = levels[0].exit_y * 16;
    g.vx = 400;
    game_step(&g, 0);
    assert(g.state == COMPLETE);
    game_begin(&g, 3, 0, 1);
    g.x = (int16_t)(game_exit_x(&g) * 16);
    g.y = levels[3].exit_y * 16;
    g.vx = 400;
    game_step(&g, 0);
    assert(g.state == FLYING);
    g.vx = 0;
    game_step(&g, 0);
    assert(g.state == COMPLETE);
    game_begin(&g, 12, 0, 1);
    g.x = g.cargo_x;
    g.y = g.cargo_y;
    game_step(&g, 0);
    assert(g.attached && !g.delivered && (g.events & EVENT_CARGO));
    g.x = (int16_t)((game_exit_x(&g) - 48) * 16);
    g.y = levels[12].exit_y * 16;
    g.cargo_x = g.x;
    g.cargo_y = g.y;
    game_step(&g, 0);
    assert(g.delivered && (g.events & EVENT_DELIVERY));
    game_begin(&g, 12, 0, 1);
    g.x = (int16_t)(game_exit_x(&g) * 16);
    g.y = levels[12].exit_y * 16;
    game_step(&g, 0);
    assert(g.state == FLYING);
    g.attached = 1;
    g.cargo_x = 160 * 16;
    g.cargo_y = 32 * 16;
    game_step(&g, 0);
    assert(g.state == DEAD && g.reason == 3);
}

static void stars_and_endless(void)
{
    Game g, other;
    uint16_t score;
    game_begin(&g, 0, 0, 1);
    g.x = (int16_t)(game_star_x(&g, 0) * 16);
    g.y = (int16_t)(game_star_y(&g, 0) * 16);
    game_step(&g, 0);
    assert(g.stars == 1 && (g.events & EVENT_STAR));
    game_step(&g, 0);
    assert(!(g.events & EVENT_STAR));
    game_begin(&g, 0, 1, 1234);
    game_begin(&other, 0, 1, 1234);
    assert(game_gap(&g, 0) == game_gap(&other, 0));
    for (unsigned i = 0; i < 400; ++i) {
        game_step(&g, BUTTON_A | BUTTON_B);
        game_step(&other, BUTTON_A | BUTTON_B);
        assert(!memcmp(&g, &other, sizeof g));
    }
    game_begin(&g, 0, 1, 12);
    g.x = 100 * 16;
    game_step(&g, 0);
    score = g.score;
    g.x = 90 * 16;
    game_step(&g, 0);
    g.x = 100 * 16;
    game_step(&g, 0);
    assert(g.score == score && g.fuel == 6000);
    game_begin(&g, 0, 1, 12);
    g.x = 246 * 16;
    g.y = 60 * 16;
    g.vx = 400;
    game_step(&g, 0);
    assert(g.events & EVENT_NEAR);
    g.near_cooldown = 0;
    g.x = 246 * 16;
    game_step(&g, 0);
    assert(!(g.events & EVENT_NEAR));
    game_begin(&g, 0, 1, 12);
    g.x = 767 * 16;
    g.y = game_star_y(&g, 2) * 16;
    g.vx = 576;
    g.forward = 767;
    {
        uint8_t gap = game_gap(&g, 2);
        uint8_t tiles[24];
        game_step(&g, 0);
        assert(g.state == FLYING && g.section == 2 && g.x / 16 < 300);
        assert(game_gap(&g, 0) == gap);
        assert(g.gate_x[1] == 0);
        for (unsigned c = 0; c < 128; ++c) {
            game_column(&g, (uint8_t)c, tiles);
            for (unsigned row = 6; row < 30; ++row)
                assert(tiles[row - 6] == game_tile(&g, (uint8_t)c, (uint8_t)row));
        }
    }
    for (unsigned seed = 1; seed < 1000; ++seed) {
        game_begin(&g, 0, 1, (uint16_t)seed);
        for (unsigned i = 0; i < 4; ++i) {
            uint8_t gap = game_gap(&g, (uint8_t)i);
            assert(gap >= 4 && gap <= 8);
        }
    }
}

static void gravity_and_speed(void)
{
    Game g;
    game_begin(&g, 8, 0, 1);
    g.x = (levels[8].well_x * 16 - 80) * 16;
    g.y = (levels[8].well_y + 48) * 16;
    game_step(&g, 0);
    assert(g.vx > 0 && g.vy < 0 && g.angle == 0);
    game_begin(&g, 0, 0, 1);
    g.vx = 5000;
    game_step(&g, 0);
    assert(g.vx <= 576 && g.x / 16 <= 43);
}

static void saves_and_mastery(void)
{
    Progress p, decoded;
    Game g;
    uint8_t bytes[SAVE_SIZE];
    progress_default(&p);
    assert(p.unlocked == 0 && p.best[0] == NO_RECORD);
    game_begin(&g, 0, 0, 1);
    g.state = DEAD;
    progress_award(&p, &g);
    assert(p.unlocked == 0 && p.mastery[0] == 0);
    g.state = COMPLETE;
    g.frames = 900;
    g.stars = 7;
    g.burns = 2;
    progress_award(&p, &g);
    assert(p.unlocked == 1 && p.mastery[0] == 31 && p.best[0] == 900);
    g.frames = 1200;
    g.stars = 0;
    g.fuel = 100;
    progress_award(&p, &g);
    assert(p.best[0] == 900 && p.mastery[0] == 31);
    save_encode(&p, bytes);
    assert(save_decode(&decoded, bytes));
    assert(decoded.best[0] == 900 && decoded.mastery[0] == 31);
    bytes[41] ^= 0x10;
    assert(!save_decode(&decoded, bytes));
    memset(bytes, 0xff, sizeof bytes);
    assert(!save_decode(&decoded, bytes));
}

static void courses(void)
{
    Game g;
    uint8_t tiles[24];
    for (unsigned i = 0; i < LEVEL_COUNT; ++i) {
        game_begin(&g, (uint8_t)i, 0, 1);
        assert(!game_solid(&g, g.x / 16, g.y / 16, 4));
        assert(!game_solid(&g, game_exit_x(&g), levels[i].exit_y, 4));
        for (unsigned s = 0; s < STAR_COUNT; ++s)
            assert(!game_solid(&g, game_star_x(&g, (uint8_t)s),
                               game_star_y(&g, (uint8_t)s), 4));
        for (unsigned gate = 0; gate < GATE_COUNT; ++gate) {
            const Gate *v = &levels[i].gates[gate];
            assert(!v->x || (v->gap >= 3 && v->gap + v->height <= 14));
        }
        for (unsigned c = 0; c < levels[i].width * 2; ++c) {
            game_column(&g, (uint8_t)c, tiles);
            for (unsigned row = 6; row < 30; ++row)
                assert(tiles[row - 6] == game_tile(&g, (uint8_t)c, (uint8_t)row));
        }
    }
}

int main(void)
{
    controls();
    braking_and_fuel();
    collision();
    exits_and_cargo();
    stars_and_endless();
    gravity_and_speed();
    saves_and_mastery();
    courses();
    puts("PASS: controls, braking, fuel, collision, exits, cargo, stars, endless, saves, 20 courses");
    return 0;
}
