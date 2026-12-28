#include "main.h"
#include "setup.h"
#include "comm.h"
#include "vibe.h"

BLEDfu  bledfu;  // OTA DFU service
BLEDis  bledis;  // device information
BLEUart bleuart; // uart over ble
BLEBas  blebas;  // battery
LSM6DS3 imu(I2C_MODE, 0x6A);
char deviceName[32];

static volatile bool connected = false;

bool bleConnected(void) { return connected; }

// Phone -> pendant (NUS RX). Runs in the Bluefruit callback task: copy bytes and return.
static void rx_callback(uint16_t conn_handle) {
  (void)conn_handle;
  char buf[64];
  int n;
  // A line may span several writes (MTU 23); comm.cpp ends it on "\n" or after 150 ms of silence.
  while ((n = bleuart.read(buf, sizeof(buf))) > 0) commandFeed(CMD_SRC_BLE, buf, n, false);
}

// Function to Initialize BLE
void setup_init(void) {
  Serial.begin(115200);

  Bluefruit.autoConnLed(false);  // LEDs stay off to save battery (doc-nrf)
  Bluefruit.configPrphBandwidth(BANDWIDTH_MAX);
  Bluefruit.begin();
  Bluefruit.setTxPower(4);    // Check bluefruit.h for supported values
  Bluefruit.Periph.setConnectCallback(connect_callback);
  Bluefruit.Periph.setDisconnectCallback(disconnect_callback);
  Bluefruit.Periph.setConnIntervalMS(15, 30);  // 25 Hz x 16 B fits easily; phones may pick their own

  // Name = prefix + last 2 bytes of the MAC, e.g. "SmartHealth-XIAO-E2E8" (app scans prefix "SmartHealth").
  uint8_t mac[6];
  Bluefruit.getAddr(mac);
  snprintf(deviceName, sizeof(deviceName), "%s-%02X%02X", NAME_PREFIX, mac[1], mac[0]);
  Bluefruit.setName(deviceName);

  bledis.setManufacturer("Postura");
  bledis.setModel("XIAO nRF52840 Sense");
  bledis.setHardwareRev("xiao-sense");
  bledis.setFirmwareRev(FW_VERSION);
  bledis.begin();

  bleuart.begin();
  bleuart.setRxCallback(rx_callback);

  blebas.begin();
  blebas.write(0);

  startAdv();
}

// Function to Start Advertisement
void startAdv(void) {
  Bluefruit.Advertising.addFlags(BLE_GAP_ADV_FLAGS_LE_ONLY_GENERAL_DISC_MODE);
  Bluefruit.Advertising.addTxPower();
  Bluefruit.Advertising.addService(bleuart);
  Bluefruit.ScanResponse.addName();
  Bluefruit.Advertising.restartOnDisconnect(true);
  Bluefruit.Advertising.setInterval(32, 244);    // in unit of 0.625 ms (fast 20 ms, slow 152 ms)
  Bluefruit.Advertising.setFastTimeout(30);      // fast for 30 s after boot/disconnect, then slow
  Bluefruit.Advertising.start(0);                // 0 = Don't stop advertising after n seconds
}

// BLE Connected Callback Function
void connect_callback(uint16_t conn_handle) {
  BLEConnection* connection = Bluefruit.Connection(conn_handle);

  char central_name[32] = { 0 };
  connection->getPeerName(central_name, sizeof(central_name));

  Serial.print("Connected to ");
  Serial.println(central_name);
  connected = true;
}

/**
 * Callback invoked when a connection is dropped
 * @param conn_handle connection where this event happens
 * @param reason is a BLE_HCI_STATUS_CODE which can be found in ble_hci.h
 */
void disconnect_callback(uint16_t conn_handle, uint8_t reason) {
  (void)conn_handle;
  connected = false;
  vibrate(0, 0, 0);  // never leave the motor running after the phone goes away

  Serial.println();
  Serial.print("Disconnected, reason = 0x"); Serial.println(reason, HEX);
}
