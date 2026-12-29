"""Talk to the Postura pendant (XIAO firmware >= 0.2.0) over BLE from the laptop.

  .venv/bin/python -I tools/pendant.py                 # stream: decode binary v1 for 10 s, print rate/loss
  .venv/bin/python -I tools/pendant.py "INFO?" "BAT?"  # send commands, print replies (then stream 3 s)
  .venv/bin/python -I tools/pendant.py VIBSCAN         # buzz D0..D10 one by one (~25 s) to find the motor pin
  .venv/bin/python -I tools/pendant.py "VIBPIN 3" "VIB 300 2"

Options: --name PREFIX (default SmartHealth = first pendant found; SmartHealth-XIAO / SmartHealth-C6 to pick a board), --secs N (stream time after commands).
Commands: see docs/BLE_PROTOCOL.md ("Commands"); posture/alert parameters: docs/POSTURE_ALERTS.md.
  .venv/bin/python -I tools/pendant.py CAL "CFG slouch=15 grace=5" --secs 30   # then slouch and watch EVENTs
"""
import argparse, asyncio, struct, time
from bleak import BleakScanner, BleakClient

RX = "6e400002-b5a3-f393-e0a9-e50e24dcca9e"  # phone -> pendant
TX = "6e400003-b5a3-f393-e0a9-e50e24dcca9e"  # pendant -> phone (notify)


STATES = ["NOCAL", "GOOD", "WARN", "SLOUCH", "MOVING"]
EVENTS = {1: "ALERT", 2: "END", 3: "ACK", 4: "SNOOZE"}


def decode_posture(d: bytes):  # 14 B, d[0] == 0x81
    _, seq, pitch, roll, tilt, st, grace, bat, flags, alerts = struct.unpack("<BHhhHBBBBB", d)
    return dict(seq=seq, pitch=pitch / 10, roll=roll / 10, tilt=tilt / 10,
                state=STATES[st] if st < 5 else st, grace=None if grace == 255 else grace,
                bat=None if bat == 255 else bat, flags=flags, alerts=alerts)


def decode_event(d: bytes):  # 18 B, d[0] == 0x82
    _, eid, t, kind, n, dur, peak, flags, react, bat, st = struct.unpack("<BHIBBHhBHBB", d)
    return dict(id=eid, t=t, kind=EVENTS.get(kind, kind), n=n, dur_s=dur, peak=peak / 10,
                synced=bool(flags & 1), dismissed=bool(flags & 2),
                reaction_s=None if react == 0xFFFF else react)


def decode_v1(d: bytes):
    seq, ax, ay, az, gx, gy, gz, bat, flags = struct.unpack("<Hhhhhhh BB", d)
    return seq, ax / 1000, ay / 1000, az / 1000, gx / 10, gy / 10, gz / 10, bat, flags


async def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("commands", nargs="*")
    ap.add_argument("--name", default="SmartHealth")
    ap.add_argument("--secs", type=float, default=None)
    a = ap.parse_args()
    secs = a.secs if a.secs is not None else (3 if a.commands else 10)
    if any(c.upper().startswith("VIBSCAN") for c in a.commands):
        secs = max(secs, 26)

    print(f"scanning for {a.name}* ...")
    dev = await BleakScanner.find_device_by_filter(
        lambda d, _: bool(d.name and d.name.startswith(a.name)), timeout=10)
    if not dev:
        print("not found (is it on, advertising, not connected to the phone?)")
        return
    print(f"connecting {dev.name} {dev.address}")

    n, last_seq, lost, first_t, last = 0, None, 0, None, None
    nonlocal_posture = [None]
    text = bytearray()

    def on_tx(_, data: bytearray):
        nonlocal n, last_seq, lost, first_t, last, text
        d = bytes(data)
        if len(d) == 14 and d[0] == 0x81:
            nonlocal_posture[0] = decode_posture(d)
            return
        if len(d) == 18 and d[0] == 0x82:
            print("  EVENT", decode_event(d))
            return
        if len(d) == 16 and d[15] & 0x80:
            s = decode_v1(d)
            if last_seq is not None:
                gap = (s[0] - last_seq - 1) & 0xFFFF
                if 0 < gap < 1000:
                    lost += gap
            last_seq = s[0]
            n += 1
            first_t = first_t or time.time()
            last = s
            return
        text += d  # ASCII reply, may arrive in several pieces
        while b"\n" in text:
            line, _, rest = text.partition(b"\n")
            text = bytearray(rest)
            print("<", line.decode(errors="replace"))

    async with BleakClient(dev, timeout=20) as c:
        print("MTU", c.mtu_size)
        await c.start_notify(TX, on_tx)
        for cmd in a.commands:
            print(">", cmd)
            await c.write_gatt_char(RX, (cmd + "\n").encode(), response=False)
            await asyncio.sleep(0.4)
        t_end = time.time() + secs
        while time.time() < t_end:
            await asyncio.sleep(1)
            if last:
                seq, ax, ay, az, gx, gy, gz, bat, fl = last
                print(f"  seq={seq:5d} a=({ax:+.3f},{ay:+.3f},{az:+.3f}) g "
                      f"gyro=({gx:+6.1f},{gy:+6.1f},{gz:+6.1f}) dps bat={bat if bat != 255 else '?'} "
                      f"chg={fl & 1}")
            if nonlocal_posture[0]:
                p = nonlocal_posture[0]
                print(f"  posture {p['state']:6} pitch={p['pitch']:+5.1f} roll={p['roll']:+5.1f} "
                      f"tilt={p['tilt']:4.1f} grace={p['grace']} alerts={p['alerts']} flags={p['flags']:#04x}")
        await c.stop_notify(TX)

    if n and first_t:
        dt = time.time() - first_t
        print(f"{n} samples in {dt:.1f}s = {n / dt:.1f} Hz, lost {lost} "
              f"({100 * lost / max(1, n + lost):.1f}%)")


asyncio.run(main())
