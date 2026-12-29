#ifndef _VIBE_H_
#define _VIBE_H_

#include "pendant_port.h"
#include <stdint.h>
#include <stddef.h>

// Function Declaration
void vibe_task(void *pvParam);
// Queue a buzz: on for ms, repeated with offMs pauses, at duty % (software PWM). A new call replaces the running one.
// ms = 0 stops. Returns false when no motor pin is configured.
bool vibrate(uint16_t ms, uint8_t repeat, uint8_t duty, uint16_t offMs = 200);
void vibeSetPin(int8_t pin);   // switches the output pin (old one goes back to input)
void vibeScan(void);           // pulses D0..D10 one by one so the user can feel which pin drives the motor
bool vibeBusy(void);

#endif
