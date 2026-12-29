#ifndef _BOARD_ESP_H_
#define _BOARD_ESP_H_

#include <stdint.h>
#include "driver/gpio.h"

void boardSafeState(void);          // motor LOW, LED off, RF switch -> built-in antenna
gpio_num_t boardGpio(int8_t d);     // XIAO D0..D10 -> GPIO
uint8_t boardImuAddr(void);         // 0 = not found
uint8_t boardImuWho(void);

#endif
