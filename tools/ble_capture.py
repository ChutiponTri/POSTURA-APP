"""Capture NUS notifications from a SmartHealth sensor and analyse timing/structure.

Usage: .venv/bin/python -I tools/ble_capture.py [seconds] [device-name]
Writes recordings/cap_<timestamp>.json (gitignored) and prints the analysis.
"""
import asyncio, collections, json, math, pathlib, re, statistics as st, sys, time
from bleak import BleakClient, BleakScanner

TX = "6e400003-b5a3-f393-e0a9-e50e24dcca9e"
DUR = float(sys.argv[1]) if len(sys.argv) > 1 else 30
NAME = sys.argv[2] if len(sys.argv) > 2 else "SmartHealth-nRF52840"
OUT = pathlib.Path(__file__).resolve().parent.parent / "recordings"


async def capture():
    d = await BleakScanner.find_device_by_name(NAME, timeout=15)
    if not d:
        sys.exit(f"{NAME} not advertising (connected to another phone? asleep?)")
    async with BleakClient(d) as c:
        pk, t0 = [], time.monotonic()
        await c.start_notify(TX, lambda _, x: pk.append((time.monotonic() - t0, bytes(x))))
        await asyncio.sleep(DUR)
        await c.stop_notify(TX)
    return pk


LINE = re.compile(rb"AX,(-?[\d.]+),AY,(-?[\d.]+)(?:,AZ,?(-?[\d.]*))?")


def analyse(pk):
    gaps = [b[0] - a[0] for a, b in zip(pk, pk[1:])]
    print(f"packets {len(pk)} over {pk[-1][0]-pk[0][0]:.1f}s; lengths {dict(collections.Counter(len(b) for _, b in pk))}")
    print(f"packet gap ms min {min(gaps)*1e3:.0f} median {st.median(gaps)*1e3:.0f} max {max(gaps)*1e3:.0f}")
    pat, cur = collections.Counter(), []
    for _, b in pk:
        cur.append(len(b))
        if b.endswith(b"\r\n"):
            pat[tuple(cur)] += 1
            cur = []
    print("packets per line:", pat.most_common(5))
    stream = b"".join(b for _, b in pk)
    recs = LINE.findall(stream)  # robust to merged lines / missing chunks
    print(f"records {len(recs)} -> {len(recs)/(pk[-1][0]-pk[0][0]):.2f} Hz")
    ax = [float(r[0]) for r in recs]; ay = [float(r[1]) for r in recs]
    print(f"AX mean {st.mean(ax):+.3f} sd {st.pstdev(ax):.3f}  AY mean {st.mean(ay):+.3f} sd {st.pstdev(ay):.3f}")
    print("AZ fragments:", collections.Counter(r[2] for r in recs).most_common(4))
    az = [math.sqrt(max(0, 1 - x * x - y * y)) for x, y in zip(ax, ay)]
    print(f"|AZ| derived from AX,AY (static, 1 g): mean {st.mean(az):.3f}")


if __name__ == "__main__":
    pk = asyncio.run(capture())
    OUT.mkdir(exist_ok=True)
    f = OUT / f"cap_{time.strftime('%Y%m%d_%H%M%S')}.json"
    f.write_text(json.dumps([(t, b.hex()) for t, b in pk]))
    print("saved", f)
    analyse(pk)
