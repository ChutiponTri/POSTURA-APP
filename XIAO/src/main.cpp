#include "main.h"
#include "setup.h"
#include "sensor.h"
#include "comm.h"
#include "config.h"
#include "battery.h"
#include "vibe.h"

// Function to Setup The Sensor
void setup(void) {
  configLoad();
  comm_init();
  batteryInit();
  setup_init();

  // Queue carries whole samples (fixes the old shared-globals race)
  sampleQueue = xQueueCreate(16, sizeof(Sample));

  // Create Task
  xTaskCreate(sensor_task, "SENSOR", 2048, NULL, 2, NULL);
  xTaskCreate(comm_task, "COMM", 2048, NULL, 1, NULL);
  xTaskCreate(command_task, "CMD", 2048, NULL, 1, NULL);
  xTaskCreate(vibe_task, "VIBE", 512, NULL, 2, NULL);
}

// USB serial: same commands as BLE RX (handy with `pio device monitor`).
void loop(void) {
  char buf[64];
  int n = 0;
  while (Serial.available() && n < (int)sizeof(buf)) buf[n++] = (char)Serial.read();
  if (n > 0) commandFeed(CMD_SRC_SERIAL, buf, n, false);
  vTaskDelay(pdMS_TO_TICKS(20));
}

/*
-check what gyro and accel , which one is better (แรวเห)
-range of accel and gyro  -> default 16 (range เยอะ แม่นยำน้อย)  => now ±4 g / ±245 dps (sensor.cpp)
-sample rate -> bluetooth still ok                                => ODR 52 Hz, sent at 25 Hz (RATE 50 for 50 Hz)
-bandwidth -> filter noise (ทำเป็นตาราง มี 4 ค่า)                   => 50 Hz analog AA filter + 2-sample average
-Fifo threshold : P0.11 (จาก schematic ภาพขวาล่าง)                 => TODO F5 (wake-on-motion on INT1)
*/
