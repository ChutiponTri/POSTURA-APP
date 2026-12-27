#ifndef _SENSOR_H_
#define _SENSOR_H_

// Global Variable
extern xQueueHandle queue;
extern float ax,ay,az,gx,gy,gz;

// Function Declaration
void sensor_init(void);
void sensor_task(void *pvParam);

#endif