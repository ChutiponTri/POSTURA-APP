import asyncio, sys, time
from bleak import BleakScanner, BleakClient

TX = "6e400003-b5a3-f393-e0a9-e50e24dcca9e"
DUR = float(sys.argv[1]) if len(sys.argv) > 1 else 8

async def sniff(dev):
    print(f"\n=== {dev.name} {dev.address}")
    async with BleakClient(dev, timeout=20) as c:
        print("MTU", c.mtu_size)
        for s in c.services:
            print("svc", s.uuid, s.description)
            for ch in s.characteristics:
                print("   ch", ch.uuid, ch.properties)
        pkts = []
        t0 = time.time()
        def cb(_, data: bytearray):
            pkts.append((time.time() - t0, bytes(data)))
        await c.start_notify(TX, cb)
        await asyncio.sleep(DUR)
        await c.stop_notify(TX)
    print(f"{len(pkts)} notifications in {DUR}s")
    for t, d in pkts[:25]:
        print(f"{t:6.3f} len={len(d):3d} hex={d.hex()[:80]} txt={d!r}"[:220])
    joined = b"".join(d for _, d in pkts)
    lines = joined.split(b"\r\n")
    print("--- reassembled lines (first 15):")
    for l in lines[:15]:
        print(repr(l))
    print("total lines", len(lines))

async def main():
    devs = await BleakScanner.discover(timeout=8)
    targets = [d for d in devs if d.name and "SmartHealth" in d.name]
    print("found:", [(d.name, d.address) for d in targets])
    for d in targets:
        try:
            await sniff(d)
        except Exception as e:
            print("ERR", d.name, e)

asyncio.run(main())
