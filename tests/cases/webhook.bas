' The webhook on webnest: requests to /callback are read only with the right
' X-Line-Signature; their events come one per turn; the replies are kept in
' record mode. A test client in the same program sends the requests.
'$IMPORT:'linebot'
$CONSOLE:ONLY
'$INCLUDE:'client.bi'
DIM SHARED q AS STRING
q = CHR$(34)
LineRecord
LineToken "TEST-ACCESS-TOKEN"
LineSecret "0123456789abcdef0123456789abcdef"
LineWebhook 18473
e1$ = "{'type':'message','replyToken':'rt1','source':{'type':'user','userId':'U1'},'timestamp':1,'mode':'active','webhookEventId':'w1','deliveryContext':{'isRedelivery':false},'message':{'id':'m1','type':'text','text':'/Start now please'}}"
e2$ = "{'type':'message','replyToken':'rt2','source':{'type':'group','groupId':'G9','userId':'U2'},'timestamp':2,'message':{'id':'m2','type':'text','text':'hi'}}"
e3$ = "{'type':'message','replyToken':'rt3','source':{'type':'user','userId':'U1'},'timestamp':3,'message':{'id':'m3','type':'sticker','packageId':'446','stickerId':'1988'}}"
e4$ = "{'type':'postback','replyToken':'rt4','source':{'type':'room','roomId':'R5','userId':'U3'},'timestamp':4,'postback':{'data':'action=buy&item=7'},'deliveryContext':{'isRedelivery':true}}"
e5$ = "{'type':'follow','replyToken':'rt5','source':{'type':'user','userId':'U4'},'timestamp':5}"
e6$ = "{'type':'message','replyToken':'rt6','source':{'type':'user','userId':'U1'},'timestamp':6,'message':{'id':'m6','type':'image','contentProvider':{'type':'line'}}}"
good$ = J("{'destination':'Ubot','events':[" + e1$ + "," + e2$ + "," + e3$ + "]}")
good2$ = J("{'destination':'Ubot','events':[" + e4$ + "," + e5$ + "," + e6$ + "]}")
verify$ = J("{'destination':'Ubot','events':[]}")
Post "/callback", good$, LineSignature(good$)
Post "/callback", good$, LineSignature(good$ + "x")
Post "/callback", good$, ""
AskGet "/callback"
Post "/other", good$, LineSignature(good$)
Post "/callback", verify$, LineSignature(verify$)
Post "/callback", good2$, LineSignature(good2$)
DO
    IF LineCheck THEN Handle
LOOP UNTIL Pump
DO WHILE LineCheck
    Handle
LOOP
ShowAll "content-type"
PRINT "refused:"; LineRefused; " served:"; WebServed
LineStop
PRINT "after stop:"; LinePoll
FOR i = 1 TO LineRecorded
    PRINT LineRecordedMethod(i); " "; LineRecordedUrl(i); " ["; Lines(LineRecordedHeaders(i)); "]"
    PRINT "   "; LineRecordedBody(i)
NEXT
SYSTEM

SUB Handle
    PRINT LineEvent; " "; LineMessageType; " user="; LineUser; " group="; LineGroup; " to="; LineTo; " token="; LineReplyToken; " redelivery:"; LineIsRedelivery
    PRINT "   text=["; LineText; "] command=["; LineCommandName; "] args=["; LineArgs; "] postback=["; LinePostbackData; "]"
    IF LineCommand("start") THEN LineReply "Welcome!"
    IF LineText = "hi" THEN LineAddSticker "446", "1988": LineReply "Hello, group!"
    IF LineMessageType = "sticker" THEN PRINT "   sticker "; LinePackageId; "/"; LineStickerId
    IF LinePostback("action=buy&item=7") THEN LineReply "Bought item 7"
    IF LinePostback("") THEN PRINT "   a postback"
    IF LineEvent = "follow" THEN LinePush LineUser, "Thanks for adding me"
    IF LineMessageType = "image" THEN PRINT "   image "; LineMessageId; " "; LineField("message.contentProvider.type")
END SUB

' Sends a POST with a body and an X-Line-Signature ("" sends none).
SUB Post (path AS STRING, content AS STRING, sig AS STRING)
    DIM extra AS STRING
    extra = "Content-Type: application/json" + CHR$(13) + CHR$(10)
    IF sig <> "" THEN extra = extra + "X-Line-Signature: " + sig + CHR$(13) + CHR$(10)
    AskBody "POST", path, content, extra
END SUB

' JSON text written with ' for ".
FUNCTION J$ (s AS STRING)
    DIM i AS LONG, r AS STRING
    r = s
    FOR i = 1 TO LEN(r)
        IF MID$(r, i, 1) = "'" THEN MID$(r, i, 1) = CHR$(34)
    NEXT
    J$ = r
END FUNCTION

' Header lines joined with " | ".
FUNCTION Lines$ (s AS STRING)
    DIM i AS LONG, r AS STRING
    FOR i = 1 TO LEN(s)
        IF MID$(s, i, 1) = CHR$(10) THEN r = r + " | " ELSE r = r + MID$(s, i, 1)
    NEXT
    Lines$ = r
END FUNCTION
'$INCLUDE:'client.bm'
