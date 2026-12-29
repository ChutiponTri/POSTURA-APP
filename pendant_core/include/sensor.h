#ifndef _SENSOR_H_
#define _SENSOR_H_

#include "pendant_port.h"
#include <stdint.h>
#include <stddef.h>

// One averaged IMU reading, passed by value through the queue (no shared globals).
typedef struct {
  uint16_t seq;
  uint32_t tMs;
  float ax, ay, az;  // g
  float gx, gy, gz;  // deg/s
} Sample;

// Global Variable
extern volatile uint8_t outputHz;    // 25 or 50 (raw stream)
extern volatile bool streamEnabled;  // STREAM 0|1 (raw v1 packets)
extern volatile bool imuFault;       // begin() failed / WHO_AM_I wrong

// Function Declaration
void sensor_task(void *pvParam);

#endif
