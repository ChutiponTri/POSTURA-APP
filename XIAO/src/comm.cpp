#include "main.h"
#include "comm.h"
#include "sensor.h"
#include "config.h"
#include "battery.h"
#include "vibe.h"
#include <stdarg.h>

// ---------------------------------------------------------------------------
// Pendant -> phone: binary v1, one 16-byte notification per sample (docs/BLE_PROTOCOL.md)
//   0-1 seq u16 | 2-7 ax,ay,az i16 mg | 8-13 gx,gy,gz i16 0.1 dps | 14 battery % (255 unknown)
//   15 flags: bit0 charging, bit1 motor running (IMU may be disturbed), bit2 IMU fault,
//             bit7 = 1 (format marker; ASCII replies never have bit7 set)
// ---------------------------------------------------------------------------
static int16_t clamp16(float v) {
  if (v > 32767.0f) return 32767;
  if (v < -32768.0f) return -32768;
  return (int16_t)lroundf(v);
}

static void put16(uint8_t *p, int16_t v) {
  p[0] = (uint8_t)(v & 0xFF);
  p[1] = (uint8_t)((uint16_t)v >> 8);
}

void comm_task(void* pvParam) {
  (void)pvParam;
  while (1) {
    Sample s;
    xQueueReceive(sampleQueue, &s, portMAX_DELAY);

    if (bleConnected() && bleuart.notifyEnabled()) {
      uint8_t p[16];
      put16(p + 0, (int16_t)s.seq);
      put16(p + 2, clamp16(s.ax * 1000.0f));
      put16(p + 4, clamp16(s.ay * 1000.0f));
      put16(p + 6, clamp16(s.az * 1000.0f));
      put16(p + 8, clamp16(s.gx * 10.0f));
      put16(p + 10, clamp16(s.gy * 10.0f));
      put16(p + 12, clamp16(s.gz * 10.0f));
      p[14] = batteryPct;
      p[15] = 0x80 | (batteryCharging ? 0x01 : 0) | (vibeBusy() ? 0x02 : 0) | (imuFault ? 0x04 : 0);
      bleuart.write(p, sizeof(p));
    }

#ifdef DEBUG_SERIAL
    if (Serial) {
      Serial.printf("{\"seq\":%u,\"ax\":%.3f,\"ay\":%.3f,\"az\":%.3f,\"gx\":%.1f,\"gy\":%.1f,\"gz\":%.1f}\n",
                    s.seq, s.ax, s.ay, s.az, s.gx, s.gy, s.gz);
    }
#endif
  }
}

// ---------------------------------------------------------------------------
// Phone -> pendant: ASCII commands, one per line ("\n" or "\r"), case-insensitive.
// Replies are ASCII lines on TX: "OK ...", "ERR ...", or "<CMD> ..." for queries.
// ---------------------------------------------------------------------------
#define CMD_MAX 48
typedef struct { char text[CMD_MAX]; } Cmd;
static QueueHandle_t cmdQueue;
typedef struct { char b[CMD_MAX]; uint8_t n; } LineBuf;
static LineBuf lines[2];  // one per source, so BLE and USB serial never mix

void reply(const char *fmt, ...) {
  char buf[96];
  va_list ap;
  va_start(ap, fmt);
  int n = vsnprintf(buf, sizeof(buf) - 1, fmt, ap);
  va_end(ap);
  if (n < 0) return;
  if (n > (int)sizeof(buf) - 2) n = sizeof(buf) - 2;
  buf[n++] = '\n';
  buf[n] = 0;
  if (bleConnected() && bleuart.notifyEnabled()) bleuart.write((const uint8_t *)buf, n);
  Serial.print(buf);  // dropped when no USB host is listening
}

static void pushLine(LineBuf &l) {
  if (l.n == 0) return;
  Cmd cmd;
  memcpy(cmd.text, l.b, l.n);
  cmd.text[l.n] = 0;
  l.n = 0;
  if (cmdQueue) xQueueSend(cmdQueue, &cmd, 0);
}

// Called from the BLE RX callback and loop() (serial). Splits lines and queues them.
// endOfMessage: a BLE write is one whole command even without "\n" (serial keeps buffering).
void commandFeed(CmdSource src, const char *data, size_t len, bool endOfMessage) {
  LineBuf &l = lines[src == CMD_SRC_BLE ? 0 : 1];
  for (size_t i = 0; i < len; i++) {
    char c = data[i];
    if (c == '\n' || c == '\r') pushLine(l);
    else if (l.n < CMD_MAX - 1) l.b[l.n++] = c;
  }
  if (endOfMessage) pushLine(l);
}

void comm_init(void) { cmdQueue = xQueueCreate(8, sizeof(Cmd)); }

static void pinName(int8_t pin, char *out, size_t n) {
  if (pin < 0) snprintf(out, n, "NONE");
  else snprintf(out, n, "D%d", pin);
}

static void cmdInfo(void) {
  char vp[8];
  pinName(cfg.vibPin, vp, sizeof(vp));
  reply("INFO fw=%s hw=xiao-sense name=%s rate=%u stream=%d vibpin=%s imu=%s", FW_VERSION, deviceName,
        outputHz, streamEnabled ? 1 : 0, vp, imuFault ? "FAIL" : "ok");
}

static void execute(char *line) {
  for (char *p = line; *p; p++) *p = toupper(*p);
  char *argv[5] = {0};
  int argc = 0;
  for (char *tok = strtok(line, " ,\t"); tok && argc < 5; tok = strtok(NULL, " ,\t")) argv[argc++] = tok;
  if (argc == 0) return;
  const char *c = argv[0];

  if (!strcmp(c, "INFO?") || !strcmp(c, "INFO")) {
    cmdInfo();
  } else if (!strcmp(c, "BAT?") || !strcmp(c, "BAT")) {
    batteryUpdate();
    reply("BAT mv=%u pct=%d chg=%d", batteryMv, batteryPct == 255 ? -1 : batteryPct, batteryCharging ? 1 : 0);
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
    int duty = argc > 3 ? atoi(argv[3]) : cfg.vibDuty;
    ms = constrain(ms, 0, 2000);
    rep = constrain(rep, 1, 5);
    duty = constrain(duty, 10, 100);
    if (!vibrate(ms, rep, duty)) { reply("ERR VIB no motor pin (use VIBPIN <0-10>)"); return; }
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
  } else if (!strcmp(c, "VIBDUTY")) {
    if (argc < 2) { reply("VIBDUTY %u", cfg.vibDuty); return; }
    cfg.vibDuty = constrain(atoi(argv[1]), 10, 100);
    configSave();
    reply("OK VIBDUTY %u", cfg.vibDuty);
  } else if (!strcmp(c, "VIBSCAN")) {
    reply("OK VIBSCAN D0..D10, 0.4 s each - note the pin that buzzes");
    vibeScan();
    reply("OK VIBSCAN done");
  } else if (!strcmp(c, "CAL")) {
    if (!sensorCalibrate()) { reply("ERR CAL hold still"); return; }
    configSave();
    reply("OK CAL %.3f %.3f %.3f", cfg.ref[0], cfg.ref[1], cfg.ref[2]);
  } else if (!strcmp(c, "ALERT?") || (!strcmp(c, "ALERT") && argc < 2)) {
    static const char *modes[] = {"OFF", "OFFLINE", "ALWAYS"};
    reply("ALERT %s deg=%u sec=%u cal=%d angle=%.1f", modes[cfg.alertMode % 3], cfg.alertDeg, cfg.alertSec,
          cfg.calValid, sensorAngleFromRef());
  } else if (!strcmp(c, "ALERT")) {
    // ALERT OFF | ALERT <deg> <sec> [ALWAYS]   (default: only while no phone is connected)
    if (!strcmp(argv[1], "OFF")) {
      cfg.alertMode = 0;
    } else {
      if (argc < 3) { reply("ERR ALERT <deg> <sec> [ALWAYS] | OFF"); return; }
      cfg.alertDeg = constrain(atoi(argv[1]), 5, 90);
      cfg.alertSec = constrain(atoi(argv[2]), 1, 600);
      cfg.alertMode = (argc > 3 && !strcmp(argv[3], "ALWAYS")) ? 2 : 1;
    }
    configSave();
    if (cfg.alertMode && !cfg.calValid) reply("OK ALERT (send CAL first)");
    else reply("OK ALERT");
  } else {
    reply("ERR unknown %s (INFO? BAT? STREAM RATE VIB VIBPIN VIBDUTY VIBSCAN CAL ALERT)", c);
  }
}

void command_task(void *pvParam) {
  (void)pvParam;
  while (1) {
    Cmd cmd;
    xQueueReceive(cmdQueue, &cmd, portMAX_DELAY);
    execute(cmd.text);
  }
}
