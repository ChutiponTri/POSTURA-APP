#include "main.h"
#include "vibe.h"
#include "config.h"
#include "comm.h"

// Vibration motor on a header pin (D0..D10), driven HIGH = on.
// The motor must go through a transistor/driver (a coin motor draws 60-100 mA; a GPIO gives ~15 mA max).
// Strength = software PWM, 10 ms period (100 Hz) — motor inertia smooths it.

typedef struct { uint16_t ms; uint8_t repeat; uint8_t duty; } VibCmd;
static QueueHandle_t vibQueue;
static volatile int8_t vibPin = -1;
static volatile bool busy = false;

#define PERIOD_MS 10
#define GAP_MS 200      // pause between repeats
#define MAX_ON_MS 2000  // hard cap per pulse

bool vibeBusy(void) { return busy; }

// Off = gate driven LOW (AO3400A off). On = driven HIGH. Pins no longer used go back to high-Z.
static void pinOff(int8_t pin) {
  if (pin < 0) return;
  pinMode(pin, OUTPUT);
  digitalWrite(pin, LOW);
}

static void pinRelease(int8_t pin) {
  if (pin < 0) return;
  digitalWrite(pin, LOW);
  pinMode(pin, INPUT);
}

static void pinOn(int8_t pin) {
  pinMode(pin, OUTPUT);
  digitalWrite(pin, HIGH);
}

void vibeSetPin(int8_t pin) {
  vibrate(0, 0, 0);
  int8_t old = vibPin;
  if (old != pin) pinRelease(old);
  vibPin = pin;
  pinOff(pin);
}

bool vibrate(uint16_t ms, uint8_t repeat, uint8_t duty) {
  if (!vibQueue) return false;
  VibCmd c = {ms, repeat, duty};
  if (ms == 0) {  // stop: replace whatever is queued
    xQueueOverwrite(vibQueue, &c);
    return true;
  }
  if (vibPin < 0) return false;
  xQueueOverwrite(vibQueue, &c);  // newest command wins
  return true;
}

// Waits ms; returns true if a new command arrived (abort current pattern).
static bool waitOrAbort(uint32_t ms) {
  VibCmd peek;
  return xQueuePeek(vibQueue, &peek, pdMS_TO_TICKS(ms)) == pdTRUE;
}

// Runs one pulse with software PWM; returns true if aborted.
static bool pulse(int8_t pin, uint16_t ms, uint8_t duty) {
  if (ms > MAX_ON_MS) ms = MAX_ON_MS;
  if (duty >= 100) {
    pinOn(pin);
    bool aborted = waitOrAbort(ms);
    pinOff(pin);
    return aborted;
  }
  uint32_t onMs = (duty * PERIOD_MS + 50) / 100;
  if (onMs < 1) onMs = 1;
  for (uint32_t t = 0; t < ms; t += PERIOD_MS) {
    pinOn(pin);
    if (waitOrAbort(onMs)) { pinOff(pin); return true; }
    pinOff(pin);
    if (waitOrAbort(PERIOD_MS - onMs)) return true;
  }
  return false;
}

void vibe_task(void *pvParam) {
  (void)pvParam;
  vibQueue = xQueueCreate(1, sizeof(VibCmd));
  vibeSetPin(cfg.vibPin);
  while (1) {
    VibCmd c;
    xQueueReceive(vibQueue, &c, portMAX_DELAY);
    int8_t pin = vibPin;
    if (c.ms == 0 || pin < 0) { pinOff(pin); continue; }
    busy = true;
    for (uint8_t r = 0; r < c.repeat; r++) {
      if (pulse(pin, c.ms, c.duty)) break;
      if (r + 1 < c.repeat && waitOrAbort(GAP_MS)) break;
    }
    pinOff(pin);
    busy = false;
  }
}

// Finds the motor pin: pulses each header pin HIGH for 400 ms, announcing it first.
// Only header pins D0..D10 (IMU, battery and LEDs are on internal pins and are never touched).
void vibeScan(void) {
  int8_t keep = vibPin;
  vibeSetPin(-1);
  for (int8_t pin = 0; pin <= 10; pin++) {
    reply("VIBSCAN D%d", pin);
    vTaskDelay(pdMS_TO_TICKS(800));  // time to read the line before it buzzes
    pinOn(pin);
    vTaskDelay(pdMS_TO_TICKS(400));
    pinRelease(pin);
    vTaskDelay(pdMS_TO_TICKS(800));
  }
  vibeSetPin(keep);
}
