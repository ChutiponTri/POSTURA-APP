#ifndef _COMM_H_
#define _COMM_H_

#include "pendant_port.h"
#include <stdint.h>
#include <stddef.h>

// Function Declaration
void comm_task(void *pvParam);      // drains the TX queue to BLE notifications
bool txSend(const uint8_t *data, uint8_t len);  // queue a binary packet (≤ 20 B); false if full / no phone
void command_task(void *pvParam);   // executes ASCII commands from BLE RX / USB serial
typedef enum { CMD_SRC_BLE, CMD_SRC_SERIAL } CmdSource;
void comm_init(void);               // create queues (call before tasks / BLE start)
void commandFeed(CmdSource src, const char *data, size_t len, bool endOfMessage);
void reply(const char *fmt, ...);   // ASCII line to BLE TX + USB serial

#endif
