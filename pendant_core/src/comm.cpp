#include "pendant_board.h"
#include "comm.h"
#include "sensor.h"
#include "config.h"
#include "battery.h"
#include "vibe.h"
#include "posture.h"
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <ctype.h>
#include <math.h>

static int clampi(int v, int lo, int hi) { return v < lo ? lo : (v > hi ? hi : v); }

// ---------------------------------------------------------------------------
// Pendant -> phone (NUS TX notifications), docs/BLE_PROTOCOL.md:
//   16 B raw v1 (last byte bit7)  · 14 B posture (byte0 0x81) · 18 B event (byte0 0x82) · ASCII reply lines
// All binary packets go through one queue so only comm_task writes them to BLE.
// ---------------------------------------------------------------------------
typedef struct { uint8_t len; uint8_t d[20]; } TxMsg;
static QueueHandle_t txQueue;

bool txSend(const uint8_t *data, uint8_t len) {
  if (!txQueue || len > sizeof(TxMsg::d) || !bleConnected()) return false;
  TxMsg m;
  m.len = len;
  memcpy(m.d, data, len);
  return xQueueSend(txQueue, &m, 0) == pdTRUE;  // full = drop (seq gap shows it)
}

void comm_task(void* pvParam) {
  (void)pvParam;
  while (1) {
    TxMsg m;
    xQueueReceive(txQueue, &m, portMAX_DELAY);
    if (boardBleReady()) boardBleWrite(m.d, m.len);
  }
}

// ---------------------------------------------------------------------------
// Phone -> pendant: ASCII commands, one per line ("\n"/"\r"), case-insensitive. A line may span several
// BLE writes (MTU 23 → 20 B per write). Without a line ending, 150 ms of silence after a multi-byte
// burst also ends it (apps like nRF Connect, VS Code Serial Monitor "None").
// Replies are ASCII lines on TX: "OK ...", "ERR ...", or "<CMD> ..." for queries.
// ---------------------------------------------------------------------------
#define CMD_MAX 112
typedef struct { char text[CMD_MAX]; } Cmd;
static QueueHandle_t cmdQueue;
typedef struct { char b[CMD_MAX]; uint8_t n; uint32_t lastMs; bool burst; } LineBuf;
static LineBuf lines[2];  // one per source, so BLE and USB serial never mix

void reply(const char *fmt, ...) {
  char buf[160];
  va_list ap;
  va_start(ap, fmt);
  int n = vsnprintf(buf, sizeof(buf) - 1, fmt, ap);
  va_end(ap);
  if (n < 0) return;
  if (n > (int)sizeof(buf) - 2) n = sizeof(buf) - 2;
  buf[n++] = '\n';
  buf[n] = 0;
  if (boardBleReady()) boardBleWrite((const uint8_t *)buf, n);
  boardSerialWrite(buf, n);  // dropped when no USB host is listening
}

static void pushLine(LineBuf &l) {  // caller holds the critical section
  if (l.n == 0) return;
  Cmd cmd;
  memcpy(cmd.text, l.b, l.n);
  cmd.text[l.n] = 0;
  l.n = 0;
  l.burst = false;
  if (cmdQueue) xQueueSend(cmdQueue, &cmd, 0);
}

void commandFeed(CmdSource src, const char *data, size_t len, bool endOfMessage) {
  LineBuf &l = lines[src == CMD_SRC_BLE ? 0 : 1];
  PORT_ENTER_CRITICAL();
  for (size_t i = 0; i < len; i++) {
    char c = data[i];
    if (c == '\n' || c == '\r') pushLine(l);
    else if (l.n < CMD_MAX - 1) l.b[l.n++] = c;
  }
  if (len > 1) l.burst = true;
  l.lastMs = millis();
  if (endOfMessage) pushLine(l);
  PORT_EXIT_CRITICAL();
}

static void idleFlush(void) {
  for (auto &l : lines) {
    PORT_ENTER_CRITICAL();
    if (l.n > 0 && l.burst && millis() - l.lastMs > 150) pushLine(l);
    PORT_EXIT_CRITICAL();
  }
}

void comm_init(void) {
  cmdQueue = xQueueCreate(8, sizeof(Cmd));
  txQueue = xQueueCreate(24, sizeof(TxMsg));
}

// ---------------------------------------------------------------------------
static void pinName(int8_t pin, char *out, size_t n) {
  if (pin < 0) snprintf(out, n, "NONE");
  else snprintf(out, n, "D%d", pin);
}

static void cmdInfo(void) {
  char vp[8];
  pinName(cfg.vibPin, vp, sizeof(vp));
  reply("INFO fw=%s hw=%s name=%s rate=%u stream=%d vibpin=%s imu=%s cal=%d fwd=%d time=%d", FW_VERSION,
        boardHw(), deviceName, outputHz, streamEnabled ? 1 : 0, vp, imuFault ? "FAIL" : "ok", cfg.calValid, cfg.fwdValid,
        postureTimeSynced() ? 1 : 0);
}

// CFG? → a few lines "CFG k=v ..." (each < 100 chars); the app merges all CFG lines, "OK CFG?" ends.
static void cmdCfgDump(void) {
  char buf[100];
  int n = 0;
  for (int i = 0; i < K_COUNT; i++) {
    n += snprintf(buf + n, sizeof(buf) - n, "%s%s=%u", n ? " " : "", cfgDefs[i].key, cfg.v[i]);
    if (n > 60 || i == K_COUNT - 1) {
      reply("CFG %s", buf);
      n = 0;
    }
  }
  reply("OK CFG?");
}

// CFG k=v [k=v ...]: all-or-nothing — a bad key or out-of-range value → ERR and nothing changes.
static void cmdCfgSet(int argc, char **argv) {
  uint16_t nv[K_COUNT];
  memcpy(nv, cfg.v, sizeof(nv));
  for (int a = 1; a < argc; a++) {
    char *eq = strchr(argv[a], '=');
    if (!eq) { reply("ERR CFG %s (want key=value)", argv[a]); return; }
    *eq = 0;
    int k = -1;
    for (int i = 0; i < K_COUNT; i++) if (!strcasecmp(argv[a], cfgDefs[i].key)) k = i;
    if (k < 0) { reply("ERR CFG unknown key %s", argv[a]); return; }
    char *end;
    long v = strtol(eq + 1, &end, 10);
    if (*end || end == eq + 1 || v < cfgDefs[k].min || v > cfgDefs[k].max) {
      reply("ERR CFG %s range %u..%u", cfgDefs[k].key, cfgDefs[k].min, cfgDefs[k].max);
      return;
    }
    nv[k] = (uint16_t)v;
  }
  if (nv[K_WARN] >= nv[K_SLOUCH]) { reply("ERR CFG warn must be < slouch"); return; }
  memcpy(cfg.v, nv, sizeof(nv));
  bool saved = configSave();
  reply("OK CFG%s", saved ? "" : " (not saved)");
}

static const char *stateName(uint8_t s) {
  static const char *names[] = {"NOCAL", "GOOD", "WARN", "SLOUCH", "MOVING"};
  return s < 5 ? names[s] : "?";
}

#define MAXARGS 18
static void execute(char *line) {
  char *argv[MAXARGS] = {0};
  int argc = 0;
  for (char *tok = strtok(line, " ,\t"); tok && argc < MAXARGS; tok = strtok(NULL, " ,\t")) argv[argc++] = tok;
  if (argc == 0) return;
  for (int i = 0; i < argc; i++) for (char *p = argv[i]; *p; p++) *p = (char)toupper((unsigned char)*p);
  const char *c = argv[0];

  if (!strcmp(c, "INFO?") || !strcmp(c, "INFO")) {
    cmdInfo();
  } else if (!strcmp(c, "BAT?") || !strcmp(c, "BAT")) {
    batteryUpdate();
    reply("BAT mv=%u pct=%d chg=%d", batteryMv, batteryPct == 255 ? -1 : batteryPct, batteryCharging ? 1 : 0);
  } else if (!strcmp(c, "STATE?") || !strcmp(c, "STATE")) {
    PostureLive l = postureLive();
    reply("STATE %s pitch=%.1f roll=%.1f tilt=%.1f grace=%d alerts=%u snoozed=%d en=%u", stateName(l.state),
          l.pitch, l.roll, l.tilt, l.graceLeft == 255 ? -1 : l.graceLeft, l.alerts, l.snoozed ? 1 : 0,
          cfg.v[K_EN]);
  } else if (!strcmp(c, "STATS?") || (!strcmp(c, "STATS") && argc < 2)) {
    // score = % of tracked upright time that was GOOD (WARN counts half; moving / not calibrated excluded)
    PostureStats st = postureStats();
    float good = st.stateS[ST_GOOD], warn = st.stateS[ST_WARN], slouch = st.stateS[ST_SLOUCH];
    float tracked = good + warn + slouch;
    int score = tracked >= 1 ? (int)lroundf(100.0f * (good + 0.5f * warn) / tracked) : -1;
    reply("STATS up=%lu good=%lu warn=%lu slouch=%lu moving=%lu nocal=%lu episodes=%u alerts=%u acks=%u score=%d "
          "bat0=%d bat=%d",
          (unsigned long)(millis() / 1000), (unsigned long)good, (unsigned long)warn, (unsigned long)slouch,
          (unsigned long)st.stateS[ST_MOVING], (unsigned long)st.stateS[ST_NOCAL], st.episodes, st.alerts, st.acks,
          score, st.batStart == 255 ? -1 : st.batStart, batteryPct == 255 ? -1 : batteryPct);
  } else if (!strcmp(c, "STATS") && !strcmp(argv[1], "RESET")) {
    postureStatsReset();
    reply("OK STATS RESET");
  } else if (!strcmp(c, "CFG?") || (!strcmp(c, "CFG") && argc < 2)) {
    cmdCfgDump();
  } else if (!strcmp(c, "CFG") && !strcmp(argv[1], "RESET")) {
    for (int i = 0; i < K_COUNT; i++) cfg.v[i] = cfgDefs[i].def;
    configSave();
    reply("OK CFG RESET");
  } else if (!strcmp(c, "CFG") && !strcmp(argv[1], "HELP")) {
    for (int i = 0; i < K_COUNT; i++)
      reply("CFG %s %u..%u def %u: %s", cfgDefs[i].key, cfgDefs[i].min, cfgDefs[i].max, cfgDefs[i].def,
            cfgDefs[i].help);
  } else if (!strcmp(c, "CFG")) {
    cmdCfgSet(argc, argv);
  } else if (!strcmp(c, "CAL?")) {
    reply("CAL cal=%d fwd=%d ref=%.3f,%.3f,%.3f", cfg.calValid, cfg.fwdValid, cfg.ref[0], cfg.ref[1], cfg.ref[2]);
  } else if (!strcmp(c, "CAL")) {
    // CAL = neutral (sit/stand straight) · CAL FWD = lean forward ~20-30° (gives signed pitch + side roll)
    if (argc > 1 && !strcmp(argv[1], "CLEAR")) {
      postureClearCal();
      configSave();
      reply("OK CAL CLEAR");
      return;
    }
    bool fwd = argc > 1 && !strcmp(argv[1], "FWD");
    if (!postureCalibrate(fwd)) {
      reply(fwd ? "ERR CAL FWD (CAL first, hold still, lean further than 8 deg)" : "ERR CAL hold still");
      return;
    }
    configSave();
    reply(fwd ? "OK CAL FWD" : "OK CAL");
  } else if (!strcmp(c, "ACK")) {
    postureAck();
    reply("OK ACK");
  } else if (!strcmp(c, "SNOOZE")) {
    int m = argc > 1 ? atoi(argv[1]) : 30;
    m = clampi(m, 0, 480);
    postureSnooze(m);
    reply("OK SNOOZE %d", m);
  } else if (!strcmp(c, "TIME")) {
    if (argc < 2) { reply("TIME %lu synced=%d", (unsigned long)postureNow(), postureTimeSynced() ? 1 : 0); return; }
    postureSetTime(strtoul(argv[1], NULL, 10));
    reply("OK TIME");
  } else if (!strcmp(c, "LOG?") || (!strcmp(c, "LOG") && argc < 2)) {
    reply("LOG n=%u", postureLogCount());
    postureLogReplay();
    reply("OK LOG");
  } else if (!strcmp(c, "LOG") && !strcmp(argv[1], "ACK") && argc > 2) {
    postureLogAck((uint16_t)atoi(argv[2]));
    reply("OK LOG ACK n=%u", postureLogCount());
  } else if (!strcmp(c, "BUZZ")) {
    if (cfg.vibPin < 0) { reply("ERR BUZZ no motor pin"); return; }
    postureBuzzPattern();
    reply("OK BUZZ");
  } else if (!strcmp(c, "STREAM")) {
    if (argc < 2) { reply("STREAM %d", streamEnabled ? 1 : 0); return; }
    streamEnabled = atoi(argv[1]) != 0;
    reply("OK STREAM %d", streamEnabled ? 1 : 0);
  } else if (!strcmp(c, "RATE")) {
    if (argc < 2) { reply("RATE %u", outputHz); return; }
    int hz = atoi(argv[1]);
    if (hz != 25 && hz != 50) { reply("ERR RATE 25|50"); return; }
    outputHz = hz;
    reply("OK RATE %d", hz);
  } else if (!strcmp(c, "VIB")) {
    // VIB <ms> [repeat] [duty%]   (VIB 0 = stop)
    int ms = argc > 1 ? atoi(argv[1]) : 300;
    int rep = argc > 2 ? atoi(argv[2]) : 1;
    int duty = argc > 3 ? atoi(argv[3]) : cfg.v[K_PWR];
    ms = clampi(ms, 0, 2000);
    rep = clampi(rep, 1, 5);
    duty = clampi(duty, 10, 100);
    if (!vibrate(ms, rep, duty, cfg.v[K_OFF])) { reply("ERR VIB no motor pin (use VIBPIN <0-10>)"); return; }
    reply("OK VIB %d %d %d", ms, rep, duty);
  } else if (!strcmp(c, "VIBPIN?") || (!strcmp(c, "VIBPIN") && argc < 2)) {
    char vp[8];
    pinName(cfg.vibPin, vp, sizeof(vp));
    reply("VIBPIN %s", vp);
  } else if (!strcmp(c, "VIBPIN")) {
    const char *a = argv[1];
    if (a[0] == 'D') a++;
    int pin = !strcmp(argv[1], "NONE") ? -1 : atoi(a);
    if (pin < -1 || pin > 10 || (pin >= 0 && !isdigit((unsigned char)a[0]))) { reply("ERR VIBPIN 0-10|NONE"); return; }
    vibeSetPin(pin);
    cfg.vibPin = pin;
    bool saved = configSave();
    reply("OK VIBPIN %s%s", argv[1], saved ? "" : " (not saved)");
  } else if (!strcmp(c, "VIBSCAN")) {
    reply("OK VIBSCAN D0..D10, 0.4 s each - note the pin that buzzes");
    vibeScan();
    reply("OK VIBSCAN done");
  } else if (boardCommand(argc, argv)) {
    // handled by the board (board.cpp)
  } else {
    reply("ERR unknown %s (INFO? BAT? STATE? STATS? CFG CAL ACK SNOOZE TIME LOG BUZZ STREAM RATE VIB VIBPIN VIBSCAN)", c);
  }
}

void command_task(void *pvParam) {
  (void)pvParam;
  while (1) {
    Cmd cmd;
    if (xQueueReceive(cmdQueue, &cmd, pdMS_TO_TICKS(50)) == pdTRUE) execute(cmd.text);
    idleFlush();
  }
}
