#ifndef _CONFIG_H_
#define _CONFIG_H_

#include "pendant_port.h"
#include <stdint.h>
#include <stddef.h>
#include "posture.h"

// Settings kept in internal flash (/postura.cfg). Bump CONFIG_MAGIC when the layout changes
// (an old file is then ignored and defaults are used).
#define CONFIG_MAGIC 0x50535433  // "PST3"

typedef struct {
  uint32_t magic;
  int8_t vibPin;          // header pin D0..D10, -1 = none
  uint8_t calValid;       // neutral stored
  uint8_t fwdValid;       // forward direction stored (CAL FWD) → signed pitch/roll
  uint8_t batPin;         // battery divider on header pin D(batPin-1), 0 = none / board default (C6 only)
  float ref[3];           // neutral gravity (unit vector)
  float fwd[3];           // gravity while leaning forward (unit vector)
  uint16_t v[K_COUNT];    // posture/alert parameters, see cfgDefs
} Config;

extern Config cfg;

void configDefaults(void);
void configLoad(void);
bool configSave(void);

#endif
