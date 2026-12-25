' Multicasts in parts, retry keys, repeats and narrowcasts: what is sent.
'$IMPORT:'linebot_admin'
$CONSOLE:ONLY
LineRecord
PRINT "--- multicast"
u$ = "": FOR i = 1 TO 1001: u$ = u$ + "U" + LTRIM$(STR$(i)) + ",": NEXT
LineMulticast u$, "Hello": Say
PRINT "requests:"; LineRecorded; LineMulticastSent
FOR i = 1 TO 3
    b$ = LineRecordedBody(i)
    PRINT LEFT$(b$, 24); " ... "; MID$(b$, INSTR(b$, "]") - 7)
NEXT
LineFakeReply "{}": LineFakeReply Fault$("Failed to send messages"), 400
n = LineRecorded: LineMulticast u$, "Hello": Say: PRINT LineRecorded - n; LineMulticastSent
LineMulticast "", "x": PRINT LineRecordedBody(LineRecorded)
FOR i = 1 TO 6: LineAddText "x": NEXT
LineMulticast u$: Say

PRINT "--- repeats"
LineRetry 3, 0
Again 429, "The API rate limit has been exceeded. Try again later.", "push"
Again 429, "You have reached your monthly limit.", "push"
Again 500, "The request couldn't be processed.", "push"
Again 500, "The request couldn't be processed.", "reply"
Again 429, "The API rate limit has been exceeded. Try again later.", "reply"
Again -1, "", "push"
Again -1, "", "reply"
Again 400, "Failed to send messages", "push"
Again 503, "x", "profile"
FOR i = 1 TO 4: LineFakeReply Fault$("busy"), 429: NEXT
n = LineRecorded: LinePush "U1", "x": PRINT "always busy:"; LineRecorded - n;: Say
LineRetry 0
Again 500, "off", "push"
LineRetry -5, -1: Again 429, "off", "push"

PRINT "--- keys"
k$ = LineNewRetryKey: PRINT LEN(k$); k$ <> LineNewRetryKey
n = LineRecorded
LineRetryKey "123": LinePush "U1", "x": Say
LineRetryKey "zz3e4567-e89b-12d3-a456-426614174000": LinePush "U1", "x": Say
PRINT "requests:"; LineRecorded - n
LinePush "U1", "x": Say
LineFakeReply Fault$("The retry key is already accepted"), 409
LineRetryKey "123E4567-E89B-12D3-A456-426614174000": LinePush "U1", "x": PRINT LineStatus;: Say
LineFakeReply Fault$("conflict"), 409: LinePush "U1", "x": PRINT LineStatus;: Say

PRINT "--- narrowcast"
LineTargetGender "Female": LineTargetAge 20, 40: LineTargetArea "th_01, th_03": LineTargetPhone "ios": LineTargetFriendDays 0, 30
LineNarrowcast "New!", 100: Body
LineTargetAge 50: LineNarrowcast "x": Body
LineTargetAudience "5614991017776": LineTargetAudience "2": LineTargetExcept "3": LineNarrowcast "x": Body
LineTargetExcept "3": LineTargetExcept "4": LineSilent: LineNarrowcast "x": Body
LineTargetJson "{'type':'gender','oneOf':['male']}": LineNarrowcast "x": Body
LineNarrowcast "x", 5: Body
PRINT "requests:"; LineRecorded: n = LineRecorded
LineNarrowcast "x": Say
LineTargetGender "cat": LineNarrowcast "x": Say
LineTargetGender "male": LineTargetAge 21: LineNarrowcast "x": Say
LineTargetAge 40, 20: LineNarrowcast "x": Say
LineTargetAge 0: LineNarrowcast "x": Say
LineTargetArea "th_1": LineNarrowcast "x": Say
LineTargetArea " , ": LineNarrowcast "x": Say
LineTargetFriendDays 8: LineNarrowcast "x": Say
LineTargetAudience "my friends": LineNarrowcast "x": Say
FOR i = 1 TO 11: LineTargetAudience "7": NEXT
LineNarrowcast "x": Say
FOR i = 1 TO 11: LineTargetGender "male": NEXT
LineNarrowcast "x": Say
LineNarrowcast "x", -1: Say
PRINT "requests:"; LineRecorded - n
LineTargetGender "male": LineNarrowcast: PRINT "nothing to send:"; LineRecorded - n
SYSTEM

' One answer with an error, then a good one: how many requests were made?
SUB Again (st AS LONG, message AS STRING, how AS STRING)
    DIM n AS LONG
    IF st = -1 THEN LineFakeReply "", -1 ELSE LineFakeReply Fault$(message), st
    n = LineRecorded
    IF how = "push" THEN LinePush "U1", "x"
    IF how = "reply" THEN LineReply "x"
    IF how = "profile" THEN IF LineProfile("U1") THEN PRINT LineAnswerField("displayName"); " ";
    PRINT how; st; "requests:"; LineRecorded - n;
    Say
    DO WHILE LineRecorded - n < 2: LinePush "U1", "eat the good answer": LOOP
END SUB

FUNCTION Fault$ (message AS STRING)
    Fault$ = "{" + CHR$(34) + "message" + CHR$(34) + ":" + CHR$(34) + message + CHR$(34) + "}"
END FUNCTION

SUB Say
    PRINT LineOk; " "; LineError
END SUB

SUB Body
    PRINT LineRecordedBody(LineRecorded);: Say
END SUB
