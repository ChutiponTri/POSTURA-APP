#ifndef _MAIN_H_
#define _MAIN_H_

#include <Arduino.h>
#include <Wire.h>
#include <LSM6DS3.h>
#include <bluefruit.h>
#include <Adafruit_LittleFS.h>
#include <InternalFileSystem.h>

#ifndef FW_VERSION
#define FW_VERSION "0.0.0-dev"
#endif
#ifndef NAME_PREFIX
#define NAME_PREFIX "SmartHealth-XIAO"
#endif
#ifndef VIB_PIN_DEFAULT
#define VIB_PIN_DEFAULT 7
#endif

// Global Variable
extern BLEDfu  bledfu;  // OTA DFU service
extern BLEDis  bledis;  // device information
extern BLEUart bleuart; // uart over ble
extern BLEBas  blebas;  // battery
extern LSM6DS3 imu;
extern char deviceName[32];

// Function Declaration
void startAdv(void);
void connect_callback(uint16_t conn_handle);
void disconnect_callback(uint16_t conn_handle, uint8_t reason);
bool bleConnected(void);
void watchdogFeed(void);

#endif
