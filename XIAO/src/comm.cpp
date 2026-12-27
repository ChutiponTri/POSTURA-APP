#include "main.h"
#include "comm.h"
#include "sensor.h"
#include <ArduinoJson.h>

char buf[96];

// Function to Initialize Communication Task
void comm_init(void) {
  printf("Comm Start");
}

// Function to Run Communication Task
void comm_task(void* pvParam) {
  comm_init();
  while (1) {
    uint16_t ulvar;
    xQueueReceive(queue, &(ulvar), portMAX_DELAY);
    snprintf(buf, sizeof(buf),
      "{\"ax\":%.2f,"
      "\"ay\":%.2f,"
      "\"az\":%.2f,"
      "\"gx\":%.2f,"
      "\"gy\":%.2f,"
      "\"gz\":%.2f}\n",
      ax, ay, az, gx, gy, gz
    );
    // sprintf(buf, "[%.2f,%.2f,%.2f,%.2f,%.2f,%.2f]",ax, ay, az, gx, gy, gz);

    Serial.printf("%s\n", buf);
    bleuart.write(buf);

    // JsonDocument doc;
    // deserializeJson(doc, buf);
    // float accelX = doc[0];
    // float accelY = doc[1];
    // float accelZ = doc[2];
    // float gyroX = doc[3];
    // float gyroY = doc[4];
    // float gyroZ = doc[5];


    // Serial.printf("ax: %.2f, ay: %.2f, az: %.2f, gx: %.2f, gy: %.2f, gz: %.2f\n", 
    //                 accelX, accelY, accelZ, gyroX, gyroY, gyroZ);
  }
}