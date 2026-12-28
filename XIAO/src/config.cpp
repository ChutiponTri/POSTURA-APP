#include "main.h"
#include "config.h"

using namespace Adafruit_LittleFS_Namespace;

#define CONFIG_PATH "/postura.cfg"

Config cfg;

void configDefaults(void) {
  memset(&cfg, 0, sizeof(cfg));
  cfg.magic = CONFIG_MAGIC;
  cfg.vibPin = VIB_PIN_DEFAULT;
  for (int i = 0; i < K_COUNT; i++) cfg.v[i] = cfgDefs[i].def;
}

void configLoad(void) {
  configDefaults();
  InternalFS.begin();
  File f(InternalFS);
  if (!f.open(CONFIG_PATH, FILE_O_READ)) return;
  Config tmp;
  bool ok = f.read(&tmp, sizeof(tmp)) == (int)sizeof(tmp) && tmp.magic == CONFIG_MAGIC;
  f.close();
  if (ok) cfg = tmp;
  if (cfg.vibPin < -1 || cfg.vibPin > 10) cfg.vibPin = -1;
  for (int i = 0; i < K_COUNT; i++) {
    if (cfg.v[i] < cfgDefs[i].min || cfg.v[i] > cfgDefs[i].max) cfg.v[i] = cfgDefs[i].def;
  }
}

bool configSave(void) {
  InternalFS.remove(CONFIG_PATH);
  File f(InternalFS);
  if (!f.open(CONFIG_PATH, FILE_O_WRITE)) return false;
  bool ok = f.write((const uint8_t *)&cfg, sizeof(cfg)) == sizeof(cfg);
  f.close();
  return ok;
}
