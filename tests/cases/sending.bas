' Messages and sends: text with JSON escapes, stickers, images, Flex, quick
' replies, reply, push, multicast, broadcast, profiles, content, raw calls
' and errors, in record mode with LineFakeEvent (no network, no webhook).
'$IMPORT:'linebot'
'$IMPORT:'json'
$CONSOLE:ONLY
q$ = CHR$(34)
LineRecord
LineToken "TEST-ACCESS-TOKEN"
LineApiBase "http://127.0.0.1:9/"
LineDataBase "http://127.0.0.1:9/data/"
LineFakeEvent "{" + q$ + "type" + q$ + ":" + q$ + "message" + q$ + "," + q$ + "replyToken" + q$ + ":" + q$ + "rt1" + q$ + "," + q$ + "source" + q$ + ":{" + q$ + "type" + q$ + ":" + q$ + "user" + q$ + "," + q$ + "userId" + q$ + ":" + q$ + "U1" + q$ + "}," + q$ + "message" + q$ + ":{" + q$ + "id" + q$ + ":" + q$ + "m1" + q$ + "," + q$ + "type" + q$ + ":" + q$ + "text" + q$ + "," + q$ + "text" + q$ + ":" + q$ + "/menu" + q$ + "}}"
DO WHILE LinePoll
    PRINT "event "; LineEvent; " "; LineText; " from "; LineDisplayName(LineUser)
    IF LineCommand("menu") THEN
        LineAddImage "https://example.com/menu.jpg"
        LineQuickReply "Coffee"
        LineQuickReply "Tea", "I want tea"
        LineQuickPostback "Cancel", "cancel", "No thanks"
        LineQuickPostback "Later", "later"
        LineReply "He said " + q$ + "hi" + q$ + " \ " + CHR$(10) + "ไทย"
    END IF
LOOP
bubble$ = "{" + q$ + "type" + q$ + ":" + q$ + "bubble" + q$ + "," + q$ + "body" + q$ + ":{" + q$ + "type" + q$ + ":" + q$ + "box" + q$ + "," + q$ + "layout" + q$ + ":" + q$ + "vertical" + q$ + "," + q$ + "contents" + q$ + ":[{" + q$ + "type" + q$ + ":" + q$ + "text" + q$ + "," + q$ + "text" + q$ + ":" + q$ + "Order #7" + q$ + "}]}}"
LineAddFlex "Your order", bubble$
LineAddImage "https://example.com/big.jpg", "https://example.com/small.jpg"
LinePush "Uabc"
LineMulticast "U1, U2" + CHR$(10) + "U3,,", "news"
LineAddSticker "11537", "52002734"
LineBroadcast
FOR i = 1 TO 7: LineAddText "n" + LTRIM$(STR$(i)): NEXT
FOR i = 1 TO 14: LineQuickReply "q" + LTRIM$(STR$(i)): NEXT
LinePush "Uabc"
LinePush "Uabc"
PRINT "nothing to send: "; LineRecorded
LineAddJson "{" + q$ + "type" + q$ + ":" + q$ + "location" + q$ + "," + q$ + "title" + q$ + ":" + q$ + "Here" + q$ + "," + q$ + "address" + q$ + ":" + q$ + "Bangkok" + q$ + "," + q$ + "latitude" + q$ + ":13.75," + q$ + "longitude" + q$ + ":100.5}"
LinePush "Cgroup"
c$ = LineContent("m9")
PRINT "content ["; c$; "]"; LineOk
r$ = LineCall("get", "/v2/bot/info", "")
PRINT "raw "; r$; LineStatus
LineFakeReply "{" + q$ + "message" + q$ + ":" + q$ + "The request body has 1 error(s)" + q$ + "," + q$ + "details" + q$ + ":[{" + q$ + "message" + q$ + ":" + q$ + "May not be empty" + q$ + "," + q$ + "property" + q$ + ":" + q$ + "messages[0].text" + q$ + "}]}", 400
LinePush "Uabc", " "
PRINT "error:"; LineOk; LineStatus; " "; LineError
LineFakeReply "{" + q$ + "message" + q$ + ":" + q$ + "Invalid reply token" + q$ + "}", 400
LineReply "late"
PRINT "error:"; LineOk; LineStatus; " "; LineError
LineFakeReply "", -1
LinePush "Uabc", "x"
PRINT "no answer:"; LineOk; LineStatus; " "; LineError
PRINT "name of nobody: ["; LineDisplayName("") + "]"
FOR i = 1 TO LineRecorded
    b$ = LineRecordedBody(i)
    ok$ = ""
    IF b$ <> "" THEN
        h = Json_Parse(b$)
        IF h = 0 THEN ok$ = " NOT JSON" ELSE Json_Free h
    END IF
    PRINT LineRecordedMethod(i); " "; LineRecordedUrl(i); ok$
    IF b$ <> "" THEN PRINT "   "; b$
NEXT
SYSTEM
