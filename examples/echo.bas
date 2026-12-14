' A LINE bot that says back text, answers stickers with a sticker, and shows
' a menu of quick replies and a Flex card on /menu.
'   set LINE_TOKEN=...      (Messaging API tab: channel access token)
'   set LINE_SECRET=...     (Basic settings tab: channel secret)
'   qb run examples/echo.bas
' Then make https://your-host/callback reach port 8080 (a reverse proxy or a
' tunnel with a certificate) and set it as the Webhook URL of the channel.
'$IMPORT:'linebot'
'$IMPORT:'sys'
$CONSOLE:ONLY

LineToken Sys_Env("LINE_TOKEN")
LineSecret Sys_Env("LINE_SECRET")
IF Sys_Env("LINE_TOKEN") = "" OR Sys_Env("LINE_SECRET") = "" THEN PRINT "Set LINE_TOKEN and LINE_SECRET first.": SYSTEM 1
LineWebhook 8080
PRINT "Waiting for LINE on http://localhost:8080/callback. Ctrl+C ends it."

q$ = CHR$(34)
DO WHILE LinePoll
    PRINT LineEvent; " "; LineMessageType; " "; LineText
    IF LineEvent = "follow" THEN LineReply "Thanks for adding me! Send /menu."
    IF LineCommand("menu") THEN
        card$ = "{" + q$ + "type" + q$ + ":" + q$ + "bubble" + q$ + "," + q$ + "body" + q$ + ":{" + q$ + "type" + q$ + ":" + q$ + "box" + q$ + "," + q$ + "layout" + q$ + ":" + q$ + "vertical" + q$ + "," + q$ + "contents" + q$ + ":[{" + q$ + "type" + q$ + ":" + q$ + "text" + q$ + "," + q$ + "text" + q$ + ":" + q$ + "Today's menu" + q$ + "," + q$ + "weight" + q$ + ":" + q$ + "bold" + q$ + "}]}}"
        LineAddFlex "Today's menu", card$
        LineQuickReply "Coffee", "I'd like coffee"
        LineQuickReply "Tea", "I'd like tea"
        LineQuickPostback "Nothing", "none", "No thanks"
        LineReply
    ELSEIF LinePostback("none") THEN
        LineReply "Maybe next time."
    ELSEIF LineMessageType = "sticker" THEN
        LineAddSticker "446", "1988"
        LineReply
    ELSEIF LineText <> "" THEN
        LineReply LineText
    END IF
LOOP
