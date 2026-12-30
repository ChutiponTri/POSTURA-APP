// XIAO nRF52840 Sense: pendant_core hooks (pendant_board.h).
#include "main.h"
#include "battery.h"

using namespace Adafruit_LittleFS_Namespace;

const char *boardHw(void) { return "xiao-sense"; }

// --- BLE / serial ----------------------------------------------------------
bool boardBleReady(void) { return bleConnected() && bleuart.notifyEnabled(); }
void boardBleWrite(const uint8_t *data, size_t len) { bleuart.write(data, len); }  // Bluefruit splits by MTU
void boardSerialWrite(const char *data, size_t len) { Serial.write(data, len); }

// --- IMU: on-board LSM6DS3TR-C (Wire1, 0x6A) -------------------------------
#define OUTX_L_G 0x22  // gyro X,Y,Z then accel X,Y,Z (12 bytes, little-endian)

bool boardImuInit(void) {
  imu.settings.accelRange = 4;        // ±4 g → 0.122 mg/LSB (was ±16 g)
  imu.settings.accelSampleRate = 52;
  imu.settings.accelBandWidth = 50;
  imu.settings.gyroRange = 245;       // ±245 dps → 8.75 mdps/LSB (was ±2000)
  imu.settings.gyroSampleRate = 52;
  imu.settings.tempEnabled = 0;
  bool ok = imu.begin() == 0;
  if (!ok) Serial.println("IMU init failed");
  return ok;
}

bool boardImuRead(float acc[3], float gyro[3]) {
  uint8_t raw[12];
  if (imu.readRegisterRegion(raw, OUTX_L_G, 12) != 0) return false;
  int16_t v[6];
  for (int i = 0; i < 6; i++) v[i] = (int16_t)(raw[2 * i] | (raw[2 * i + 1] << 8));
  for (int i = 0; i < 3; i++) {
    gyro[i] = imu.calcGyro(v[i]);
    acc[i] = imu.calcAccel(v[3 + i]);
  }
  return true;
}

// --- Battery ---------------------------------------------------------------
// VBAT -> 1M/510k divider -> P0.31 (PIN_VBAT), divider enabled by P0.14 (VBAT_ENABLE) LOW.
// Seeed: keep P0.14 LOW, otherwise P0.31 can see the full battery voltage. BQ25100 ~CHG on P0.17 (D23): LOW = charging.
#define PIN_CHG 23

void batteryInit(void) {
  pinMode(VBAT_ENABLE, OUTPUT);
  digitalWrite(VBAT_ENABLE, LOW);
  pinMode(PIN_CHG, INPUT_PULLUP);
  analogReadResolution(12);  // default reference 3.6 V
}

void boardBatteryRead(uint16_t *mv, bool *charging) {
  uint32_t sum = 0;
  for (int i = 0; i < 16; i++) sum += analogRead(PIN_VBAT);
  float adcMv = (sum / 16.0f) * 3600.0f / 4095.0f;
  *mv = (uint16_t)(adcMv * 1510.0f / 510.0f);
  *charging = digitalRead(PIN_CHG) == LOW;
}

void boardBatteryNotify(uint8_t pct) { blebas.notify(pct); }

// --- Settings in internal flash (LittleFS) -----------------------------------
#define CONFIG_PATH "/postura.cfg"

bool boardStoreLoad(void *buf, size_t len) {
  InternalFS.begin();
  File f(InternalFS);
  if (!f.open(CONFIG_PATH, FILE_O_READ)) return false;
  bool ok = f.read(buf, len) == (int)len;
  f.close();
  return ok;
}

bool boardStoreSave(const void *buf, size_t len) {
  InternalFS.remove(CONFIG_PATH);
  File f(InternalFS);
  if (!f.open(CONFIG_PATH, FILE_O_WRITE)) return false;
  bool ok = f.write((const uint8_t *)buf, len) == len;
  f.close();
  return ok;
}

// --- Header pins: Arduino pin numbers 0..10 are D0..D10 on this variant -------
void boardPinOn(int8_t d) { pinMode(d, OUTPUT); digitalWrite(d, HIGH); }
void boardPinOff(int8_t d) { pinMode(d, OUTPUT); digitalWrite(d, LOW); }
void boardPinRelease(int8_t d) { digitalWrite(d, LOW); pinMode(d, INPUT); }
bool boardPinScannable(int8_t d) { return d >= 0 && d <= 10; }  // IMU/battery/LEDs are on internal pins

bool boardCommand(int argc, char **argv) { (void)argc; (void)argv; return false; }  // none on this board
