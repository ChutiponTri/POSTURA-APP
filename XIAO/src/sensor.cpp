#include "main.h"
#include "sensor.h"
#include "config.h"
#include "battery.h"
#include "vibe.h"
#include "posture.h"
#include "comm.h"
#include <math.h>

volatile uint8_t outputHz = 25;
volatile bool streamEnabled = true;
volatile bool imuFault = false;

#define READ_PERIOD_MS 20          // 50 Hz reads; IMU ODR 52 Hz
#define BATTERY_PERIOD_MS 10000
#define OUTX_L_G 0x22              // gyro X,Y,Z then accel X,Y,Z (12 bytes, little-endian)

static void imuInit(void) {
  imu.settings.accelRange = 4;        // ±4 g → 0.122 mg/LSB (was ±16 g)
  imu.settings.accelSampleRate = 52;
  imu.settings.accelBandWidth = 50;
  imu.settings.gyroRange = 245;       // ±245 dps → 8.75 mdps/LSB (was ±2000)
  imu.settings.gyroSampleRate = 52;
  imu.settings.tempEnabled = 0;
  imuFault = imu.begin() != 0;
  if (imuFault) Serial.println("IMU init failed");
}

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

// Function to Run Sensor Task
void sensor_task(void* pvParam) {
  (void)pvParam;
  imuInit();
  postureInit();
  batteryUpdate();

  uint16_t seq = 0;
  int32_t acc[6] = {0};
  uint8_t n = 0;
  uint32_t lastBattery = millis();
  uint8_t lastBatteryPct = 255;
  TickType_t lastWake = xTaskGetTickCount();

  while (1) {
    uint8_t raw[12];
    if (imu.readRegisterRegion(raw, OUTX_L_G, 12) == 0) {
      for (int i = 0; i < 6; i++) acc[i] += (int16_t)(raw[2 * i] | (raw[2 * i + 1] << 8));
      n++;
    }

    uint8_t avg = outputHz >= 50 ? 1 : 2;
    if (n >= avg) {
      Sample s;
      s.seq = 0;
      s.tMs = millis();
      s.gx = imu.calcGyro(acc[0] / n);
      s.gy = imu.calcGyro(acc[1] / n);
      s.gz = imu.calcGyro(acc[2] / n);
      s.ax = imu.calcAccel(acc[3] / n);
      s.ay = imu.calcAccel(acc[4] / n);
      s.az = imu.calcAccel(acc[5] / n);
      memset(acc, 0, sizeof(acc));
      n = 0;

      postureStep(s, avg * READ_PERIOD_MS / 1000.0f);
      // seq counts only samples meant for the phone, so a gap = a real loss (queue full / radio).
      if (streamEnabled && bleConnected()) {
        s.seq = seq++;
        sendRawPacket(s);
      }
    }

    if (millis() - lastBattery >= BATTERY_PERIOD_MS) {
      lastBattery = millis();
      batteryUpdate();
      if (batteryPct != lastBatteryPct && batteryPct != 255) {
        lastBatteryPct = batteryPct;
        blebas.notify(batteryPct);
      }
    }

    watchdogFeed();
    vTaskDelayUntil(&lastWake, pdMS_TO_TICKS(READ_PERIOD_MS));
  }
}
