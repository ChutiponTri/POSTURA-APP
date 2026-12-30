// NimBLE peripheral for the ESP32-C6 pendant: Nordic UART Service + Battery + Device Information.
// Behaviour matches XIAO/src/setup.cpp (Bluefruit): name "<prefix>-XXXX" from the last 2 address bytes,
// NUS UUID in the advertisement, name in the scan response, fast advertising 30 s then slow, 15-30 ms connection.
#include "ble_nus.h"

#include <stdio.h>
#include <string.h>

#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "freertos/timers.h"
#include "esp_log.h"
#include "nimble/nimble_port.h"
#include "nimble/nimble_port_freertos.h"
#include "host/ble_hs.h"
#include "host/util/util.h"
#include "services/gap/ble_svc_gap.h"
#include "services/gatt/ble_svc_gatt.h"

static const char *TAG = "ble";

// 6E400001-B5A3-F393-E0A9-E50E24DCCA9E (little-endian byte order)
#define NUS_UUID(b12) BLE_UUID128_INIT(0x9e, 0xca, 0xdc, 0x24, 0x0e, 0xe5, 0xa9, 0xe0, \
                                       0x93, 0xf3, 0xa3, 0xb5, b12, 0x00, 0x40, 0x6e)
static const ble_uuid128_t NUS_SVC = NUS_UUID(0x01);
static const ble_uuid128_t NUS_RX = NUS_UUID(0x02);   // phone -> pendant (write)
static const ble_uuid128_t NUS_TX = NUS_UUID(0x03);   // pendant -> phone (notify)

static uint16_t txHandle, basHandle;
static volatile uint16_t connHandle = BLE_HS_CONN_HANDLE_NONE;
static volatile bool txNotify = false;
static volatile uint16_t mtu = 23;
static uint8_t ownAddrType;
static uint8_t basValue = 0;
static char devName[32];
static const char *namePrefix = "SmartHealth-C6";
static const char *disStr[4];     // manufacturer, model, hardware rev, firmware rev
static TimerHandle_t slowTimer;

static int gapEvent(struct ble_gap_event *event, void *arg);

// ---------------------------------------------------------------------------
static int nusAccess(uint16_t conn, uint16_t attr, struct ble_gatt_access_ctxt *ctxt, void *arg) {
  (void)conn; (void)attr; (void)arg;
  if (ctxt->op != BLE_GATT_ACCESS_OP_WRITE_CHR) return BLE_ATT_ERR_UNLIKELY;  // TX is notify-only
  uint8_t buf[256];
  uint16_t len = 0;
  if (ble_hs_mbuf_to_flat(ctxt->om, buf, sizeof(buf), &len) != 0) return BLE_ATT_ERR_INVALID_ATTR_VALUE_LEN;
  ble_on_rx(buf, len);  // copies into the command line buffer and returns
  return 0;
}

static int basAccess(uint16_t conn, uint16_t attr, struct ble_gatt_access_ctxt *ctxt, void *arg) {
  (void)conn; (void)attr; (void)arg;
  if (ctxt->op != BLE_GATT_ACCESS_OP_READ_CHR) return BLE_ATT_ERR_UNLIKELY;
  return os_mbuf_append(ctxt->om, &basValue, 1) == 0 ? 0 : BLE_ATT_ERR_INSUFFICIENT_RES;
}

static int disAccess(uint16_t conn, uint16_t attr, struct ble_gatt_access_ctxt *ctxt, void *arg) {
  (void)conn; (void)attr;
  const char *s = disStr[(int)(intptr_t)arg];
  if (!s) s = "";
  return os_mbuf_append(ctxt->om, s, strlen(s)) == 0 ? 0 : BLE_ATT_ERR_INSUFFICIENT_RES;
}

static const struct ble_gatt_svc_def gattServices[] = {
  {
    .type = BLE_GATT_SVC_TYPE_PRIMARY,
    .uuid = &NUS_SVC.u,
    .characteristics = (struct ble_gatt_chr_def[]) {
      {.uuid = &NUS_RX.u, .access_cb = nusAccess, .flags = BLE_GATT_CHR_F_WRITE | BLE_GATT_CHR_F_WRITE_NO_RSP},
      {.uuid = &NUS_TX.u, .access_cb = nusAccess, .val_handle = &txHandle, .flags = BLE_GATT_CHR_F_NOTIFY},
      {0},
    },
  },
  {
    .type = BLE_GATT_SVC_TYPE_PRIMARY,
    .uuid = BLE_UUID16_DECLARE(0x180F),  // Battery
    .characteristics = (struct ble_gatt_chr_def[]) {
      {.uuid = BLE_UUID16_DECLARE(0x2A19), .access_cb = basAccess, .val_handle = &basHandle,
       .flags = BLE_GATT_CHR_F_READ | BLE_GATT_CHR_F_NOTIFY},
      {0},
    },
  },
  {
    .type = BLE_GATT_SVC_TYPE_PRIMARY,
    .uuid = BLE_UUID16_DECLARE(0x180A),  // Device Information
    .characteristics = (struct ble_gatt_chr_def[]) {
      {.uuid = BLE_UUID16_DECLARE(0x2A29), .access_cb = disAccess, .arg = (void *)0, .flags = BLE_GATT_CHR_F_READ},
      {.uuid = BLE_UUID16_DECLARE(0x2A24), .access_cb = disAccess, .arg = (void *)1, .flags = BLE_GATT_CHR_F_READ},
      {.uuid = BLE_UUID16_DECLARE(0x2A27), .access_cb = disAccess, .arg = (void *)2, .flags = BLE_GATT_CHR_F_READ},
      {.uuid = BLE_UUID16_DECLARE(0x2A26), .access_cb = disAccess, .arg = (void *)3, .flags = BLE_GATT_CHR_F_READ},
      {0},
    },
  },
  {0},
};

// ---------------------------------------------------------------------------
static void advStart(bool fast) {
  struct ble_hs_adv_fields f;
  memset(&f, 0, sizeof(f));
  f.flags = BLE_HS_ADV_F_DISC_GEN | BLE_HS_ADV_F_BREDR_UNSUP;
  f.uuids128 = &NUS_SVC;
  f.num_uuids128 = 1;
  f.uuids128_is_complete = 1;
  int rc = ble_gap_adv_set_fields(&f);
  if (rc) { ESP_LOGE(TAG, "adv fields %d", rc); return; }

  struct ble_hs_adv_fields r;
  memset(&r, 0, sizeof(r));
  r.name = (uint8_t *)devName;
  r.name_len = strlen(devName);
  r.name_is_complete = 1;
  ble_gap_adv_rsp_set_fields(&r);

  struct ble_gap_adv_params p;
  memset(&p, 0, sizeof(p));
  p.conn_mode = BLE_GAP_CONN_MODE_UND;
  p.disc_mode = BLE_GAP_DISC_MODE_GEN;
  p.itvl_min = fast ? 32 : 244;   // 0.625 ms units: fast 20-30 ms, slow 152-160 ms
  p.itvl_max = fast ? 48 : 256;
  ble_gap_adv_stop();
  rc = ble_gap_adv_start(ownAddrType, NULL, BLE_HS_FOREVER, &p, gapEvent, NULL);
  if (rc) ESP_LOGE(TAG, "adv start %d", rc);
  if (fast && slowTimer) xTimerReset(slowTimer, 0);
}

static void slowTimerCb(TimerHandle_t t) {
  (void)t;
  if (connHandle == BLE_HS_CONN_HANDLE_NONE) advStart(false);
}

static int gapEvent(struct ble_gap_event *event, void *arg) {
  (void)arg;
  switch (event->type) {
    case BLE_GAP_EVENT_CONNECT:
      if (event->connect.status == 0) {
        connHandle = event->connect.conn_handle;
        mtu = 23;
        txNotify = false;
        struct ble_gap_upd_params u;
        memset(&u, 0, sizeof(u));
        u.itvl_min = 12;                 // 15 ms (1.25 ms units); phones may pick their own
        u.itvl_max = 24;                 // 30 ms
        u.latency = 0;
        u.supervision_timeout = 400;     // 4 s
        ble_gap_update_params(connHandle, &u);
      } else {
        advStart(true);
      }
      break;
    case BLE_GAP_EVENT_DISCONNECT:
      connHandle = BLE_HS_CONN_HANDLE_NONE;
      txNotify = false;
      ble_on_disconnect();
      advStart(true);
      break;
    case BLE_GAP_EVENT_ADV_COMPLETE:
      if (connHandle == BLE_HS_CONN_HANDLE_NONE) advStart(true);
      break;
    case BLE_GAP_EVENT_SUBSCRIBE:
      if (event->subscribe.attr_handle == txHandle) txNotify = event->subscribe.cur_notify;
      break;
    case BLE_GAP_EVENT_MTU:
      mtu = event->mtu.value;
      break;
    default:
      break;
  }
  return 0;
}

static void onSync(void) {
  ble_hs_util_ensure_addr(0);
  ble_hs_id_infer_auto(0, &ownAddrType);
  uint8_t a[6] = {0};
  ble_hs_id_copy_addr(ownAddrType, a, NULL);
  snprintf(devName, sizeof(devName), "%s-%02X%02X", namePrefix, a[1], a[0]);  // a[0] = last byte shown
  ble_svc_gap_device_name_set(devName);
  ble_on_name(devName);
  advStart(true);
}

static void onReset(int reason) { ESP_LOGW(TAG, "host reset %d", reason); }

static void hostTask(void *param) {
  (void)param;
  nimble_port_run();
  nimble_port_freertos_deinit();
}

// ---------------------------------------------------------------------------
void ble_nus_start(const char *prefix, const char *model, const char *hw, const char *fw) {
  namePrefix = prefix;
  disStr[0] = "Postura";
  disStr[1] = model;
  disStr[2] = hw;
  disStr[3] = fw;
  snprintf(devName, sizeof(devName), "%s", prefix);

  if (nimble_port_init() != ESP_OK) { ESP_LOGE(TAG, "nimble init failed"); return; }
  ble_hs_cfg.sync_cb = onSync;
  ble_hs_cfg.reset_cb = onReset;
  ble_svc_gap_init();
  ble_svc_gatt_init();
  if (ble_gatts_count_cfg(gattServices) || ble_gatts_add_svcs(gattServices)) {
    ESP_LOGE(TAG, "gatt table failed");
    return;
  }
  slowTimer = xTimerCreate("adv", pdMS_TO_TICKS(30000), pdFALSE, NULL, slowTimerCb);
  nimble_port_freertos_init(hostTask);
}

bool ble_nus_connected(void) { return connHandle != BLE_HS_CONN_HANDLE_NONE; }
bool ble_nus_ready(void) { return connHandle != BLE_HS_CONN_HANDLE_NONE && txNotify; }

void ble_nus_write(const uint8_t *data, size_t len) {
  uint16_t ch = connHandle;
  if (ch == BLE_HS_CONN_HANDLE_NONE || !txNotify) return;
  size_t chunk = mtu > 3 ? mtu - 3 : 20;
  if (chunk > 180) chunk = 180;
  while (len > 0) {
    size_t n = len < chunk ? len : chunk;
    for (int tries = 0; tries < 20; tries++) {  // out of mbufs = wait for the radio to drain
      struct os_mbuf *om = ble_hs_mbuf_from_flat(data, n);
      int rc = om ? ble_gatts_notify_custom(ch, txHandle, om) : BLE_HS_ENOMEM;
      if (rc == 0) break;
      if (rc != BLE_HS_ENOMEM) { ESP_LOGW(TAG, "notify rc=%d len=%u", rc, (unsigned)n); return; }
      if (tries == 19) ESP_LOGW(TAG, "notify dropped (no mbufs) len=%u", (unsigned)n);
      vTaskDelay(pdMS_TO_TICKS(5));
    }
    data += n;
    len -= n;
  }
}

void ble_nus_bas_set(uint8_t pct) {
  basValue = pct;
  if (connHandle != BLE_HS_CONN_HANDLE_NONE) ble_gatts_chr_updated(basHandle);
}
