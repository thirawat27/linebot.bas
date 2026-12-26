' linebot with the other packages in one program, checked with qbtest: a
' PromptPay QR code (siamtext, codemark) that the webhook server gives to
' LINE, a push at a time of clockwork, and texts of webnest's helpers.
'$IMPORT:'linebot_admin'
'$IMPORT:'siamtext'
'$IMPORT:'codemark'
'$IMPORT:'clockwork'
'$IMPORT:'qbtest'
$CONSOLE:ONLY
'$INCLUDE:'client.bi'
DIM body AS STRING, png AS STRING, h AS INTEGER, t AS DOUBLE
TestTiming 0
LinePretend

Test "a receipt has the Thai date and amount"
    LineReceipt "ใบเสร็จ", "ร้านกาแฟ", ThaiDate("2026-12-31")
    LineReceiptTotal ThaiMoney(1234.5), BahtText(1234.5)
    LinePush "U1"
    body = LineRecordedBody(LineRecorded)
    ExpectContains body, "31 ธันวาคม 2569"
    ExpectContains body, "หนึ่งพันสองร้อยสามสิบสี่บาทห้าสิบสตางค์"
    h = Json_Parse(body)
    Expect h <> 0, "it is JSON"
    ExpectText Json_Str(h, "messages[0].altText"), "ใบเสร็จ ร้านกาแฟ"
    Json_Free h

Test "the webhook server gives the QR picture to LINE"
    IF NOT _DIREXISTS("qr") THEN MKDIR "qr"
    QrSavePng "qr/pay.png", PromptPayPayload("0812345678", 60)
    png = QrPng(PromptPayPayload("0812345678", 60))
    WebFiles "/qr", "qr"
    LineSecret "s"
    RANDOMIZE TIMER
    LineWebhook 20000 + INT(RND * 12000) ' below the ports that systems reserve
    AskGet "/qr/pay.png"
    AskGet "/qr/none.png"
    AskGet "/code/42" ' answered in the loop below, without a file
    t = TIMER
    DO UNTIL Pump OR ABS(TIMER - t) > 20
        IF LineCheck THEN
            Fail "no event was sent"
        ELSEIF Route("GET", "/code/:id") THEN
            Reply QrPng("order " + Param("id")), "image/png"
        END IF
        _DELAY 0.002
    LOOP
    ExpectStartsWith tcGot(1), "HTTP/1.1 200"
    ExpectContains tcGot(1), "Content-Type: image/png"
    Expect LEN(png) > 100 AND RIGHT$(tcGot(1), LEN(png)) = png, "the bytes of the picture"
    ExpectStartsWith tcGot(2), "HTTP/1.1 404"
    png = QrPng("order 42")
    Expect LEN(png) > 100 AND RIGHT$(tcGot(3), LEN(png)) = png, "the picture of the loop"
    LineStop
    ExpectEqual LinePoll, 0
    KILL "qr/pay.png": RMDIR "qr"

Test "a PNG of codemark goes to a rich menu"
    BarSavePng "bar.png", Code128Bars("LINE"), 1, 20
    LineRichMenu "m", "Menu", 800, 250
    ExpectText LineRichMenuCreate("bar.png"), "richmenu-1"
    Expect LineOk, "a PNG of codemark is taken as a PNG"
    KILL "bar.png"

Test "a job of clockwork pushes at its time"
    ClockSetTime "2026-12-31 08:00"
    Job "morning", "daily 08:30"
    Expect ClockWait
    Expect Due("morning")
    LineRetry 2, 0
    LineFakeReply "{'message':'busy'}", 500
    LinePush "U1", ThaiDate(ClockText(ClockNow, "date"), "full")
    Expect LineOk, "sent at the second try"
    ExpectContains LineRecordedBody(LineRecorded), "วันพฤหัสบดีที่ 31 ธันวาคม พ.ศ. 2569"

Test "every user has their own talk"
    LineFakeText "x", "U1": LineFakeText "x", "U2"
    Expect LinePoll
    LineSetStep "one"
    Expect LinePoll
    ExpectText LineStep, ""
    LineForget
    LineFakeText "x", "U1"
    Expect LinePoll
    ExpectText LineStep, "one"

Test "text for JSON and URLs is that of webnest"
    LinePush "U1", "a" + CHR$(34) + "\" + CHR$(1) + "ไทย"
    ExpectText LineRecordedBody(LineRecorded), "{" + JsonField("to", "U1") + "," + JsonPair("messages", "[{" + JsonField("type", "text") + "," + JsonField("text", "a" + CHR$(34) + "\" + CHR$(1) + "ไทย") + "}]") + "}"
    Expect LineProfile("a b/ค")
    ExpectEndsWith LineRecordedUrl(LineRecorded), "/v2/bot/profile/" + UrlEncode("a b/ค")

Test "a count that cannot be one is not taken over"
    LineFakeReply "{'count':99999999999}"
    ExpectEqual LineMemberCount("C1"), 0
    LineFakeReply "{'type':'limited','value':1000}"
    ExpectEqual LineQuota, 1000
    LineFakeReply "{'type':'none'}"
    ExpectEqual LineQuota, -1
TestDone
'$INCLUDE:'client.bm'
