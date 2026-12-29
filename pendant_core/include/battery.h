#ifndef _BATTERY_H_
#define _BATTERY_H_

#include <stdint.h>

extern volatile uint8_t batteryPct;   // 0..100, 255 = unknown / not measurable
extern volatile uint16_t batteryMv;   // 0 = not measurable
extern volatile bool batteryCharging;

void batteryUpdate(void);  // reads the board, call every few seconds

#endif
