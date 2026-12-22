' Many events at once, a bot that stops and starts again, and messages that
' are not there.
'$IMPORT:'linebot'
$CONSOLE:ONLY
LineRecord
' some are taken while others come, so the queue wraps around too
FOR i = 1 TO 50: Fake i: NEXT
FOR i = 1 TO 40: dummy = LinePoll: total& = total& + VAL(LineText): NEXT
FOR i = 51 TO 1000: Fake i: NEXT
n = 40: last = 40
DO WHILE LinePoll
    n = n + 1: total& = total& + VAL(LineText)
    IF VAL(LineText) <> last + 1 THEN PRINT "not in order: "; LineText
    last = VAL(LineText)
LOOP
PRINT "events:"; n; " sum:"; total&

Fake 1: Fake 2
n = 0
DO WHILE LinePoll: n = n + 1: LineStop: LOOP
PRINT "stopped after"; n; " then"; LinePoll
Fake 3
DO WHILE LinePoll: PRINT "again: "; LineText: LOOP

LineWebhook 18474
n = 0
Fake 4
LineStop
PRINT "stopped before the first turn:"; LinePoll
LineWebhook 18474
FOR i = 1 TO 2: IF LineCheck THEN PRINT "after a new LineWebhook: "; LineText
NEXT
LineStop: dummy = LinePoll

LineAddJson "": LineAddJson " " + CHR$(10): LineReply
PRINT "requests for empty messages:"; LineRecorded
q$ = CHR$(34)
LineAddJson "{" + q$ + "type" + q$ + ":" + q$ + "text" + q$ + "," + q$ + "text" + q$ + ":" + q$ + "a" + q$ + "}" + CHR$(10)
LineAddJson "": LineQuickReply "b"
LinePush "U1"
PRINT LineRecordedBody(1)
SYSTEM

SUB Fake (n AS LONG)
    DIM q AS STRING
    q = CHR$(34)
    LineFakeEvent "{" + q + "type" + q + ":" + q + "message" + q + "," + q + "message" + q + ":{" + q + "type" + q + ":" + q + "text" + q + "," + q + "text" + q + ":" + q + LTRIM$(STR$(n)) + q + "}}"
END SUB
