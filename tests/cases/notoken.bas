' Without a channel access token nothing is asked: a send says so in
' LineError. The webhook still takes events: the loop says it once and goes on.
'$IMPORT:'linebot'
$CONSOLE:ONLY
LineApiBase "http://127.0.0.1:9": LineDataBase "http://127.0.0.1:9"
LinePush "U1", "hello"
PRINT "push:"; LineOk; LineStatus; " "; LineError
b$ = LineContent("7")
PRINT "content:"; LineOk; " "; LineError
LineSecret "secret"
LineWebhook 18475
FOR i = 1 TO 3: dummy = LineCheck: NEXT
LineFakeEvent "{'type':'follow'}"
DO WHILE LinePoll: PRINT LineEvent: LineStop: LOOP
SYSTEM
