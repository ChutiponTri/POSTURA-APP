#include "main.h"
#include "battery.h"

// XIAO nRF52840: VBAT -> 1M/510k divider -> P0.31 (PIN_VBAT), divider enabled by P0.14 (VBAT_ENABLE) LOW.
// Seeed: keep P0.14 LOW, otherwise P0.31 can see the full battery voltage.
// BQ25100 ~CHG on P0.17 (D23): LOW = charging.
#define PIN_CHG 23

volatile uint8_t batteryPct = 255;
volatile uint16_t batteryMv = 0;
volatile bool batteryCharging = false;

static const uint16_t curve[][2] = {  // LiPo, mV -> % (rough, resting voltage)
  {4200, 100}, {4100, 90}, {4000, 80}, {3950, 70}, {3900, 60}, {3850, 50},
  {3800, 40}, {3750, 30}, {3700, 20}, {3650, 10}, {3500, 5}, {3300, 0},
};

static uint8_t mvToPct(uint16_t mv) {
  const int n = sizeof(curve) / sizeof(curve[0]);
  if (mv >= curve[0][0]) return 100;
  for (int i = 1; i < n; i++) {
    if (mv >= curve[i][0]) {
      uint16_t hiMv = curve[i - 1][0], loMv = curve[i][0];
      uint8_t hiP = curve[i - 1][1], loP = curve[i][1];
      return loP + (uint32_t)(mv - loMv) * (hiP - loP) / (hiMv - loMv);
    }
  }
  return 0;
}

void batteryInit(void) {
  pinMode(VBAT_ENABLE, OUTPUT);
  digitalWrite(VBAT_ENABLE, LOW);
  pinMode(PIN_CHG, INPUT_PULLUP);
  analogReadResolution(12);  // default reference 3.6 V
}

void batteryUpdate(void) {
  uint32_t sum = 0;
  for (int i = 0; i < 16; i++) sum += analogRead(PIN_VBAT);
  float adcMv = (sum / 16.0f) * 3600.0f / 4095.0f;
  uint16_t mv = (uint16_t)(adcMv * 1510.0f / 510.0f);
  batteryMv = mv;
  batteryCharging = digitalRead(PIN_CHG) == LOW;
  // < 2.5 V = no battery / bad contact; report unknown instead of 0 %.
  batteryPct = mv < 2500 ? 255 : mvToPct(mv);
}
