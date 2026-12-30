#include "pendant_board.h"
#include "sensor.h"
#include "battery.h"
#include "vibe.h"
#include "posture.h"
#include "comm.h"
#include <math.h>
#include <string.h>

volatile uint8_t outputHz = 25;
volatile bool streamEnabled = true;
volatile bool imuFault = false;

#define READ_PERIOD_MS 20          // 50 Hz reads
#define BATTERY_PERIOD_MS 10000
#define IMU_FAIL_READS 25          // 0.5 s of failed reads = fault (reported in flags, motor stopped)
#define IMU_RETRY_MS 5000          // try to bring a faulted IMU back

// Raw packet v1 (16 B): 0-1 seq | 2-7 ax,ay,az mg | 8-13 gx,gy,gz 0.1 dps | 14 battery | 15 flags
static int16_t clamp16(float v) {
  if (v > 32767.0f) return 32767;
  if (v < -32768.0f) return -32768;
  return (int16_t)lroundf(v);
}

static void put16(uint8_t *p, int16_t v) {
  p[0] = (uint8_t)(v & 0xFF);
  p[1] = (uint8_t)((uint16_t)v >> 8);
}

static void sendRawPacket(const Sample &s) {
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
  txSend(p, sizeof(p));
}

static void setFault(bool fault) {
  if (fault && !imuFault) postureImuLost();
  imuFault = fault;
}

void sensor_task(void *pvParam) {
  (void)pvParam;
  setFault(!boardImuInit());
  postureInit();
  batteryUpdate();
  postureBattery(batteryPct, batteryCharging);

  uint16_t seq = 0;
  float acc[6] = {0};
  uint8_t n = 0;
  uint16_t failed = 0;
  uint32_t lastBattery = millis(), lastRetry = millis();
  uint8_t lastBatteryPct = 255;
  TickType_t lastWake = xTaskGetTickCount();

  while (1) {
    float a[3], g[3];
    if (boardImuRead(a, g)) {
      for (int i = 0; i < 3; i++) { acc[i] += a[i]; acc[3 + i] += g[i]; }
      n++;
      failed = 0;
      if (imuFault) setFault(false);
    } else if (++failed >= IMU_FAIL_READS) {
      failed = IMU_FAIL_READS;
      setFault(true);
      n = 0;
      memset(acc, 0, sizeof(acc));
    }

    uint8_t avg = outputHz >= 50 ? 1 : 2;
    float dt = avg * READ_PERIOD_MS / 1000.0f;
    if (n >= avg) {
      Sample s;
      s.seq = 0;
      s.tMs = millis();
      s.ax = acc[0] / n; s.ay = acc[1] / n; s.az = acc[2] / n;
      s.gx = acc[3] / n; s.gy = acc[4] / n; s.gz = acc[5] / n;
      memset(acc, 0, sizeof(acc));
      n = 0;

      postureStep(s, dt);
      // seq counts only samples meant for the phone, so a gap = a real loss (queue full / radio).
      if (streamEnabled && bleConnected()) {
        s.seq = seq++;
        sendRawPacket(s);
      }
    } else if (imuFault) {
      postureTick(READ_PERIOD_MS / 1000.0f);  // keep posture packets (flag bit2) flowing so the app sees the fault
      if (millis() - lastRetry >= IMU_RETRY_MS) {
        lastRetry = millis();
        if (boardImuInit()) failed = 0;
      }
    }

    if (millis() - lastBattery >= BATTERY_PERIOD_MS) {
      lastBattery = millis();
      batteryUpdate();
      postureBattery(batteryPct, batteryCharging);
      if (batteryPct != lastBatteryPct && batteryPct != 255) {
        lastBatteryPct = batteryPct;
        boardBatteryNotify(batteryPct);
      }
    }

    watchdogFeed();
    vTaskDelayUntil(&lastWake, pdMS_TO_TICKS(READ_PERIOD_MS));
  }
}
