# pendant_core — firmware shared by all Postura pendants

Posture engine (`posture.cpp`, `cfgDefs[]` = the CFG table the app mirrors), commands + TX queue (`comm.cpp`),
settings blob (`config.cpp`), motor patterns (`vibe.cpp`), sensor loop + raw v1 packets (`sensor.cpp`), battery %.

Boards implement `include/pendant_board.h` + provide `pendant_port.h`:
- `XIAO/` — XIAO nRF52840 Sense, Arduino/Bluefruit (PlatformIO `lib_deps = symlink://../pendant_core`)
- `ESP32/` — XIAO ESP32-C6 + MPU-6050, ESP-IDF/NimBLE (sources added in `ESP32/src/CMakeLists.txt`)

Change behaviour here once; rebuild both boards. Docs: ../docs/POSTURE_ALERTS.md, ../docs/BLE_PROTOCOL.md.
