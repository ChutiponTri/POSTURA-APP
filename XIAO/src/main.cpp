#include "main.h"
#include "setup.h"
#include "sensor.h"
#include "comm.h"

// Function to Setup The Sensor
void setup(void) {
  // Initialize Sensor
  setup_init();
  
  // Create Queue
  queue = xQueueCreate(10, sizeof(uint16_t));
  
  // Create Task
  xTaskCreate(sensor_task, "SENSOR", 2048, NULL, 2, NULL);
  xTaskCreate(comm_task, "COMM", 2048, NULL, 1, NULL);
}

// Function to Loop The Sensor
void loop(void) {
  vTaskDelay(1000);
}


/* 
-check what gyro and accel , which one is better (แรวเห)
-range of accel and gyro  -> default 16 (range เยอะ แม่นยำน้อย)
-sample rate -> bluetooth still ok
-bandwidth -> filter noise (ทำเป็นตาราง มี 4 ค่า)
-Fifo threshold : P0.11 (จาก schematic ภาพขวาล่าง)
*/ 


  // char buf[64];
  // int x = 0;
  // while(dataflag){
  //   sprintf(buf, "%d,%d", millis(), x);
  //   Serial.println(buf);
  //   bleuart.write(buf);
  //   x += 1;
  //   delay(1);
  // }