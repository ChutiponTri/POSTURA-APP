#ifndef _CONFIG_H_
#define _CONFIG_H_

#include <Arduino.h>

// Settings kept in internal flash (/postura.cfg). Bump CONFIG_MAGIC when the layout changes.
#define CONFIG_MAGIC 0x50535432  // "PST2"

typedef struct {
  uint32_t magic;
  int8_t vibPin;       // header pin D0..D10, -1 = none
  uint8_t vibDuty;     // default strength %, 10..100
  uint8_t alertMode;   // 0 off, 1 = only when no phone connected, 2 = always
  uint8_t alertDeg;    // degrees away from reference
  uint16_t alertSec;   // seconds held before buzzing
  uint8_t calValid;
  uint8_t _pad;
  float ref[3];        // reference gravity (unit vector) from CAL
} Config;

extern Config cfg;

void configLoad(void);
bool configSave(void);

#endif
