' An event that is not JSON is passed over and the ones after it still get
' their turn; quick reply buttons without a message do not go with the next.
'$IMPORT:'linebot'
$CONSOLE:ONLY
LineRecord
q$ = CHR$(34)
LineFakeEvent "{" + q$ + "type" + q$ + ":" + q$ + "follow" + q$ + "}"
LineFakeEvent "{oops"
LineFakeEvent ""
LineFakeEvent "{" + q$ + "type" + q$ + ":" + q$ + "join" + q$ + "}"
LineFakeEvent "not JSON"
DO WHILE LinePoll: PRINT "event: "; LineEvent: LOOP
PRINT "after the loop: ["; LineEventJson; "]"; LinePoll
LineFakeEvent "{oops"
LineFakeEvent "{" + q$ + "type" + q$ + ":" + q$ + "leave" + q$ + "}"
PRINT "LineCheck:"; LineCheck; " "; LineEvent
LineQuickReply "for Ann": LineReply
LineQuickReply "for Bo": LinePush "U2"
LineQuickReply "for Cy": LineMulticast "U3"
LineQuickReply "for all": LineBroadcast
PRINT "requests without a message:"; LineRecorded
LinePush "U1", "hello"
LineQuickReply "Yes": LinePush "U1", "sure?"
FOR i = 1 TO LineRecorded: PRINT LineRecordedBody(i): NEXT
SYSTEM
