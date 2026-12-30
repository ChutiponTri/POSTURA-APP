#ifndef _POSTURE_H_
#define _POSTURE_H_

#include "pendant_port.h"
#include <stdint.h>
#include <stddef.h>
#include "sensor.h"

// Pendant-side posture engine (SRS "edge autonomy", docs/POSTURE_ALERTS.md):
// angle from the calibrated neutral, motion gate, grace timer, vibration, events.

// Tunable parameters, written by the app with "CFG key=value ..." and saved in flash.
enum CfgKey {
  K_EN, K_WARN, K_SLOUCH, K_SIDE, K_HYST, K_GRACE, K_MOTION, K_STILL,
  K_REPEAT, K_MAXREP, K_PULSES, K_ON, K_OFF, K_PWR, K_TAU, K_RATE, K_COUNT
};

typedef struct {
  const char *key;
  uint16_t min, max, def;
  const char *help;
} CfgDef;

extern const CfgDef cfgDefs[K_COUNT];

enum PostureState : uint8_t { ST_NOCAL = 0, ST_GOOD = 1, ST_WARN = 2, ST_SLOUCH = 3, ST_MOVING = 4 };
enum EventKind : uint8_t { EV_ALERT = 1, EV_END = 2, EV_ACK = 3, EV_SNOOZE = 4, EV_LOWBAT = 5 };

#define LOW_BAT_PCT 15  // low-battery event once per discharge (re-armed when charging or ≥ 25 %)

void postureInit(void);
void postureStep(const Sample &s, float dt);   // called by the sensor task for every sample
bool postureCalibrate(bool forward);           // CAL / CAL FWD from the current smoothed gravity
void postureClearCal(void);
void postureAck(void);                         // app dismissed the current episode
void postureSnooze(uint16_t minutes);          // 0 = cancel
void postureSetTime(uint32_t unix);
bool postureTimeSynced(void);
uint32_t postureNow(void);                     // unix seconds if synced, else uptime seconds
void postureBuzzPattern(void);
void postureTick(float dt);                    // posture packets; called by postureStep, or alone while the IMU is down
void postureImuLost(void);
void postureBattery(uint8_t pct, bool charging);  // after each battery reading: low-battery event + flag

// Session counters since power-on (SRS: session = device on → off). STATS? / STATS RESET.
typedef struct {
  float stateS[5];          // seconds in NOCAL, GOOD, WARN, SLOUCH, MOVING
  uint16_t episodes;        // slouch episodes started
  uint16_t alerts;          // buzzes
  uint16_t acks;            // dismissed in the app
  uint8_t batStart;         // battery % at the first reading (255 unknown)
} PostureStats;
PostureStats postureStats(void);
void postureStatsReset(void);                     // IMU stopped answering: stop the motor, end the episode                 // play the configured alert pattern (Settings "Test")

// Live values for STATE? / packets
typedef struct {
  uint8_t state;
  float pitch, roll, tilt;  // degrees from neutral (pitch + = forward, needs CAL FWD; else pitch = tilt)
  uint8_t graceLeft;        // seconds until the next buzz, 255 = none pending
  uint8_t alerts;           // buzzes in the current episode
  bool snoozed;
} PostureLive;
PostureLive postureLive(void);

// Offline event buffer (RAM ring; flash log is F12). LOG? replays, LOG ACK <id> drops up to id.
void postureLogReplay(void);
void postureLogAck(uint16_t id);
uint16_t postureLogCount(void);

#endif
