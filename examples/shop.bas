' A coffee shop on LINE, without a token: a menu card, a date picker, a talk
' in steps, a receipt with the total in words, a PromptPay QR code to pay it and a
' rich menu, against the small LINE of LinePretend. For a real bot, put
' LineToken, LineSecret and LineWebhook in the place of LinePretend and the
' LineFake... lines, and base$ is its https:// address.
'   qbit install siamtext codemark
'   qb run examples/shop.bas
'$IMPORT:'linebot_admin'
'$IMPORT:'siamtext_numbers'
'$IMPORT:'codemark'
$CONSOLE:ONLY

LinePretend
base$ = "https://example.com"
IF NOT _DIREXISTS("qr") THEN MKDIR "qr": made = -1
WebFiles "/qr", "qr" ' the webhook server also gives the pictures of this folder

' the menu under the chat; LineRichMenuCreate("menu.png") gives it a picture
LineRichMenu "main", "Coffee shop", 1200, 405
LineRichGrid 2, 1
LineRichButton LineActionMessage("Menu", "/menu")
LineRichButton LineActionLink("Map", "https://example.com/map")
PRINT "Rich menu: "; LineRichMenuCreate; " right:"; LineOk

LineFakeText "/menu"
LineFakeText "Latte"
LineFakeText "Ann"
LineFakePostback "pickup", "2026-12-31T09:30"

DO WHILE LinePoll
    IF LineText <> "" THEN PRINT "> "; LineText
    IF LineCommand("menu") THEN
        LineMenu "Coffee shop"
        LineMenuItem "Latte", ThaiMoney(60), LineActionMessage("Latte")
        LineMenuItem "Green tea", ThaiMoney(45), LineActionMessage("Green tea")
        LineSetStep "drink"
        LineReply
    ELSEIF LineStep = "drink" THEN
        LineRemember "drink", LineText
        LineSetStep "name"
        LineQuote
        LineReply "What is your name?"
    ELSEIF LineStep = "name" THEN
        LineRemember "name", LineText
        LineSetStep "time"
        LineQuickAction LineActionDate("Choose a time", "pickup", "datetime")
        LineReply "When will you pick it up, " + LineRecall("name") + "?"
    ELSEIF LinePostback("pickup") THEN
        picked$ = LinePostbackDate ' 2026-12-31T09:30
        PRINT "> (picked "; picked$; ")"
        LineReceipt "Order", "Coffee shop", "For " + LineRecall("name") + ", " + LEFT$(picked$, 10) + " at " + MID$(picked$, 12)
        LineReceiptItem LineRecall("drink"), ThaiMoney(60)
        LineReceiptTotal ThaiMoney(60), "Total (" + BahtTextEnglish(60) + ")"
        ' the picture has a name nobody can guess
        file$ = LineNewRetryKey + ".png"
        QrSavePng "qr/" + file$, PromptPayPayload("081-234-5678", 60)
        LineAddImage base$ + "/qr/" + file$
        LineReply "Scan it to pay."
        LineForget
        KILL "qr/" + file$ ' a real bot keeps it until the order is paid
    END IF
    PRINT "< "; LineOk; " "; LineRecordedBody(LineRecorded)
LOOP
IF made THEN RMDIR "qr"
PRINT "Messages used this month:"; LineQuotaUsed; "of"; LineQuota
SYSTEM
