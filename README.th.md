# linebot

บอต LINE สำหรับ [QBNex](https://github.com/thirawat27/QBNex) ด้วยคำสั่ง BASIC ธรรมดา ทั้ง webhook
ที่ตรวจลายเซ็นของทุกคำขอ event ในลูป และการตอบกลับ push, multicast และ broadcast ของข้อความ
สติกเกอร์ รูปภาพ วิดีโอ ปุ่ม carousel Flex message และ quick reply รวมถึง rich menu และการคุยเป็นขั้นตอน เขียนด้วยภาษา QBNex ล้วนบน LINE Messaging API และ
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
| [shop](examples/shop.bas) | ร้านกาแฟที่ไม่ต้องมีโทเค็น มีการ์ดเมนู ปุ่มเลือกวันเวลา การคุยเป็นขั้นตอน ใบเสร็จที่มียอดเป็นตัวหนังสือ QR พร้อมเพย์สำหรับจ่ายเงิน และ rich menu (ใช้ร่วมกับ [siamtext](https://github.com/thirawat27/siamtext) และ [codemark](https://github.com/thirawat27/codemark)) |
| [remind](examples/remind.bas) | ทักทายตอนเช้าทุกวันทำงาน และเตือนตามเวลาที่ผู้ใช้ขอ (ใช้ร่วมกับ [clockwork](https://github.com/thirawat27/clockwork) และ siamtext) |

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
| `LineMulticast "U1,U2,U3"[, text$]` | ส่งถึงผู้ใช้หลายคน กี่คนก็ได้ (แบ่งส่งครั้งละ 500 คน) |
| `LineNarrowcast [text$][, most]` | ส่งเฉพาะเพื่อนที่ตรงกับเงื่อนไข `LineTargetAge`, `LineTargetArea`, `LineTargetGender`, ... (โมดูล `linebot_admin`) |
| `LineBroadcast [text$]` | ส่งถึงเพื่อนทุกคนของบอต |
| `LineDisplayName(userId$)`, `LineContent(messageId$)` | ชื่อของผู้ใช้ และไบต์ของรูปหรือไฟล์ที่ผู้ใช้ส่งมา |

push, multicast, narrowcast และ broadcast นับรวมในโควตาข้อความรายเดือนของ channel
`LineCall(verb$, route$, json$)` เรียก route อื่นใดก็ได้ ส่วน `LineOk`, `LineError` และ `LineStatus`
บอกผลของคำขอล่าสุด

`LineRetry 3` ให้ส่งซ้ำเองเมื่อ LINE ไม่ว่างหรือไม่ตอบ โดยไม่มีใครได้ข้อความซ้ำ

## ปุ่ม การ์ด และใบเสร็จ

```basic
LineAddButtons "", "รับอะไรดี?"                  ' "" คือให้การแจ้งเตือนแสดงข้อความเดียวกัน
LineButton LineActionMessage("กาแฟ")
LineButton LineActionDate("จองโต๊ะ", "book", "datetime")   ' ได้ postback และ LinePostbackDate
LineReply

LineReceipt "ใบเสร็จ", "ร้านกาแฟ"
LineReceiptItem "ลาเต้ x2", "120.00"
LineReceiptTotal "120.00", "รวม"
LinePush customer$

LineFlex "โต๊ะ 4 ว่าง"                           ' หรือจัดหน้าเองทีละบรรทัด
LineFlexText "โต๊ะ 4", "bold xl #06C755"
LineFlexRow "จำนวนคน", "2"
LineFlexFooter
LineFlexButton LineActionPostback("จอง", "table=4"), "primary"
LinePush customer$
```

ยังมี `LineAddCarousel`, `LineAddConfirm`, `LineAddImagemap`, `LineCard`, `LineMenu`, `LineAddVideo`,
`LineAddLocation`, การกล่าวถึงคน (`LineMention`), การอ้างข้อความ (`LineQuote`), อีโมจิ (`LineEmoji`) และการส่งแบบเงียบ (`LineSilent`)

## การคุยเป็นขั้นตอน

```basic
IF LineStep = "name" THEN
    LineSetStep "": LineReply "สวัสดีคุณ" + LineText
ELSEIF LineCommand("start") THEN
    LineSetStep "name": LineReply "ชื่ออะไรครับ?"
END IF
```

ผู้ใช้แต่ละคนมีขั้นตอนของตัวเอง `LineRemember` และ `LineRecall` ใช้เก็บและอ่านค่าอื่น ข้อมูลอยู่ตราบเท่าที่โปรแกรมยังทำงาน

## Rich menu

```basic
'$IMPORT:'linebot_admin'
...
LineRichMenu "main", "เมนู", 2500, 843
LineRichGrid 2, 1
LineRichButton LineActionMessage("สั่งซื้อ")
LineRichButton LineActionLink("แผนที่", "https://example.com/map")
id$ = LineRichMenuCreate("menu.png")
IF LineOk THEN LineRichMenuDefault id$
```

rich menu, narrowcast, จำนวนข้อความและเพื่อน (`LineQuota`, `LineFollowerCount`) และที่อยู่ webhook ที่ตั้งไว้กับ LINE
(`LineSetWebhookUrl`) อยู่ในโมดูลแยก บอตอื่นจึงคอมไพล์เร็วขึ้น เมื่อนำเข้า `linebot_admin` จะได้ `linebot` มาครบด้วย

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

`LinePretend` คือโหมดบันทึกที่มี LINE จำลองขนาดเล็ก จำ rich menu, reply token และโควตาได้ ส่วน `LineFakeText "hi"`
คือผู้ใช้พิมพ์ข้อความเข้ามา

webhook ยังทำงานในโหมดบันทึก เทสต์ของแพ็กเกจนี้ส่งคำขอที่ลงลายเซ็นถูก (และผิด) เข้า webhook ผ่าน TCP
ในโปรแกรมเดียวกัน และรันบอตผ่าน HTTP จริงกับ Messaging API ปลอมบน `127.0.0.1` (`LineApiBase`) ด้วย
`LineHmacSha256` ตรวจกับชุดทดสอบของ RFC 4231

## ข้อจำกัด

- บอตทำงานทีละ event คำขอที่ส่งไป LINE จะรอจนได้คำตอบ นานที่สุด 30 วินาที (ห้านาทีสำหรับ `LineSaveContent` และรูปของ rich menu)
  webhook ที่เข้ามาระหว่างนั้นต้องรอ
- เซิร์ฟเวอร์รับได้เฉพาะ `http://` ใบรับรองต้องอยู่ที่ proxy หรือ tunnel ด้านหน้า
- ค่าที่ `LineRemember` และ `LineSetStep` เก็บไว้ และ event ที่ยังรออยู่ จะหายไปเมื่อโปรแกรมจบ
- LINE อาจส่ง event เดิมซ้ำ ดูได้จาก `LineIsRedelivery` ถ้ามีงานที่ห้ามทำซ้ำ ให้เก็บ `LineEventId` ไว้ตรวจ
- QBNex 2.7.0 และเก่ากว่า อ่าน webhook หรือคำตอบที่มีค่า JSON เกิน 32,767 ค่าไม่ได้
- audience, คูปอง, account link และ LINE Login ไม่มีคำสั่งเฉพาะ แต่ `LineCall` เรียกได้ทุก route ของ `api.line.me`
  ที่รับและตอบเป็น JSON

ทุกคำสั่งและฟังก์ชันอยู่ใน [docs/reference.md](docs/reference.md) และสิ่งที่เปลี่ยนแปลงอยู่ใน [CHANGELOG.md](CHANGELOG.md)

## สัญญาอนุญาต

MIT
