' A bot whose program gives all JSON values back (Json_FreeAll) and makes its
' own: they are not freed by the next turn or the next request, and the events
' of a webhook that wait still come. The events of a webhook and of
' LineFakeEvent are the same to the program.
'$IMPORT:'linebot'
$CONSOLE:ONLY
'$INCLUDE:'client.bi'
DIM body AS STRING, i AS LONG, mine AS INTEGER, t AS DOUBLE
LineRecord: LineSecret "s"
FOR i = 1 TO 4
    IF i > 1 THEN body = body + ", "
    body = body + Quoted("{'type':'message', 'webhookEventId':'w" + LTRIM$(STR$(i)) + "','message':{'type':'text','text':'/n " + LTRIM$(STR$(i)) + "'}}")
NEXT
body = Quoted("{'events': [") + body + ", 5, null]}"
RANDOMIZE TIMER
LineWebhook 20000 + INT(RND * 12000) ' below the ports that systems reserve
AskBody "POST", "/callback", body, "X-Line-Signature: " + LineSignature(body) + CHR$(13) + CHR$(10)
LineFakeText "/n 5"
PRINT "fake "; LinePoll; LineArgs
LineReply "a": PRINT "answer ["; LineAnswerField("x"); "]"
Json_FreeAll
mine = Json_Parse("[[[[1,2],3],4],5]")
t = TIMER
' two events of the webhook, then its answer: it may come late, so no event is
' taken while it is waited for
DO UNTIL turns = 2 OR ABS(TIMER - t) > 20
    IF LineCheck THEN Turn mine: turns = turns + 1
    dummy = Pump
LOOP
DO UNTIL Pump OR ABS(TIMER - t) > 20: _DELAY 0.001: LOOP
Show 1, ""
DO WHILE LineCheck: Turn mine: LOOP
PRINT "own value: "; Json_Stringify(mine)
SYSTEM

SUB Turn (mine AS INTEGER)
    PRINT "event ["; LineEvent; "] "; LineCommand("n"); " "; LineArgs; " "; LineEventId; " "; LineEventJson
    IF LineArgs <> "2" THEN EXIT SUB
    LineReply "b"
    Json_FreeAll
    mine = Json_Parse(Quoted("{'a':[1,2,3],'b':[4,5,[6,7]]}"))
END SUB

FUNCTION Quoted$ (s AS STRING)
    DIM i AS LONG, r AS STRING
    r = s
    FOR i = 1 TO LEN(r)
        IF MID$(r, i, 1) = "'" THEN MID$(r, i, 1) = CHR$(34)
    NEXT
    Quoted$ = r
END FUNCTION
'$INCLUDE:'client.bm'
