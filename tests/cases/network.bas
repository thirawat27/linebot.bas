' Over real HTTP: a second copy of this program plays the Messaging API on
' 127.0.0.1, and the bot talks to it with LineApiBase: the Bearer token, a
' reply, a profile, a push that fails with the API's error message.
'$IMPORT:'linebot'
$CONSOLE:ONLY
'$INCLUDE:'fakeserver.bi'
DIM SHARED port AS LONG
IF LEFT$(COMMAND$, 6) = "serve " THEN port = VAL(MID$(COMMAND$, 7)): Serve: SYSTEM
port = FsStart
base$ = "http://127.0.0.1:" + LTRIM$(STR$(port))
LineApiBase base$
LineToken "NET-TOKEN"
LineFakeEvent J("{'type':'message','replyToken':'rt9','source':{'type':'user','userId':'U77'},'message':{'id':'1','type':'text','text':'/hello'}}")
DO WHILE LinePoll
    IF LineCommand("hello") THEN
        n$ = LineDisplayName(LineUser)
        LineQuickReply "Again", "/hello"
        LineReply "Hello, " + n$ + "!"
        PRINT "reply:"; LineOk; LineStatus
        LinePush "Unknown", "hi"
        PRINT "push:"; LineOk; LineStatus; " "; LineError
    END IF
LOOP
r$ = Http_Get(base$ + "/quit")
FsShowLog
SYSTEM

' The fake Messaging API.
SUB Serve
    DIM idle AS DOUBLE, p AS STRING
    FsListen port
    idle = TIMER
    DO
        IF FsPoll THEN
            idle = TIMER
            p = FsPath
            IF p = "/v2/bot/profile/U77" THEN
                FsReply 200, J("{'userId':'U77','displayName':'Somchai','language':'th'}")
            ELSEIF p = "/v2/bot/message/reply" THEN
                FsReply 200, J("{'sentMessages':[{'id':'461230966842064897','quoteToken':'x'}]}")
            ELSEIF p = "/v2/bot/message/push" THEN
                FsReply 400, J("{'message':'Failed to send messages'}")
            ELSEIF p = "/quit" THEN
                FsReply 200, "{}"
                EXIT DO
            ELSE
                FsReply 404, J("{'message':'Not found'}")
            END IF
        END IF
        IF TIMER - idle > 20 OR TIMER < idle THEN EXIT DO
        _DELAY 0.002
    LOOP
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
'$INCLUDE:'fakeserver.bm'
