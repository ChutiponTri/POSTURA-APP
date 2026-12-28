#include "main.h"
#include "setup.h"
#include "sensor.h"
#include "comm.h"
#include "config.h"
#include "battery.h"
#include "vibe.h"

// Function to Setup The Sensor
// Board safety first (docs/doc-nrf.pdf): motor gate driven LOW, RGB LEDs off (active-low), microphone unpowered.
static void boardSafeState(void) {
  pinMode(D7, OUTPUT);
  digitalWrite(D7, LOW);
  const uint8_t leds[] = {LED_RED, LED_GREEN, LED_BLUE};
  for (uint8_t p : leds) { pinMode(p, OUTPUT); digitalWrite(p, HIGH); }
  pinMode(PIN_PDM_PWR, OUTPUT);
  digitalWrite(PIN_PDM_PWR, LOW);  // firmware never records audio
}

// Hardware watchdog: resets the MCU if the sensor task stops feeding it (motor pin returns to
// high-Z + gate pull-down = off). 8 s, paused while halted by a debugger.
static void watchdogStart(void) {
  NRF_WDT->CONFIG = (WDT_CONFIG_HALT_Pause << WDT_CONFIG_HALT_Pos) | (WDT_CONFIG_SLEEP_Run << WDT_CONFIG_SLEEP_Pos);
  NRF_WDT->CRV = 8 * 32768;
  NRF_WDT->RREN = WDT_RREN_RR0_Enabled << WDT_RREN_RR0_Pos;
  NRF_WDT->TASKS_START = 1;
}

void watchdogFeed(void) { NRF_WDT->RR[0] = WDT_RR_RR_Reload; }

void setup(void) {
  boardSafeState();
  configLoad();
  if (cfg.vibPin >= 0) { pinMode(cfg.vibPin, OUTPUT); digitalWrite(cfg.vibPin, LOW); }
  comm_init();
  batteryInit();
  setup_init();

  // Queue carries whole samples (fixes the old shared-globals race)
  sampleQueue = xQueueCreate(16, sizeof(Sample));

  // Create Task
  xTaskCreate(sensor_task, "SENSOR", 2048, NULL, 2, NULL);
  xTaskCreate(comm_task, "COMM", 2048, NULL, 1, NULL);
  xTaskCreate(command_task, "CMD", 2048, NULL, 1, NULL);
  xTaskCreate(vibe_task, "VIBE", 512, NULL, 2, NULL);
  watchdogStart();
}

// USB serial: same commands as BLE RX (handy with `pio device monitor`).
// Serial commands end with Enter (CR/LF). Terminals that send a whole message without a line ending
// (e.g. VS Code Serial Monitor with "None") arrive as one multi-byte burst: 150 ms of silence after such a
// burst also ends the command. Per-keystroke terminals (1 byte per read) must press Enter.
void loop(void) {
  static uint32_t lastRx = 0;
  static bool pending = false;
  char buf[64];
  int n = 0;
  while (Serial.available() && n < (int)sizeof(buf)) buf[n++] = (char)Serial.read();
  if (n > 0) {
    commandFeed(CMD_SRC_SERIAL, buf, n, false);
    lastRx = millis();
    pending = n > 1;
  } else if (pending && millis() - lastRx > 150) {
    commandFeed(CMD_SRC_SERIAL, "", 0, true);
    pending = false;
  }
  vTaskDelay(pdMS_TO_TICKS(20));
}

/*
-check what gyro and accel , which one is better (แรวเห)
-range of accel and gyro  -> default 16 (range เยอะ แม่นยำน้อย)  => now ±4 g / ±245 dps (sensor.cpp)
-sample rate -> bluetooth still ok                                => ODR 52 Hz, sent at 25 Hz (RATE 50 for 50 Hz)
-bandwidth -> filter noise (ทำเป็นตาราง มี 4 ค่า)                   => 50 Hz analog AA filter + 2-sample average
-Fifo threshold : P0.11 (จาก schematic ภาพขวาล่าง)                 => TODO F5 (wake-on-motion on INT1)
*/
