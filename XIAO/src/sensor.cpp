#include "main.h"
#include "sensor.h"
#include "config.h"
#include "battery.h"
#include "vibe.h"
#include <math.h>

QueueHandle_t sampleQueue;
volatile uint8_t outputHz = 25;
volatile bool streamEnabled = true;
volatile bool imuFault = false;

#define READ_PERIOD_MS 20          // 50 Hz reads; IMU ODR 52 Hz
#define BATTERY_PERIOD_MS 10000
#define OUTX_L_G 0x22              // gyro X,Y,Z then accel X,Y,Z (12 bytes, little-endian)

// Smoothed gravity for the pendant-side alert (τ ≈ 0.5 s → ignores most pendant swing)
static float grav[3] = {0, 0, 1};
static volatile float angleFromRef = 0;

float sensorAngleFromRef(void) { return angleFromRef; }

bool sensorCalibrate(void) {
  float n = sqrtf(grav[0] * grav[0] + grav[1] * grav[1] + grav[2] * grav[2]);
  if (n < 0.5f || n > 1.5f) return false;  // moving too much
  for (int i = 0; i < 3; i++) cfg.ref[i] = grav[i] / n;
  cfg.calValid = 1;
  return true;
}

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

// Pendant-side posture alert: buzz when tilted > alertDeg from the CAL reference for alertSec,
// counting only while the pendant is still (gyro gate). Phone-driven VIB is the primary path.
static void alertStep(const Sample &s, float dt) {
  static float heldSec = 0, cooldownSec = 0;
  const float k = dt / 0.5f;
  grav[0] += k * (s.ax - grav[0]);
  grav[1] += k * (s.ay - grav[1]);
  grav[2] += k * (s.az - grav[2]);
  if (cooldownSec > 0) cooldownSec -= dt;
  if (!cfg.calValid) { heldSec = 0; return; }

  float n = sqrtf(grav[0] * grav[0] + grav[1] * grav[1] + grav[2] * grav[2]);
  if (n < 0.01f) return;
  float dot = (grav[0] * cfg.ref[0] + grav[1] * cfg.ref[1] + grav[2] * cfg.ref[2]) / n;
  dot = fminf(1.0f, fmaxf(-1.0f, dot));
  float angle = acosf(dot) * 57.29578f;
  angleFromRef = angle;

  bool active = cfg.alertMode == 2 || (cfg.alertMode == 1 && !bleConnected());
  if (!active) { heldSec = 0; return; }

  float gyro = sqrtf(s.gx * s.gx + s.gy * s.gy + s.gz * s.gz);
  if (angle > cfg.alertDeg) {
    if (gyro < 60.0f) heldSec += dt;         // walking/swinging: hold the timer, don't add
  } else if (angle < cfg.alertDeg - 3) {     // 3° hysteresis
    heldSec = 0;
  }
  if (heldSec >= cfg.alertSec && cooldownSec <= 0) {
    vibrate(300, 2, cfg.vibDuty);
    heldSec = 0;
    cooldownSec = 60;
  }
}

// Function to Run Sensor Task
void sensor_task(void* pvParam) {
  (void)pvParam;
  imuInit();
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

      alertStep(s, avg * READ_PERIOD_MS / 1000.0f);
      // seq counts only samples meant for the phone, so a gap = a real loss (queue full / radio).
      if (streamEnabled && bleConnected()) {
        s.seq = seq++;
        xQueueSend(sampleQueue, &s, 0);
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
