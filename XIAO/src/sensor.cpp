#include "main.h"
#include "sensor.h"

xQueueHandle queue;
float ax, ay, az, gx, gy, gz;

// Function to Initialize Sensor Task
void sensor_init(void) {
  imu.begin();
}

// Function to Run Sensor Task
void sensor_task(void* pvParam) {
  sensor_init();
  TickType_t xLastWaketime;
  const TickType_t xFrequency = 100;
  xLastWaketime = xTaskGetTickCount();
  while (1) {
    // Read sensor data and store it in the buffer
    ax = imu.readFloatAccelX();
    ay = imu.readFloatAccelY();
    az = imu.readFloatAccelZ();
    gx = imu.readFloatGyroX();
    gy = imu.readFloatGyroY();
    gz = imu.readFloatGyroZ();

    // Send current time to the queue
    uint16_t ulvar = millis();
    xQueueSend(queue, (void*)&ulvar, 0);

    // Delay until the next execution
    vTaskDelayUntil(&xLastWaketime, xFrequency);
  }
}