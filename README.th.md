# linebot

บอต LINE สำหรับ [QBNex](https://github.com/thirawat27/QBNex) ด้วยคำสั่ง BASIC ธรรมดา ทั้ง webhook
ที่ตรวจลายเซ็นของทุกคำขอ event ในลูป และการตอบกลับ push, multicast และ broadcast ของข้อความ
สติกเกอร์ รูปภาพ Flex message และ quick reply เขียนด้วยภาษา QBNex ล้วนบน LINE Messaging API และ
[webnest](https://github.com/thirawat27/webnest) ไม่มีไลบรารีภายนอก ใช้ได้เหมือนกันบน Windows, Linux และ macOS

[English](README.md)

```basic
'$IMPORT:'linebot'
'$IMPORT:'sys'
$CONSOLE:ONLY

LineToken Sys_Env("LINE_TOKEN")             ' channel access token
LineSecret Sys_Env("LINE_SECRET")           ' channel secret
LineWebhook 8080                            ' POST /callback

DO WHILE LinePoll
    IF LineEvent = "follow" THEN LineReply "ขอบคุณที่เพิ่มเพื่อน!"
    IF LineCommand("menu") THEN
        LineQuickReply "กาแฟ": LineQuickReply "ชา"
        LineReply "รับอะไรดี?"
    ELSEIF LineText <> "" THEN
        LineReply LineText
    END IF
LOOP
```

LINE ส่งทุก event ของบอต (ข้อความ สติกเกอร์ การแตะปุ่ม เพื่อนใหม่) มาที่ webhook ของบอต
`LineWebhook` เปิดเซิร์ฟเวอร์ webnest รอรับ `LinePoll` รอ event ถัดไป แล้วลูปทำงานหนึ่งรอบต่อหนึ่ง event
ไม่มี callback ไม่มี thread ไม่ต้องตั้งค่าอะไรอีก

ทุกคำขอที่เข้า webhook จะถูกตรวจก่อนอ่าน: `X-Line-Signature` ต้องตรงกับ HMAC-SHA256 ของ body
ด้วย channel secret คนอื่นจึงปลอมข้อความมาหลอกบอตไม่ได้ คำขอที่ไม่ผ่านได้คำตอบ `401`
และนับไว้ใน `LineRefused`

## ติดตั้ง

```sh
qbit install linebot            # จากทะเบียนกลาง พร้อม webnest
qbit install ./linebot          # หรือจากสำเนาของ repo นี้ (ติดตั้ง webnest ก่อน)
```

## สร้าง channel

ใน [LINE Developers console](https://developers.line.biz/console/) สร้าง channel แบบ Messaging API
คัดลอก channel secret (หน้า Basic settings) และออก channel access token (หน้า Messaging API)
เก็บทั้งสองไว้ในตัวแปรสภาพแวดล้อม ไม่ใส่ในซอร์สโค้ด LINE เรียกได้เฉพาะที่อยู่ `https://`
จึงต้องรันบอตหลัง reverse proxy ที่มีใบรับรอง หรือผ่าน tunnel แล้วตั้ง Webhook URL เป็น
`https://your-host/callback` เปิด Use webhook แล้วกด Verify (LINE ส่งรายการ event ว่างพร้อมลายเซ็นถูกต้อง
บอตตอบ 200) ถ้าให้บอตตอบแทน ควรปิดข้อความตอบกลับอัตโนมัติของบัญชีทางการ

## Showcase

ผลที่ [`offline`](examples/offline.bas) พิมพ์ออกมา ไม่ต้องมีโทเค็น โหมดบันทึกจะสร้างข้อความเข้าให้ และแสดงสิ่งที่บอตจะส่ง

```text
> /menu
> I'd like tea

What the bot sent:
POST reply {"replyToken":"r1","messages":[{"type":"text","text":"What would you like?","quickReply":{"items":[{"type":"action","action":{"type":"message","label":"Coffee","text":"I'd like coffee"}},{"type":"action","action":{"type":"message","label":"Tea","text":"I'd like tea"}}]}}]}
POST reply {"replyToken":"r2","messages":[{"type":"text","text":"You said: I'd like tea"}]}
```

## ตัวอย่าง

| | |
|---|---|
| [echo](examples/echo.bas) | พูดตามข้อความ ตอบสติกเกอร์ด้วยสติกเกอร์ และ `/menu` แสดงการ์ด Flex กับ quick reply |
| [notify](examples/notify.bas) | push ข้อความถึงผู้ใช้หนึ่งคน หรือ broadcast จากบรรทัดคำสั่ง (ไม่ต้องมี webhook) |
| [offline](examples/offline.bas) | บอตที่ไม่ต้องมีโทเค็น โหมดบันทึกแสดงสิ่งที่บอตจะส่ง |

## ลูป

| | |
|---|---|
| `DO WHILE LinePoll` ... `LOOP` | หนึ่งรอบต่อหนึ่ง event จบหลัง `LineStop` |
| `LineCheck` | -1 เมื่อมี event อยู่ตอนนี้ ไม่อย่างนั้นได้ 0 ทันที สำหรับลูปที่ทำอย่างอื่นด้วย |
| `LineStop` | จบลูปและปิดเซิร์ฟเวอร์ |

## ข้อมูลของ event

`LineEvent`, `LineMessageType`, `LineText`, `LineMessageId`, `LinePackageId`, `LineStickerId`,
`LineUser`, `LineGroup`, `LineTo` (กลุ่ม ไม่อย่างนั้นคือผู้ใช้ คือที่ที่ควร push คำตอบไป),
`LineReplyToken`, `LinePostback(data$)`, `LinePostbackData`, `LineCommand(name$)` (`/menu`),
`LineCommandName`, `LineArgs`, `LineIsRedelivery` และ `LineField(path$)` สำหรับฟิลด์อื่นใด
(`LineField("message.address")`)

## การส่ง

สร้างข้อความก่อน ได้สูงสุด 5 ข้อความ แล้วส่งออกไปพร้อมกัน:

```basic
LineAddSticker "446", "1988"
LineAddImage "https://example.com/photo.jpg"
LineAddFlex "รายการสั่งซื้อ", bubbleJson$       ' bubble หรือ carousel จาก Flex Message Simulator
LineQuickReply "ใช่"                           ' ปุ่ม quick reply อยู่ใต้ข้อความสุดท้าย
LineQuickPostback "ยกเลิก", "action=cancel", "ไม่เอาแล้ว"
LineReply "นี่ครับ"                             ' text$ คือข้อความตัวอักษรอีกหนึ่งข้อความ
```

| | |
|---|---|
| `LineReply [text$]` | ตอบ event ของรอบนี้ (ฟรี โทเค็นใช้ได้ครั้งเดียวภายในหนึ่งนาที) |
| `LinePush to$[, text$]` | ส่งถึงผู้ใช้ กลุ่ม หรือห้อง เมื่อไรก็ได้ |
| `LineMulticast "U1,U2,U3"[, text$]` | ส่งถึงผู้ใช้หลายคน |
| `LineBroadcast [text$]` | ส่งถึงเพื่อนทุกคนของบอต |
| `LineDisplayName(userId$)`, `LineContent(messageId$)` | ชื่อของผู้ใช้ และไบต์ของรูปหรือไฟล์ที่ผู้ใช้ส่งมา |

push, multicast และ broadcast นับรวมในโควตาข้อความรายเดือนของ channel
`LineCall(verb$, route$, json$)` เรียก route อื่นใดก็ได้ ส่วน `LineOk`, `LineError` และ `LineStatus`
บอกผลของคำขอล่าสุด

## ทดสอบและสาธิตด้วยโหมดบันทึก

```basic
LineRecord                                      ' ไม่มีคำขอใดออกไปที่ API
LineFakeEvent eventJson$                        ' event สำหรับลูป โดยไม่ต้องมี LINE
DO WHILE LinePoll
    IF LineText = "hi" THEN LineReply "สวัสดี!"
LOOP
PRINT LineRecordedUrl(1); " "; LineRecordedBody(1)
' https://api.line.me/v2/bot/message/reply {"replyToken":"...","messages":[{"type":"text","text":"สวัสดี!"}]}
```

webhook ยังทำงานในโหมดบันทึก เทสต์ของแพ็กเกจนี้ส่งคำขอที่ลงลายเซ็นถูก (และผิด) เข้า webhook ผ่าน TCP
ในโปรแกรมเดียวกัน และรันบอตผ่าน HTTP จริงกับ Messaging API ปลอมบน `127.0.0.1` (`LineApiBase`) ด้วย
`LineHmacSha256` ตรวจกับชุดทดสอบของ RFC 4231

ทุกคำสั่งและฟังก์ชันอยู่ใน [docs/reference.md](docs/reference.md)

## สัญญาอนุญาต

MIT
