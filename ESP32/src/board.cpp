// XIAO ESP32-C6 + MPU-6050: pendant_core hooks (pendant_board.h). Hardware per docs/doc-esp32.pdf.
#include "pendant_board.h"
#include "board_esp.h"
#include "battery.h"
#include "comm.h"
#include "vibe.h"
#include "ble_nus.h"
#include "config.h"
#include <stdlib.h>

#include <string.h>
#include <stdio.h>
#include <ctype.h>
#include "driver/gpio.h"
#include "driver/i2c_master.h"
#include "driver/usb_serial_jtag.h"
#include "esp_adc/adc_oneshot.h"
#include "esp_adc/adc_cali.h"
#include "esp_adc/adc_cali_scheme.h"
#include "esp_task_wdt.h"
#include "esp_log.h"
#include "nvs.h"

char deviceName[32] = NAME_PREFIX;
const char *boardHw(void) { return "xiao-esp32c6"; }

// XIAO header D0..D10 -> ESP32-C6 GPIO (Seeed pinout)
static const gpio_num_t D_GPIO[11] = {
  GPIO_NUM_0, GPIO_NUM_1, GPIO_NUM_2, GPIO_NUM_21, GPIO_NUM_22, GPIO_NUM_23,
  GPIO_NUM_16, GPIO_NUM_17, GPIO_NUM_19, GPIO_NUM_20, GPIO_NUM_18,
};
#define PIN_SDA 4   // D4 / GPIO22
#define PIN_SCL 5   // D5 / GPIO23
#define GPIO_LED GPIO_NUM_15          // user LED, active LOW
#define GPIO_RF_SWITCH GPIO_NUM_3     // LOW = RF switch powered
#define GPIO_RF_ANT GPIO_NUM_14       // LOW = on-board ceramic antenna

gpio_num_t boardGpio(int8_t d) { return (d >= 0 && d <= 10) ? D_GPIO[d] : GPIO_NUM_NC; }

static void gpioOut(gpio_num_t g, int level) {
  gpio_config_t c;
  memset(&c, 0, sizeof(c));
  c.pin_bit_mask = 1ULL << g;
  c.mode = GPIO_MODE_OUTPUT;
  c.pull_down_en = GPIO_PULLDOWN_ENABLE;  // keeps the MOSFET gate low if the output ever floats
  gpio_set_level(g, level);
  gpio_config(&c);
  gpio_set_level(g, level);
}

// First thing at boot (doc-esp32): motor gate LOW, LED off, RF switch on the built-in antenna.
void boardSafeState(void) {
  gpioOut(D_GPIO[VIB_PIN_DEFAULT >= 0 && VIB_PIN_DEFAULT <= 10 ? VIB_PIN_DEFAULT : 7], 0);
  gpioOut(GPIO_LED, 1);
  gpioOut(GPIO_RF_SWITCH, 0);
  gpioOut(GPIO_RF_ANT, 0);
}

// --- Header pins (motor) -----------------------------------------------------
static uint16_t outputMask = 0;  // D pins already configured as outputs

void boardPinOn(int8_t d) {
  gpio_num_t g = boardGpio(d);
  if (g == GPIO_NUM_NC) return;
  if (!(outputMask & (1u << d))) { gpioOut(g, 1); outputMask |= 1u << d; }
  gpio_set_level(g, 1);
}

void boardPinOff(int8_t d) {
  gpio_num_t g = boardGpio(d);
  if (g == GPIO_NUM_NC) return;
  if (!(outputMask & (1u << d))) { gpioOut(g, 0); outputMask |= 1u << d; }
  gpio_set_level(g, 0);
}

void boardPinRelease(int8_t d) {
  gpio_num_t g = boardGpio(d);
  if (g == GPIO_NUM_NC) return;
  gpio_set_level(g, 0);
  gpio_config_t c;
  memset(&c, 0, sizeof(c));
  c.pin_bit_mask = 1ULL << g;
  c.mode = GPIO_MODE_INPUT;
  c.pull_down_en = GPIO_PULLDOWN_ENABLE;
  gpio_config(&c);
  outputMask &= ~(1u << d);
}

static int8_t batteryDPin(void);

bool boardPinScannable(int8_t d) {
  return d >= 0 && d <= 10 && d != PIN_SDA && d != PIN_SCL && d != batteryDPin();
}

// --- USB serial (USB-Serial-JTAG) ----------------------------------------------
void boardSerialWrite(const char *data, size_t len) {
  if (usb_serial_jtag_is_connected()) usb_serial_jtag_write_bytes(data, len, pdMS_TO_TICKS(20));
}

// --- BLE -------------------------------------------------------------------------
bool bleConnected(void) { return ble_nus_connected(); }
bool boardBleReady(void) { return ble_nus_ready(); }
void boardBleWrite(const uint8_t *data, size_t len) { ble_nus_write(data, len); }
void boardBatteryNotify(uint8_t pct) { ble_nus_bas_set(pct); }

extern "C" void ble_on_rx(const uint8_t *data, size_t len) {
  // A line may span several writes (MTU 23); comm.cpp ends it on "\n" or after 150 ms of silence.
  commandFeed(CMD_SRC_BLE, (const char *)data, len, false);
}
extern "C" void ble_on_disconnect(void) { vibrate(0, 0, 0); }  // never leave the motor running
extern "C" void ble_on_name(const char *name) { snprintf(deviceName, sizeof(deviceName), "%s", name); }

// --- IMU: external MPU-6050 on D4 (SDA) / D5 (SCL), 0x68 or 0x69 --------------------
static i2c_master_bus_handle_t i2cBus = NULL;
static i2c_master_dev_handle_t mpu = NULL;
static uint8_t mpuAddr = 0, mpuWho = 0;

static bool mpuWrite(uint8_t reg, uint8_t v) {
  uint8_t b[2] = {reg, v};
  return i2c_master_transmit(mpu, b, 2, 20) == ESP_OK;
}
static bool mpuRead(uint8_t reg, uint8_t *buf, size_t n) {
  return i2c_master_transmit_receive(mpu, &reg, 1, buf, n, 20) == ESP_OK;
}

uint8_t boardImuAddr(void) { return mpuAddr; }
uint8_t boardImuWho(void) { return mpuWho; }

bool boardImuInit(void) {
  if (!i2cBus) {
    i2c_master_bus_config_t c;
    memset(&c, 0, sizeof(c));
    c.i2c_port = I2C_NUM_0;
    c.sda_io_num = D_GPIO[PIN_SDA];
    c.scl_io_num = D_GPIO[PIN_SCL];
    c.clk_source = I2C_CLK_SRC_DEFAULT;
    c.glitch_ignore_cnt = 7;
    c.flags.enable_internal_pullup = 1;  // weak; the IMU board should have its own pull-ups
    if (i2c_new_master_bus(&c, &i2cBus) != ESP_OK) return false;
  }
  if (mpu) { i2c_master_bus_rm_device(mpu); mpu = NULL; }
  mpuAddr = 0;
  const uint8_t addrs[2] = {0x68, 0x69};
  for (uint8_t a : addrs) {
    if (i2c_master_probe(i2cBus, a, 30) == ESP_OK) { mpuAddr = a; break; }
  }
  if (!mpuAddr) return false;
  i2c_device_config_t dc;
  memset(&dc, 0, sizeof(dc));
  dc.dev_addr_length = I2C_ADDR_BIT_LEN_7;
  dc.device_address = mpuAddr;
  dc.scl_speed_hz = 400000;
  if (i2c_master_bus_add_device(i2cBus, &dc, &mpu) != ESP_OK) { mpu = NULL; return false; }

  // WHO_AM_I: 0x68 = MPU-6050 (doc-esp32). Register-compatible MPU-6500/9250 clones answer 0x70/0x71/0x73.
  if (!mpuRead(0x75, &mpuWho, 1)) return false;
  if (mpuWho != 0x68 && mpuWho != 0x70 && mpuWho != 0x71 && mpuWho != 0x73) return false;

  bool ok = mpuWrite(0x6B, 0x80);                 // PWR_MGMT_1: reset
  vTaskDelay(pdMS_TO_TICKS(100));
  ok = mpuWrite(0x6B, 0x01) && ok;                // wake, PLL on gyro X
  ok = mpuWrite(0x19, 19) && ok;                  // SMPLRT_DIV: 1 kHz / 20 = 50 Hz
  ok = mpuWrite(0x1A, 0x03) && ok;                // CONFIG: DLPF 44 Hz accel / 42 Hz gyro
  ok = mpuWrite(0x1B, 0x00) && ok;                // GYRO_CONFIG: ±250 dps (131 LSB/dps)
  ok = mpuWrite(0x1C, 0x08) && ok;                // ACCEL_CONFIG: ±4 g (8192 LSB/g; prototype used ±16 g)
  ok = mpuWrite(0x6C, 0x00) && ok;                // all axes on
  if (ok) ESP_LOGW("imu", "MPU at 0x%02X who=0x%02X", mpuAddr, mpuWho);
  return ok;
}

bool boardImuRead(float acc[3], float gyro[3]) {
  if (!mpu) return false;
  uint8_t b[14];  // ACCEL_XOUT_H .. GYRO_ZOUT_L, big-endian (temperature in the middle)
  if (!mpuRead(0x3B, b, sizeof(b))) return false;
  for (int i = 0; i < 3; i++) {
    acc[i] = (int16_t)((b[2 * i] << 8) | b[2 * i + 1]) / 8192.0f;
    gyro[i] = (int16_t)((b[8 + 2 * i] << 8) | b[9 + 2 * i]) / 131.0f;
  }
  return true;
}

// --- Battery ---------------------------------------------------------------------------
// No on-board VBAT divider on the XIAO ESP32-C6 and no charge-status pin: battery % stays "unknown" unless a
// divider (BAT+ -> 200k -> Dn -> 200k -> GND, n = 0..2) is fitted and selected with "BATPIN <n>" (saved) or
// -DBAT_ADC_DPIN=n. "ADC?" shows the voltage on D0..D2 to find it.
static adc_oneshot_unit_handle_t adc = NULL;
static adc_cali_handle_t adcCali = NULL;
static uint8_t adcChanReady = 0;  // bit per D pin configured for ADC

static int8_t batteryDPin(void) { return cfg.batPin ? (int8_t)(cfg.batPin - 1) : (int8_t)BAT_ADC_DPIN; }
static bool adcCapable(int8_t d) { return d >= 0 && d <= 2; }  // D0..D2 = GPIO0..2 = ADC1 channels 0..2

// Millivolts at the pin (calibrated), -1 on error. Pin becomes analog input.
static int adcPinMv(int8_t d) {
  if (!adcCapable(d) || d == cfg.vibPin) return -1;
  if (!adc) {
    adc_oneshot_unit_init_cfg_t uc;
    memset(&uc, 0, sizeof(uc));
    uc.unit_id = ADC_UNIT_1;
    if (adc_oneshot_new_unit(&uc, &adc) != ESP_OK) { adc = NULL; return -1; }
    adc_cali_curve_fitting_config_t cal;
    memset(&cal, 0, sizeof(cal));
    cal.unit_id = ADC_UNIT_1;
    cal.atten = ADC_ATTEN_DB_12;
    cal.bitwidth = ADC_BITWIDTH_DEFAULT;
    if (adc_cali_create_scheme_curve_fitting(&cal, &adcCali) != ESP_OK) adcCali = NULL;
  }
  adc_channel_t ch = (adc_channel_t)d;
  if (!(adcChanReady & (1u << d))) {
    adc_oneshot_chan_cfg_t cc;
    memset(&cc, 0, sizeof(cc));
    cc.atten = ADC_ATTEN_DB_12;
    cc.bitwidth = ADC_BITWIDTH_DEFAULT;
    if (adc_oneshot_config_channel(adc, ch, &cc) != ESP_OK) return -1;
    adcChanReady |= 1u << d;
  }
  int sum = 0, n = 0;
  for (int i = 0; i < 16; i++) {
    int raw, v;
    if (adc_oneshot_read(adc, ch, &raw) != ESP_OK) continue;
    if (adcCali && adc_cali_raw_to_voltage(adcCali, raw, &v) == ESP_OK) { sum += v; n++; }
  }
  return n ? sum / n : -1;
}

void boardBatteryRead(uint16_t *mv, bool *charging) {
  *charging = false;  // no charge-status pin on this board
  *mv = 0;
  int8_t d = batteryDPin();
  if (d < 0) return;
  int v = adcPinMv(d);
  if (v > 0) *mv = (uint16_t)(v * BAT_DIVIDER);
}

bool boardCommand(int argc, char **argv) {
  const char *c = argv[0];
  if (!strcmp(c, "ADC?") || !strcmp(c, "ADC")) {
    // battery divider 1:2 -> a pin near 1800-2100 mV = BAT+ / 2 (Li-Po 3.6-4.2 V)
    reply("ADC D0=%d D1=%d D2=%d mV (divider 1:2 -> pin ~1800-2100 = battery) batpin=%d", adcPinMv(0), adcPinMv(1),
          adcPinMv(2), batteryDPin());
    return true;
  }
  if (!strcmp(c, "BATPIN?") || (!strcmp(c, "BATPIN") && argc < 2)) {
    int8_t d = batteryDPin();
    if (d < 0) reply("BATPIN NONE");
    else reply("BATPIN D%d", d);
    return true;
  }
  if (!strcmp(c, "BATPIN")) {
    const char *a = argv[1];
    if (a[0] == 'D') a++;
    int d = !strcmp(argv[1], "NONE") ? -1 : (isdigit((unsigned char)a[0]) ? atoi(a) : -2);
    if (d < -1 || (d >= 0 && !adcCapable((int8_t)d)) || d == cfg.vibPin) { reply("ERR BATPIN 0-2|NONE (ADC pins D0..D2)"); return true; }
    cfg.batPin = d < 0 ? 0 : (uint8_t)(d + 1);
    bool saved = configSave();
    batteryUpdate();
    reply("OK BATPIN %s mv=%u pct=%d%s", argv[1], batteryMv, batteryPct == 255 ? -1 : batteryPct,
          saved ? "" : " (not saved)");
    return true;
  }
  return false;
}

// --- Settings blob in NVS ----------------------------------------------------------------
bool boardStoreLoad(void *buf, size_t len) {
  nvs_handle_t h;
  if (nvs_open("postura", NVS_READONLY, &h) != ESP_OK) return false;
  size_t n = len;
  bool ok = nvs_get_blob(h, "cfg", buf, &n) == ESP_OK && n == len;
  nvs_close(h);
  return ok;
}

bool boardStoreSave(const void *buf, size_t len) {
  nvs_handle_t h;
  if (nvs_open("postura", NVS_READWRITE, &h) != ESP_OK) return false;
  bool ok = nvs_set_blob(h, "cfg", buf, len) == ESP_OK && nvs_commit(h) == ESP_OK;
  nvs_close(h);
  return ok;
}

// --- Watchdog: the sensor task subscribes on its first feed (8 s, panic -> reboot) ----------
void watchdogFeed(void) {
  static bool subscribed = false;
  if (!subscribed) subscribed = esp_task_wdt_add(NULL) == ESP_OK;
  esp_task_wdt_reset();
}
