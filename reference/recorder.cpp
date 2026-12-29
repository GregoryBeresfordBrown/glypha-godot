// Records what the original game does, step by step, with no screen and no
// sound. The new core is correct when it reproduces these records exactly.
//
// The game's rules are compiled from reference/original/GLGame.cpp, untouched
// (kainjow/Glypha, see original/COMMIT). Everything around the rules is
// replaced here by parts that do nothing (drawing, images, fonts, prefs) or
// that only take note (sounds), and by a random number generator that a port
// can copy bit for bit.
//
// usage: recorder <policy> <seed> <level> <lives> <steps> [dump <from> <count>]
//   policy  idle | random | walker | hunter | diver | squatter: who plays (see pressed())
//   seed    for the game's random numbers and for the player's
//   level   0 for a normal game. For a later level the game is started and
//           then moved there: levelOn = level, setUpLevel(), generateEnemies(),
//           resetPlayer(true)
//   lives   set after the start (the game's own number is 5)
//   steps   how many steps of 1/30 s at most; a record ends with the game
//
// It writes one line for a step: the keys held (1 left, 2 right, 4 flap), a
// checksum of the whole state after the step, and the sounds the step played.
// With "dump", the steps from <from> on are written out value by value.

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <new>
#include <pthread.h>
#include <string>
#include <vector>

#define private public
#include "GLGame.h"
#undef private

// ---- The parts around the rules ----

namespace {

// The game's random numbers: a 32-bit linear congruential generator
// (Numerical Recipes' constants). A port keeps `state` in 32 bits:
//   state = (state * 1664525 + 1013904223) mod 2^32
//   randomInt(end) = (state >> 16) mod end
unsigned gRandomState = 0;
std::vector<int> gSounds;  // what the step played, in order

}

namespace GL {

Utils::Utils() : mach_convert(0.0) {}
int Utils::randomInt(int end) const
{
    gRandomState = gRandomState * 1664525u + 1013904223u;
    return static_cast<int>((gRandomState >> 16) % static_cast<unsigned>(end));
}
double Utils::now() const { return 0.0; }

void Sounds::initContext() { context = nullptr; }
void Sounds::load(int, const unsigned char *, unsigned) {}
void Sounds::play(int which) { gSounds.push_back(which); }

void Renderer::resize(int, int) {}
void Renderer::clear() {}
void Renderer::fillRect(const Rect&) {}
void Renderer::setFillColor(float, float, float) {}
void Renderer::beginLines(float, bool) {}
void Renderer::endLines() {}
void Renderer::moveTo(int, int) {}
void Renderer::lineTo(int, int) {}
Rect Renderer::bounds() { return Rect(); }

Image::Image() : texture_(0), width_(0), height_(0), alpha_(false), colorBlending_(false) {}
void Image::load(const unsigned char *, size_t) {}
bool Image::isLoaded() const { return true; }
void Image::draw(const Point *, size_t, const Point *, size_t) const {}
void Image::draw(const Rect&, const Rect&) const {}
void Image::draw(const Rect&) const {}
void Image::draw(int, int) const {}
int Image::width() const { return 0; }
int Image::height() const { return 0; }
void Image::setAllowColorBlending(bool) {}

Font::Font(const unsigned char *, size_t) : first_char_(0), base_(0), lineHeight_(0) {}
void Font::drawText(const char *, int, int, const Image&) const {}
int Font::measureText(const char *) const { return 0; }
int Font::lineHeight() const { return 0; }

void Cursor::obscure() {}
void Cursor::show() {}

bool Prefs::load(PrefsInfo&) { return false; }
void Prefs::save(const PrefsInfo&) {}

}

namespace {

// ---- The state, value by value ----
//
// The order here is the order of the checksum. A port walks its own state in
// the same order.

struct Walk {
    unsigned sum = 2166136261u;
    bool print = false;
    void put(const char *name, int value)
    {
        sum = (sum * 16777619u) ^ static_cast<unsigned>(value);
        if (print) {
            printf("  %s %d\n", name, value);
        }
    }
    void put(const std::string& name, const GL::Rect& r)
    {
        put((name + ".left").c_str(), r.left);
        put((name + ".top").c_str(), r.top);
        put((name + ".right").c_str(), r.right);
        put((name + ".bottom").c_str(), r.bottom);
    }
};

void walk(const GL::Game& g, Walk& w)
{
    w.put("playing", g.playing);
    w.put("evenFrame", g.evenFrame);
    w.put("flapKeyDown", g.flapKeyDown);
    w.put("numLedges", g.numLedges);
    w.put("levelOn", g.levelOn);
    w.put("livesLeft", g.livesLeft);
    w.put("score", g.score_);
    w.put("countDownTimer", g.countDownTimer);
    w.put("numEnemies", g.numEnemies);
    w.put("numEnemiesThisLevel", g.numEnemiesThisLevel);
    w.put("deadEnemies", g.deadEnemies);
    w.put("numOwls", g.numOwls);
    w.put("spawnedEnemies", g.spawnedEnemies);
    w.put("lightningCount", g.lightningCount);
    w.put("newGameLightning", g.newGameLightning);
    w.put("flashObelisks", g.flashObelisks);

    const auto& p = g.thePlayer;
    w.put("player.dest", p.dest);
    w.put("player.wasDest", p.wasDest);
    w.put("player.wrap", p.wrap);
    w.put("player.h", p.h);
    w.put("player.v", p.v);
    w.put("player.wasH", p.wasH);
    w.put("player.wasV", p.wasV);
    w.put("player.hVel", p.hVel);
    w.put("player.vVel", p.vVel);
    w.put("player.srcNum", p.srcNum);
    w.put("player.mode", p.mode);
    w.put("player.frame", p.frame);
    w.put("player.facingRight", p.facingRight);
    w.put("player.flapping", p.flapping);
    w.put("player.walking", p.walking);
    w.put("player.wrapping", p.wrapping);
    w.put("player.clutched", p.clutched);

    w.put("hand.dest", g.theHand.dest);
    w.put("hand.mode", g.theHand.mode);

    const auto& eye = g.theEye;
    w.put("eye.dest", eye.dest);
    w.put("eye.mode", eye.mode);
    w.put("eye.opening", eye.opening);
    w.put("eye.srcNum", eye.srcNum);
    w.put("eye.frame", eye.frame);
    w.put("eye.killed", eye.killed);
    w.put("eye.entering", eye.entering);

    for (int i = 0; i < kMaxEnemies; ++i) {
        const auto& e = g.theEnemies[i];
        const std::string n = "enemy" + std::to_string(i) + ".";
        w.put(n + "dest", e.dest);
        w.put(n + "wasDest", e.wasDest);
        w.put((n + "h").c_str(), e.h);
        w.put((n + "v").c_str(), e.v);
        w.put((n + "wasH").c_str(), e.wasH);
        w.put((n + "wasV").c_str(), e.wasV);
        w.put((n + "hVel").c_str(), e.hVel);
        w.put((n + "vVel").c_str(), e.vVel);
        w.put((n + "srcNum").c_str(), e.srcNum);
        w.put((n + "mode").c_str(), e.mode);
        w.put((n + "kind").c_str(), e.kind);
        w.put((n + "frame").c_str(), e.frame);
        w.put((n + "heightSmell").c_str(), e.heightSmell);
        w.put((n + "targetAlt").c_str(), e.targetAlt);
        w.put((n + "flapImpulse").c_str(), e.flapImpulse);
        w.put((n + "pass").c_str(), e.pass);
        w.put((n + "maxHVel").c_str(), e.maxHVel);
        w.put((n + "maxVVel").c_str(), e.maxVVel);
        w.put((n + "facingRight").c_str(), e.facingRight);
    }

    for (int i = 0; i < kNumLightningPts; ++i) {
        const std::string n = "lightning" + std::to_string(i) + ".";
        w.put((n + "left.h").c_str(), g.leftLightningPts[i].h);
        w.put((n + "left.v").c_str(), g.leftLightningPts[i].v);
        w.put((n + "right.h").c_str(), g.rightLightningPts[i].h);
        w.put((n + "right.v").c_str(), g.rightLightningPts[i].v);
    }
}

// ---- Who plays ----

enum { kLeft = 1, kRight = 2, kFlap = 4 };

// The player's own random numbers, apart from the game's.
unsigned gPlayerState = 0;
int chance(int end)
{
    gPlayerState = gPlayerState * 22695477u + 1u;
    return static_cast<int>((gPlayerState >> 16) % static_cast<unsigned>(end));
}

int gHeld = 0;      // what the random player holds
int gWild = 0;      // steps the hunter still plays at random

int pressedAtRandom()
{
    if (chance(12) == 0) {
        gHeld ^= kLeft;
    }
    if (chance(12) == 0) {
        gHeld ^= kRight;
    }
    if (chance(3) == 0) {
        gHeld ^= kFlap;
    }
    if (chance(40) == 0) {
        gHeld = 0;
    }
    return gHeld;
}

// The shortest way round from one h to another on a screen that wraps at 640.
int wayRound(int from, int to)
{
    int d = to - from;
    if (d > 320) {
        d -= 640;
    } else if (d < -320) {
        d += 640;
    }
    return d;
}

// A player that goes for the nearest enemy from above, and for eggs. It is no
// good at the game. It is there so that the records hold kills, eggs caught,
// later levels and the hand, which a random player seldom reaches.
int pressedByHunter(const GL::Game& g, long step)
{
    if (gWild > 0) {
        --gWild;
        return pressedAtRandom();
    }
    if (chance(150) == 0) {
        gWild = 10 + chance(40);
    }
    const auto& p = g.thePlayer;
    int keys = 0;
    int best = -1, bestDistance = 1 << 30;
    bool egg = false;
    for (int i = 0; i < g.numEnemies; ++i) {
        const auto& e = g.theEnemies[i];
        const bool alive = (e.mode == 0 || e.mode == 1 || e.mode == 3);
        const bool isEgg = (e.mode == 4 || e.mode == 5);
        if (!alive && !isEgg) {
            continue;
        }
        int distance = std::abs(wayRound(p.dest.left, e.dest.left)) + std::abs(e.dest.top - p.dest.top);
        if (isEgg) {
            distance /= 2;  // an egg first: it hatches
        }
        if (distance < bestDistance) {
            bestDistance = distance;
            best = i;
            egg = isEgg;
        }
    }
    int aimTop = 200;
    if (best >= 0) {
        const auto& e = g.theEnemies[best];
        const int way = wayRound(p.dest.left, e.dest.left);
        if (way > 6) {
            keys |= kRight;
        } else if (way < -6) {
            keys |= kLeft;
        }
        aimTop = egg ? e.dest.top - 10 : e.dest.top - 28;
    }
    if (p.dest.bottom > 400) {
        aimTop = std::min(aimTop, 300);  // away from the lava
    }
    // A flap needs the key let go in between: every other step at the most.
    if ((p.dest.top > aimTop || p.mode == -1) && (step % 2 == 0)) {
        keys |= kFlap;
    }
    return keys;
}

// A player that flies down to where the hand lurks, and struggles once it is
// held: turns about and flaps. For the hand's rules, which the others seldom meet.
int pressedByDiver(const GL::Game& g, long step)
{
    const auto& p = g.thePlayer;
    int keys = 0;
    if (p.clutched) {
        keys = ((step / (3 + chance(3))) % 2) ? kLeft : kRight;
        if (step % 2 == 0 && chance(4) != 0) {
            keys |= kFlap;
        }
        return keys;
    }
    const int way = wayRound(p.dest.left, 72);
    if (way > 6) {
        keys |= kRight;
    } else if (way < -6) {
        keys |= kLeft;
    }
    if ((p.dest.top > 372 || p.mode == -1) && (step % 2 == 0)) {
        keys |= kFlap;
    }
    return keys;
}

// A player that settles on the pads the enemies rise from, one pad after
// another. For what happens when an enemy comes up under the player.
int gPad = 0;
int pressedBySquatter(const GL::Game& g, long step)
{
    if (chance(400) == 0) {
        gPad = chance(5);
    }
    const auto& p = g.thePlayer;
    const auto& pad = g.enemyInitRects[gPad];
    int keys = 0;
    const int way = wayRound(p.dest.left, pad.left);
    if (way > 8) {
        keys |= kRight;
    } else if (way < -8) {
        keys |= kLeft;
    }
    const int above = (way > 8 || way < -8) ? 30 : 0;  // stay clear of the ledge until over the pad
    if ((p.dest.bottom > pad.top - above || p.mode == -1) && (step % 2 == 0)) {
        keys |= kFlap;
    }
    return keys;
}

int pressed(const std::string& policy, const GL::Game& g, long step)
{
    if (policy == "idle") {
        return 0;
    }
    if (policy == "random") {
        return pressedAtRandom();
    }
    if (policy == "walker") {
        // Up and down a ledge, with a flap now and then.
        if (chance(25) == 0) {
            gHeld = (chance(2) ? kLeft : kRight);
        }
        return gHeld | ((chance(30) == 0) ? kFlap : 0);
    }
    if (policy == "diver") {
        return pressedByDiver(g, step);
    }
    if (policy == "squatter") {
        return pressedBySquatter(g, step);
    }
    return pressedByHunter(g, step);
}

void hold(GL::Game& g, int was, int now)
{
    const struct { int bit; GL::Game::Key key; } keys[] = {
        {kLeft, GL::Game::KeyLeftArrow}, {kRight, GL::Game::KeyRightArrow}, {kFlap, GL::Game::KeySpacebar}};
    for (const auto& k : keys) {
        if ((now & k.bit) && !(was & k.bit)) {
            g.handleKeyDownEvent(k.key);
        } else if (!(now & k.bit) && (was & k.bit)) {
            g.handleKeyUpEvent(k.key);
        }
    }
}

void started(GL::Game::Event, void *) {}
void highScore(const char *, int, void *) {}

}

int main(int argc, char **argv)
{
    if (argc != 6 && argc != 9) {
        fprintf(stderr, "usage: recorder <policy> <seed> <level> <lives> <steps> [dump <from> <count>]\n");
        return 2;
    }
    const std::string policy = argv[1];
    const unsigned seed = static_cast<unsigned>(strtoul(argv[2], nullptr, 10));
    const int level = atoi(argv[3]);
    const int lives = atoi(argv[4]);
    const long steps = atol(argv[5]);
    const long dumpFrom = (argc == 9) ? atol(argv[7]) : -1;
    const long dumpCount = (argc == 9) ? atol(argv[8]) : 0;

    // Zeroed first, so that what the game leaves unset is 0 and not chance.
    void *memory = calloc(1, sizeof(GL::Game));
    GL::Game *game = new (memory) GL::Game(started, highScore, nullptr);
    game->now = 0.0;
    gRandomState = seed;
    gPlayerState = seed ^ 0x9E3779B9u;

    game->newGame();
    if (level > 0) {
        game->levelOn = level;
        game->setUpLevel();
        game->generateEnemies();
        game->resetPlayer(true);
    }
    game->livesLeft = lives;

    printf("# glypha trace 1\n");
    printf("# policy %s seed %u level %d lives %d\n", policy.c_str(), seed, level, lives);

    int held = 0;
    long counts[32] = {0};
    // What the record went through, for the summary: modes are -1 to 16.
    unsigned playerModes = 0, handModes = 0, eyeModes = 0, enemyModes = 0, enemyKinds = 0;
    long step = 0;
    for (; step < steps && game->playing; ++step) {
        const int keys = pressed(policy, *game, step);
        hold(*game, held, keys);
        held = keys;
        gSounds.clear();
        game->update();
        game->now += 1.0 / 30.0;

        Walk w;
        w.print = (dumpFrom >= 0 && step >= dumpFrom && step < dumpFrom + dumpCount);
        if (w.print) {
            printf("step %ld keys %d\n", step, keys);
        }
        walk(*game, w);
        if (dumpFrom < 0) {
            printf("%d %08x", keys, w.sum);
            for (int which : gSounds) {
                printf(" %d", which);
            }
            printf("\n");
        }
        for (int which : gSounds) {
            ++counts[which & 31];
        }
        playerModes |= 1u << (game->thePlayer.mode + 1);
        handModes |= 1u << (game->theHand.mode + 1);
        eyeModes |= 1u << (game->theEye.mode + 1);
        for (int i = 0; i < game->numEnemies; ++i) {
            enemyModes |= 1u << (game->theEnemies[i].mode + 1);
            enemyKinds |= 1u << (game->theEnemies[i].kind + 1);  // -1 until it has spawned
        }
    }
    fprintf(stderr, "%s seed %u level %d: %ld steps, ended %d, level %d, score %d, lives %d, sounds",
            policy.c_str(), seed, level, step, !game->playing, game->levelOn, game->score_, game->livesLeft);
    for (int i = 0; i < 14; ++i) {
        fprintf(stderr, " %ld", counts[i]);
    }
    fprintf(stderr, ", modes player %x hand %x eye %x enemy %x kinds %x\n", playerModes, handModes, eyeModes, enemyModes, enemyKinds);
    return 0;
}
