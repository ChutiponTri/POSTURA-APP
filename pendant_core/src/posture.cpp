#include "pendant_board.h"
#include "posture.h"
#include "config.h"
#include "battery.h"
#include "vibe.h"
#include "comm.h"
#include <math.h>
#include <string.h>

// ---------------------------------------------------------------------------
// Parameters: single source of truth for ranges/defaults (CFG?, CFG key=value, app presets mirror these).
// ---------------------------------------------------------------------------
const CfgDef cfgDefs[K_COUNT] = {
  {"en",     0, 1,    1,   "alerts on (pendant buzzes on its own, phone or not)"},
  {"warn",   3, 60,   10,  "deg: WARNING (no buzz)"},
  {"slouch", 5, 90,   20,  "deg: SLOUCH (grace timer runs)"},
  {"side",   0, 90,   0,   "deg: side lean counts as slouch, 0 = off (needs CAL FWD)"},
  {"hyst",   1, 10,   3,   "deg: must drop this far below a limit to leave a state"},
  {"grace",  1, 600,  10,  "s: slouch held before the first buzz"},
  {"motion", 10, 500, 60,  "deg/s: gyro above this = moving (timer paused)"},
  {"still",  0, 30,   2,   "s: stillness needed after motion before the timer resumes"},
  {"repeat", 0, 600,  30,  "s: reminder interval while still slouching, 0 = once"},
  {"maxrep", 1, 20,   3,   "buzzes per episode at most"},
  {"pulses", 1, 5,    2,   "pattern: pulses per buzz"},
  {"on",     50, 2000, 300, "pattern: ms on"},
  {"off",    50, 2000, 200, "pattern: ms between pulses"},
  {"pwr",    10, 100, 100, "pattern: strength %"},
  {"tau",    100, 5000, 500, "ms: angle smoothing (pendant swing filter)"},
  {"rate",   0, 25,   10,  "Hz: posture packets to the phone, 0 = off"},
};

#define V(k) (cfg.v[k])
#define RAD2DEG 57.29578f

// ---------------------------------------------------------------------------
// State
// ---------------------------------------------------------------------------
static float grav[3] = {0, 0, 1};      // smoothed gravity (g)
static PostureLive live = {ST_NOCAL, 0, 0, 0, 255, 0, false};
static uint8_t level = ST_GOOD;        // posture level ignoring motion: GOOD/WARN/SLOUCH
static uint32_t lastMotionMs = 0;
static float heldS = 0;                // slouch time counted (paused while moving)
static float nextAlertAt = 0;          // heldS value of the next buzz
static uint32_t episodeStartMs = 0, firstAlertMs = 0;
static float peakDeg = 0;
static bool dismissed = false;
static uint32_t snoozeUntilMs = 0;
static uint32_t unixAtSync = 0, msAtSync = 0;
static bool timeSynced = false;
static uint16_t eventId = 0;
static uint16_t postureSeq = 0;
static float sinceTx = 0;
static bool lowBat = false;
static PostureStats stats = {{0, 0, 0, 0, 0}, 0, 0, 0, 255};

// ---------------------------------------------------------------------------
// Event ring (RAM). Each event = the 18-byte packet sent to the phone.
// ---------------------------------------------------------------------------
#define LOG_SIZE 64
static uint8_t logBuf[LOG_SIZE][18];
static uint16_t logHead = 0, logCount = 0;  // oldest at (logHead - logCount)

static void put16(uint8_t *p, int16_t v) { p[0] = v & 0xFF; p[1] = ((uint16_t)v) >> 8; }
static void putU32(uint8_t *p, uint32_t v) { for (int i = 0; i < 4; i++) p[i] = (v >> (8 * i)) & 0xFF; }
static int16_t deci(float deg) {
  float v = deg * 10.0f;
  if (v > 32767) v = 32767;
  if (v < -32768) v = -32768;
  return (int16_t)lroundf(v);
}

uint32_t postureNow(void) {
  if (timeSynced) return unixAtSync + (millis() - msAtSync) / 1000;
  return millis() / 1000;
}
bool postureTimeSynced(void) { return timeSynced; }
void postureSetTime(uint32_t unix) { unixAtSync = unix; msAtSync = millis(); timeSynced = true; }

// Event packet (18 B): 0 type 0x82 | 1-2 id | 3-6 time (unix or uptime s) | 7 kind | 8 alert#/count |
// 9-10 episode duration s | 11-12 peak 0.1° | 13 flags (bit0 time synced, bit1 dismissed) |
// 14-15 reaction s (first buzz → corrected, 0xFFFF n/a) | 16 battery % | 17 state
static void emitEvent(uint8_t kind, uint8_t n, uint16_t durS, float peak, uint16_t reactionS) {
  uint8_t p[18];
  p[0] = 0x82;
  put16(p + 1, (int16_t)(++eventId));
  putU32(p + 3, postureNow());
  p[7] = kind;
  p[8] = n;
  put16(p + 9, (int16_t)durS);
  put16(p + 11, deci(peak));
  p[13] = (timeSynced ? 0x01 : 0) | (dismissed ? 0x02 : 0);
  put16(p + 14, (int16_t)reactionS);
  p[16] = batteryPct;
  p[17] = live.state;
  memcpy(logBuf[logHead], p, 18);
  logHead = (logHead + 1) % LOG_SIZE;
  if (logCount < LOG_SIZE) logCount++;
  txSend(p, sizeof(p));  // dropped if no phone; stays in the ring for LOG?
}

uint16_t postureLogCount(void) { return logCount; }

void postureLogReplay(void) {
  for (uint16_t i = 0; i < logCount; i++) {
    uint16_t idx = (logHead + LOG_SIZE - logCount + i) % LOG_SIZE;
    txSend(logBuf[idx], 18);
    vTaskDelay(pdMS_TO_TICKS(15));
  }
}

void postureLogAck(uint16_t id) {
  // drop events with id <= given id (ids are increasing; handles wrap by distance)
  while (logCount > 0) {
    uint16_t idx = (logHead + LOG_SIZE - logCount) % LOG_SIZE;
    uint16_t eid = logBuf[idx][1] | (logBuf[idx][2] << 8);
    if ((int16_t)(id - eid) < 0) break;
    logCount--;
  }
}

// ---------------------------------------------------------------------------
void postureInit(void) {
  if (cfg.calValid) for (int i = 0; i < 3; i++) grav[i] = cfg.ref[i];
}

static float norm3(const float *v) { return sqrtf(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]); }
static float dot3(const float *a, const float *b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }

bool postureCalibrate(bool forward) {
  float n = norm3(grav);
  if (n < 0.7f || n > 1.3f) return false;  // moving
  float g[3] = {grav[0] / n, grav[1] / n, grav[2] / n};
  if (!forward) {
    memcpy(cfg.ref, g, sizeof(g));
    cfg.calValid = 1;
    // an old forward sample stays usable only if it is still clearly away from the new neutral
    if (cfg.fwdValid && acosf(fminf(1.0f, dot3(cfg.ref, cfg.fwd))) * RAD2DEG < 8.0f) cfg.fwdValid = 0;
  } else {
    if (!cfg.calValid) return false;
    if (acosf(fminf(1.0f, dot3(cfg.ref, g))) * RAD2DEG < 8.0f) return false;  // lean further
    memcpy(cfg.fwd, g, sizeof(g));
    cfg.fwdValid = 1;
  }
  return true;
}

void postureClearCal(void) { cfg.calValid = 0; cfg.fwdValid = 0; }

void postureAck(void) {
  if (level == ST_SLOUCH && !dismissed) {
    dismissed = true;
    stats.acks++;
    vibrate(0, 0, 0);
    emitEvent(EV_ACK, live.alerts, (millis() - episodeStartMs) / 1000, peakDeg, 0xFFFF);
  }
}

void postureSnooze(uint16_t minutes) {
  snoozeUntilMs = minutes ? millis() + minutes * 60000UL : 0;
  if (minutes) vibrate(0, 0, 0);
  emitEvent(EV_SNOOZE, minutes > 255 ? 255 : minutes, 0, 0, 0xFFFF);
}

void postureBuzzPattern(void) { vibrate(V(K_ON), V(K_PULSES), V(K_PWR), V(K_OFF)); }

PostureLive postureLive(void) { return live; }

PostureStats postureStats(void) { return stats; }
void postureStatsReset(void) {
  uint8_t b = stats.batStart;
  memset(&stats, 0, sizeof(stats));
  stats.batStart = batteryPct != 255 ? batteryPct : b;
}

void postureBattery(uint8_t pct, bool charging) {
  if (pct == 255) return;
  if (stats.batStart == 255) stats.batStart = pct;
  if (!lowBat && !charging && pct <= LOW_BAT_PCT) {
    lowBat = true;
    emitEvent(EV_LOWBAT, pct, 0, 0, 0xFFFF);
  } else if (lowBat && (charging || pct >= LOW_BAT_PCT + 10)) {
    lowBat = false;
  }
}

// ---------------------------------------------------------------------------
static void computeAngles(const float *g, float &pitch, float &roll, float &tilt) {
  const float *n = cfg.ref;
  float c = fminf(1.0f, fmaxf(-1.0f, dot3(g, n)));
  tilt = acosf(c) * RAD2DEG;
  if (!cfg.fwdValid) { pitch = tilt; roll = 0; return; }
  // forward axis f = component of the forward sample orthogonal to neutral; side axis s = n × f
  float d = dot3(cfg.fwd, n);
  float f[3] = {cfg.fwd[0] - d * n[0], cfg.fwd[1] - d * n[1], cfg.fwd[2] - d * n[2]};
  float fn = norm3(f);
  if (fn < 1e-3f) { pitch = tilt; roll = 0; return; }
  for (int i = 0; i < 3; i++) f[i] /= fn;
  float s[3] = {n[1] * f[2] - n[2] * f[1], n[2] * f[0] - n[0] * f[2], n[0] * f[1] - n[1] * f[0]};
  pitch = atan2f(dot3(g, f), c) * RAD2DEG;
  roll = atan2f(dot3(g, s), c) * RAD2DEG;
}

static void endEpisode(void) {
  if (episodeStartMs == 0) return;
  uint16_t dur = (millis() - episodeStartMs) / 1000;
  uint16_t reaction = live.alerts ? (millis() - firstAlertMs) / 1000 : 0xFFFF;
  emitEvent(EV_END, live.alerts, dur, peakDeg, reaction);
  episodeStartMs = 0;
  live.alerts = 0;
  dismissed = false;
  heldS = 0;
  peakDeg = 0;
}

void postureImuLost(void) {
  vibrate(0, 0, 0);
  if (level == ST_SLOUCH) endEpisode();
  level = ST_GOOD;
}

static void sendPosturePacket(void) {
  // Posture packet (14 B): 0 type 0x81 | 1-2 seq | 3-4 pitch 0.1° | 5-6 roll 0.1° | 7-8 tilt 0.1° |
  // 9 state | 10 grace left s (255 none) | 11 battery % | 12 flags | 13 alerts this episode
  uint8_t p[14];
  p[0] = 0x81;
  put16(p + 1, (int16_t)(postureSeq++));
  put16(p + 3, deci(live.pitch));
  put16(p + 5, deci(live.roll));
  put16(p + 7, deci(live.tilt));
  p[9] = live.state;
  p[10] = live.graceLeft;
  p[11] = batteryPct;
  p[12] = (batteryCharging ? 0x01 : 0) | (vibeBusy() ? 0x02 : 0) | (imuFault ? 0x04 : 0) |
          (live.snoozed ? 0x08 : 0) | (V(K_EN) ? 0x10 : 0) | (cfg.fwdValid ? 0x20 : 0) |
          (timeSynced ? 0x40 : 0) | (lowBat ? 0x80 : 0);
  p[13] = live.alerts;
  txSend(p, sizeof(p));
}

void postureStep(const Sample &s, float dt) {
  // 1. smoothed gravity (low-pass; τ filters pendant swing ≈ 0.7–1 Hz)
  float k = dt / (V(K_TAU) / 1000.0f + dt);
  grav[0] += k * (s.ax - grav[0]);
  grav[1] += k * (s.ay - grav[1]);
  grav[2] += k * (s.az - grav[2]);

  // 2. motion gate (walking, bending, swinging): pause, don't count
  float gyro = sqrtf(s.gx * s.gx + s.gy * s.gy + s.gz * s.gz);
  uint32_t now = millis();
  // the pendant's own motor shakes the IMU: ignore the gyro while it runs (+200 ms ring-down)
  static uint32_t motorQuietAt = 0;
  if (vibeBusy()) motorQuietAt = now + 200;
  bool motorShake = (int32_t)(motorQuietAt - now) > 0;
  if (gyro > V(K_MOTION) && !motorShake) lastMotionMs = now ? now : 1;
  bool moving = lastMotionMs && (now - lastMotionMs) < (uint32_t)V(K_STILL) * 1000UL + 300;

  live.snoozed = snoozeUntilMs && (int32_t)(snoozeUntilMs - now) > 0;
  if (!live.snoozed) snoozeUntilMs = 0;

  if (!cfg.calValid) {
    live.state = ST_NOCAL;
    live.graceLeft = 255;
    live.pitch = live.roll = live.tilt = 0;
  } else {
    float n = norm3(grav);
    if (n > 0.01f) {
      float g[3] = {grav[0] / n, grav[1] / n, grav[2] / n};
      computeAngles(g, live.pitch, live.roll, live.tilt);
    }
    float fwdA = live.pitch;
    float sideA = fabsf(live.roll);
    bool sideOn = V(K_SIDE) > 0 && cfg.fwdValid;
    float h = V(K_HYST);

    // 3. level with hysteresis
    bool slouchIn = fwdA > V(K_SLOUCH) || (sideOn && sideA > V(K_SIDE));
    bool slouchStay = fwdA > V(K_SLOUCH) - h || (sideOn && sideA > V(K_SIDE) - h);
    bool warnIn = fwdA > V(K_WARN);
    bool warnStay = fwdA > V(K_WARN) - h;
    uint8_t newLevel;
    if (level == ST_SLOUCH ? slouchStay : slouchIn) newLevel = ST_SLOUCH;
    else if (level >= ST_WARN ? warnStay : warnIn) newLevel = ST_WARN;
    else newLevel = ST_GOOD;

    if (newLevel == ST_SLOUCH && level != ST_SLOUCH) {  // episode starts
      episodeStartMs = now ? now : 1;
      stats.episodes++;
      heldS = 0;
      nextAlertAt = V(K_GRACE);
      live.alerts = 0;
      dismissed = false;
      peakDeg = 0;
    } else if (newLevel != ST_SLOUCH && level == ST_SLOUCH) {
      endEpisode();  // corrected (automatic dismissal)
    }
    level = newLevel;
    live.state = moving ? (uint8_t)ST_MOVING : level;

    // 4. grace timer + buzz
    live.graceLeft = 255;
    if (level == ST_SLOUCH) {
      float a = fmaxf(fwdA, sideOn ? sideA : 0);
      if (a > peakDeg) peakDeg = a;
      if (!moving) heldS += dt;
      bool canAlert = V(K_EN) && !live.snoozed && !dismissed && live.alerts < V(K_MAXREP) &&
                      (live.alerts == 0 || V(K_REPEAT) > 0);
      if (canAlert) {
        float left = nextAlertAt - heldS;
        live.graceLeft = left <= 0 ? 0 : (left > 254 ? 254 : (uint8_t)ceilf(left));
        if (heldS >= nextAlertAt && !moving) {
          live.alerts++;
          stats.alerts++;
          if (live.alerts == 1) firstAlertMs = now;
          nextAlertAt = heldS + V(K_REPEAT);
          postureBuzzPattern();
          emitEvent(EV_ALERT, live.alerts, (now - episodeStartMs) / 1000, peakDeg, 0xFFFF);
        }
      }
    }
  }

  if (live.state < 5) stats.stateS[live.state] += dt;
  postureTick(dt);
}

// 5. posture packets to the phone
void postureTick(float dt) {
  if (V(K_RATE) > 0 && bleConnected()) {
    sinceTx += dt;
    if (sinceTx >= 1.0f / V(K_RATE)) {
      sinceTx = 0;
      sendPosturePacket();
    }
  }
}
