data = 0
## sensor -> signal -> adc -> MCU -> ข้อมูล
## สมัยใหม่ ยุบรวม 3 ตัวแรก
## digital sensor (COMM) -> MCU -> ข้อมูล

# ช้า
## software polling ประกอบด้วย loop -> read -> ใช้ 
## โดยมีดีเลย์คอยกำกับ แต่ปัญหาคือมีเวลา process ด้วย
## อ่านแล้วถึงทำ

# เร็ว
## 1) FIFO อ่านที่เขียนก่อน -- เขียนไว้ในกล่องเมม แล้วค่อยมาอ่านเก็บออกไปจากกล่อง
## challenge คือ อ่านให้ทันก่อนเมมจะเต็ม -- รู้ได้ไง ก็คือ sample rate
## ทุก 1/Sample rate จะมีการเขียน 1 ครั้งลงใน FIFO 
## เมื่อกี๊ดู Sample rate = 416 HZ --> FIFO มี 8 kByte
## เอาทุกอย่างในหน่วยความจำ เป็น 1000/2 เพราะเป็น 2 Byte
## 16 Bit เป็น 2 Byte
## ทุก 1 วินาที จะเกิด 500 กว่าๆค่า 
## ถ้าอ่าน 100 ค่า แปลว่า ใน 1 วินาที ต้องอ่านมากกว่า 6 ครั้ง เป็นอย่างน้อย เพื่อไม่ให้พื้นที่เต็ม
## if FIFO ok


# แบบเดิม --> Polling ธรรมดา
## 1)อ่านแล้วทำ 2)แล้วจะบอกว่าได้เท่าไหร่ 3)Return

### สิ่งคำคัญ คือ loop - read - delay 


# Zone 100 ms
## loop if Tnow - Tpast >= (Delta T)
##           read
##      delay(1) 

# Zone 10 ms with FIFO
## ถึงไม่ทำอะไร ข้อมูลก็จะวิ่งเข้า FIFO
## Read แล้วจะได้คำตอบทันที
## loop if FIFO ok 
##          read -> buf
##          if data >= N
##              process
## ในหน่วยประมวลผลจะมี timer interrupt -> เหมือนเป็นนาฬิกาปลุก ครบ 10 แล้วค่อยทำ
## ตั้ง timer interrupt ให้ทำงานทุก 1 ms
## if FIFO ok
##       read -> buf
##        N+1


# ในบางงาน ข้อมูลส่วนใหญ่ไม่สน จะให้ตรวจสอบแค่ขยับเมื่อไหร่
## เมื่อมีการ interrupt ก็ให้ loop N ครั้ง
## loop หลัก if ขยับ

# ข้อมูลมี 6 ชุด ชุดละ 5 byte ->  5x6 = 30 byte/บรรทัด
# ข้อมูลแปลงเป็น bit -> 30x8 = 240 bit/บรรทัด
# ข้อมูล 115200 / 240 = 480 บรรทัดต่อวินาที 



import serial
import time

ser = serial.Serial("COM3", 115200)
list_A = []

while len(list_A) <= 1000:
    line = ser.readline()
    list_A.append(line)
    print(line)


