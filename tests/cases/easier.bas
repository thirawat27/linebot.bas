' JSON written with ' for ", and calls that lose work say so.
'$IMPORT:'linebot'
$CONSOLE:ONLY
LineRecord
LineReply "outside a turn"
PRINT "reply:"; LineOk; LineStatus; LineRecorded; " "; LineError
FOR i = 1 TO 6: LineAddText "m" + LTRIM$(STR$(i)): NEXT
PRINT "message 6: "; LineError
LinePush "U1"
PRINT "sent:"; LineOk; " "; LineError
PRINT LineRecordedBody(LineRecorded)
FOR i = 1 TO 14: LineQuickReply "q": NEXT
LinePush "U1", "pick one"
PRINT "sent:"; LineOk; " "; LineError
LinePush "U1", "next"
PRINT "next:"; LineOk; " ["; LineError; "]"
LineQuickReply "lost": LinePush "U1"
PRINT "no message:"; LineOk; " "; LineError

LineFakeEvent "{'type':'message','replyToken':'r','message':{'type':'text','text':'it\'s " + CHR$(34) + "so" + CHR$(34) + "'}}"
DO WHILE LinePoll
    PRINT LineText
    LineAddFlex "Menu", "{'type':'bubble','body':{'type':'text','text':'Today\'s menu'}}"
    LineAddJson " {'type':'text','text':'a'}"
    LineReply
    PRINT LineOk; LineRecordedBody(LineRecorded)
LOOP
LineFakeReply "{'message':'it\'s wrong'}", 400
r$ = LineCall("post", "/x", "[{'a':1}]")
PRINT LineRecordedBody(LineRecorded); LineStatus; LineError
LineFakeReply "{'a':1}" ' the bytes of a file stay as they are
PRINT LineContent("7")
SYSTEM
