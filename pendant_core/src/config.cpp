#include "pendant_board.h"
#include "config.h"
#include <string.h>

Config cfg;

void configDefaults(void) {
  memset(&cfg, 0, sizeof(cfg));
  cfg.magic = CONFIG_MAGIC;
  cfg.vibPin = VIB_PIN_DEFAULT;
  for (int i = 0; i < K_COUNT; i++) cfg.v[i] = cfgDefs[i].def;
}

void configLoad(void) {
  configDefaults();
  Config tmp;
  if (boardStoreLoad(&tmp, sizeof(tmp)) && tmp.magic == CONFIG_MAGIC) cfg = tmp;
  if (cfg.vibPin < -1 || cfg.vibPin > 10) cfg.vibPin = -1;
  if (cfg.batPin > 11) cfg.batPin = 0;
  for (int i = 0; i < K_COUNT; i++) {
    if (cfg.v[i] < cfgDefs[i].min || cfg.v[i] > cfgDefs[i].max) cfg.v[i] = cfgDefs[i].def;
  }
}

bool configSave(void) { return boardStoreSave(&cfg, sizeof(cfg)); }
