#ifndef _BATTERY_H_
#define _BATTERY_H_

#include <Arduino.h>

// Global Variable
extern volatile uint8_t batteryPct;   // 0..100, 255 = unknown
extern volatile uint16_t batteryMv;
extern volatile bool batteryCharging;

// Function Declaration
void batteryInit(void);
void batteryUpdate(void);  // ~1 ms, call every few seconds

#endif
