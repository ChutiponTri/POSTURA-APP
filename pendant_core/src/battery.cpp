#include "pendant_board.h"
#include "battery.h"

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

void batteryUpdate(void) {
  uint16_t mv = 0;
  bool chg = false;
  boardBatteryRead(&mv, &chg);
  batteryMv = mv;
  batteryCharging = chg;
  // < 2.5 V = no battery / bad contact / not measurable; report unknown instead of 0 %.
  batteryPct = mv < 2500 ? 255 : mvToPct(mv);
}
