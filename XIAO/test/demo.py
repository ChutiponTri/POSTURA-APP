# Import necessary libraries
import platform               # Used to determine platform (e.g., Windows, Linux)
import logging                # For logging purposes
import asyncio                # To manage asynchronous operations
from bleak import BleakClient # A class from the bleak library for BLE communication
from bleak import _logger as logger  # Logger for bleak library
from bleak.uuids import uuid16_dict  # A dictionary containing commonly used UUIDs for BLE services
from functools import partial

# Define Nordic Uart Service (NUS) characteristic UUIDs
UART_TX_UUID = "6e400002-b5a3-f393-e0a9-e50e24dcca9e" #Nordic NUS characteristic for TX
UART_RX_UUID = "6e400003-b5a3-f393-e0a9-e50e24dcca9e" #Nordic NUS characteristic for RX

# Global flag to check for new data
dataFlag = False
listA = asyncio.Queue()
listB = asyncio.Queue()
# Notification handler function, prints received data and sets dataFlag to True

# Asynchronous function to run the BLE communication
async def run_func(address):
    # Establish BLE connection with the specified address
    async with BleakClient(address) as client:

        # Check if the BLE client is connected
        x = await client.is_connected()
        print("Connected: {0}".format(x))

        async def notification_handler(sender, data):
            print(data)
            data_temp = str(data, encoding="utf-8")
            data = list(map(float, data_temp.split(",")))
            listA.put_nowait(data)

        # Start notifying for data on the RX characteristic
        await client.start_notify(UART_RX_UUID, notification_handler)

        # Continuous loop for processing data
        while True : 
            await  asyncio.sleep(0)
                  
async def getget(address):
    task = [
        asyncio.create_task(run_func(address)),
    ]
    await asyncio.gather(*task)

async def async_main(address):
    try:
        await asyncio.wait_for(getget(address), 20)
    except:
        print(f"list A : {listA.qsize()}")

async def run(address):
    try:
        await asyncio.wait_for(run_func(address), 20)
        print(f"{listA.qsize()}")
    except asyncio.CancelledError:
        pass
    except asyncio.TimeoutError:
        pass
    
if __name__ == "__main__":

    #this is MAC of our BLE device
    address = (
        # "C5:68:02:33:6E:0D"                               # สำหรับตัวมีจอ
        "ff:09:aa:27:e2:e8"                              # สำหรับตัวเล็ก
        # 'E9:4E:84:50:75:6F'
    )

    loop = asyncio.get_event_loop()
    # loop.run_until_complete(run(address, loop))
    data = asyncio.run(async_main(address))