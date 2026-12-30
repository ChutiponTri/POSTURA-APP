#ifndef _PENDANT_BOARD_H_
#define _PENDANT_BOARD_H_

// Hooks every board port implements (XIAO/src/board.cpp, ESP32/src/board.cpp).
// The shared core (posture engine, CFG/commands, motor patterns, sensor loop) only talks to hardware through these.
// Each board also provides "pendant_port.h" (FreeRTOS includes, millis(), PORT_ENTER/EXIT_CRITICAL, build defaults).

#include "pendant_port.h"
#include <stddef.h>
#include <stdint.h>

extern char deviceName[32];
const char *boardHw(void);                                // INFO hw=..., e.g. "xiao-sense"

// BLE (Nordic UART Service)
bool bleConnected(void);
bool boardBleReady(void);                                 // connected and TX notifications enabled
void boardBleWrite(const uint8_t *data, size_t len);      // notify (split by MTU if needed)
void boardSerialWrite(const char *data, size_t len);      // USB serial, must not block without a host

// IMU: g and deg/s in the sensor's own axes (calibration makes the mounting irrelevant)
bool boardImuInit(void);
bool boardImuRead(float acc[3], float gyro[3]);

// Battery: mv = 0 when the board cannot measure it
void boardBatteryRead(uint16_t *mv, bool *charging);
void boardBatteryNotify(uint8_t pct);                     // BAS characteristic

// Settings storage (one blob)
bool boardStoreLoad(void *buf, size_t len);
bool boardStoreSave(const void *buf, size_t len);

// Header pins by XIAO name D0..D10 (motor)
void boardPinOn(int8_t d);                                // output HIGH
void boardPinOff(int8_t d);                               // output LOW (MOSFET gate off)
void boardPinRelease(int8_t d);                           // LOW, then input
bool boardPinScannable(int8_t d);                         // VIBSCAN may pulse it (not the I2C pins etc.)

void watchdogFeed(void);

// Board-specific commands (tokens upper-cased); return true if handled, e.g. C6 "ADC?" / "BATPIN".
bool boardCommand(int argc, char **argv);

#endif
