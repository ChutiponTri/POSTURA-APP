#ifndef _BLE_NUS_H_
#define _BLE_NUS_H_

// NimBLE peripheral: Nordic UART Service (same UUIDs/behaviour as the XIAO nRF52840) + Battery + Device Info.
#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

void ble_nus_start(const char *namePrefix, const char *model, const char *hw, const char *fw);
bool ble_nus_connected(void);
bool ble_nus_ready(void);                          // connected + TX notifications enabled
void ble_nus_write(const uint8_t *data, size_t len);
void ble_nus_bas_set(uint8_t pct);

// implemented by board.cpp
void ble_on_rx(const uint8_t *data, size_t len);
void ble_on_disconnect(void);
void ble_on_name(const char *name);

#ifdef __cplusplus
}
#endif
#endif
