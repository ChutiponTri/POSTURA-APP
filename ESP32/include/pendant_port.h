#ifndef _PENDANT_PORT_H_
#define _PENDANT_PORT_H_

// XIAO ESP32-C6 port for pendant_core: ESP-IDF FreeRTOS + esp_timer.
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "freertos/queue.h"
#include "esp_timer.h"
#include <stdint.h>

static inline uint32_t millis(void) { return (uint32_t)(esp_timer_get_time() / 1000ULL); }

#ifdef __cplusplus
extern "C" {
#endif
extern portMUX_TYPE pendantMux;
#ifdef __cplusplus
}
#endif
#define PORT_ENTER_CRITICAL() taskENTER_CRITICAL(&pendantMux)
#define PORT_EXIT_CRITICAL() taskEXIT_CRITICAL(&pendantMux)

#ifndef FW_VERSION
#define FW_VERSION "0.0.0-dev"
#endif
#ifndef NAME_PREFIX
#define NAME_PREFIX "SmartHealth-C6"
#endif
#ifndef VIB_PIN_DEFAULT
#define VIB_PIN_DEFAULT 7
#endif
#ifndef BAT_ADC_DPIN
#define BAT_ADC_DPIN -1
#endif
#ifndef BAT_DIVIDER
#define BAT_DIVIDER 2.0f
#endif

#endif
