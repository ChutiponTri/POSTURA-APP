#ifndef _PENDANT_PORT_H_
#define _PENDANT_PORT_H_

// XIAO nRF52840 port for pendant_core: Arduino (millis, FreeRTOS via Arduino.h).
#include <Arduino.h>

#define PORT_ENTER_CRITICAL() taskENTER_CRITICAL()
#define PORT_EXIT_CRITICAL() taskEXIT_CRITICAL()

#ifndef FW_VERSION
#define FW_VERSION "0.0.0-dev"
#endif
#ifndef NAME_PREFIX
#define NAME_PREFIX "SmartHealth-XIAO"
#endif
#ifndef VIB_PIN_DEFAULT
#define VIB_PIN_DEFAULT 7
#endif

#endif
