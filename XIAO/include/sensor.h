#ifndef _SENSOR_H_
#define _SENSOR_H_

#include <Arduino.h>

// One averaged IMU reading, passed by value through the queue (no shared globals).
typedef struct {
  uint16_t seq;
  uint32_t tMs;
  float ax, ay, az;  // g
  float gx, gy, gz;  // deg/s
} Sample;

// Global Variable
extern QueueHandle_t sampleQueue;
extern volatile uint8_t outputHz;    // 25 or 50
extern volatile bool streamEnabled;  // STREAM 0|1
extern volatile bool imuFault;       // begin() failed / WHO_AM_I wrong

// Function Declaration
void sensor_task(void *pvParam);
// Posture alert (pendant-side, see FIRMWARE_PLAN F3): latest smoothed angle from the CAL reference.
float sensorAngleFromRef(void);
bool sensorCalibrate(void);  // stores current smoothed gravity as reference

#endif
