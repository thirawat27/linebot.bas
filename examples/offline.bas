' A bot without a token and without LINE: record mode makes up the events and
' shows the requests the bot would send.
'   qb run examples/offline.bas
'$IMPORT:'linebot'
$CONSOLE:ONLY

LineRecord
LineFakeEvent "{'type':'message','replyToken':'r1','source':{'type':'user','userId':'U1'},'message':{'type':'text','text':'/menu'}}"
LineFakeEvent "{'type':'message','replyToken':'r2','source':{'type':'user','userId':'U1'},'message':{'type':'text','text':'I\'d like tea'}}"

DO WHILE LinePoll
    PRINT "> "; LineText
    IF LineCommand("menu") THEN
        LineQuickReply "Coffee", "I'd like coffee"
        LineQuickReply "Tea", "I'd like tea"
        LineReply "What would you like?"
    ELSE
        LineReply "You said: " + LineText
    END IF
LOOP

PRINT
PRINT "What the bot sent:"
FOR i = 1 TO LineRecorded
    u$ = LineRecordedUrl(i)
    PRINT LineRecordedMethod(i); " "; MID$(u$, _INSTRREV(u$, "/") + 1); " "; LineRecordedBody(i)
NEXT
SYSTEM
