// Postura pendant — XIAO ESP32-C6 + MPU-6050 (ESP-IDF). Same behaviour as XIAO/ via ../pendant_core.
#include "pendant_board.h"
#include "board_esp.h"
#include "ble_nus.h"
#include "comm.h"
#include "config.h"
#include "sensor.h"
#include "vibe.h"

#include "nvs_flash.h"
#include "esp_pm.h"
#include "esp_log.h"
#include "driver/usb_serial_jtag.h"
#include "driver/usb_serial_jtag_vfs.h"

portMUX_TYPE pendantMux = portMUX_INITIALIZER_UNLOCKED;

static void nvsInit(void) {
  esp_err_t e = nvs_flash_init();
  if (e == ESP_ERR_NVS_NO_FREE_PAGES || e == ESP_ERR_NVS_NEW_VERSION_FOUND) {
    nvs_flash_erase();
    nvs_flash_init();
  }
}

static void serialInit(void) {
  usb_serial_jtag_driver_config_t c = USB_SERIAL_JTAG_DRIVER_CONFIG_DEFAULT();
  c.rx_buffer_size = 256;
  c.tx_buffer_size = 1024;
  usb_serial_jtag_driver_install(&c);
  usb_serial_jtag_vfs_use_driver();  // logs + replies share the driver; output is dropped without a USB host
}

// Auto light sleep: the chip sleeps between IMU reads / BLE events (sdkconfig.defaults "Power").
static void powerInit(void) {
  esp_pm_config_t pm = {};
  pm.max_freq_mhz = 160;
  pm.min_freq_mhz = 40;
  pm.light_sleep_enable = true;
  esp_err_t e = esp_pm_configure(&pm);
  if (e != ESP_OK) ESP_LOGW("pm", "power management off (%d)", e);
}

extern "C" void app_main(void) {
  boardSafeState();  // motor gate LOW before anything else (doc-esp32)
  nvsInit();
  serialInit();
  powerInit();
  configLoad();
  if (cfg.vibPin >= 0) boardPinOff(cfg.vibPin);
  comm_init();
  ble_nus_start(NAME_PREFIX, "XIAO ESP32-C6 + MPU-6050", boardHw(), FW_VERSION);

  // ESP-IDF stack sizes are bytes (nRF Arduino: words)
  xTaskCreate(sensor_task, "SENSOR", 4096, NULL, 5, NULL);
  xTaskCreate(vibe_task, "VIBE", 2048, NULL, 6, NULL);
  xTaskCreate(comm_task, "COMM", 3072, NULL, 4, NULL);
  xTaskCreate(command_task, "CMD", 4096, NULL, 3, NULL);

  // USB serial: same commands as BLE RX (pio device monitor). Line endings / idle flush in comm.cpp.
  char buf[64];
  while (1) {
    int n = usb_serial_jtag_read_bytes(buf, sizeof(buf), pdMS_TO_TICKS(20));
    if (n > 0) commandFeed(CMD_SRC_SERIAL, buf, n, false);
  }
}
