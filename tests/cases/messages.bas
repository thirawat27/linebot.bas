' Every kind of message and action: what they are as JSON, what is left out
' when there is too much, and what goes only with the next send.
'$IMPORT:'linebot'
'$IMPORT:'json'
$CONSOLE:ONLY
LineRecord
LineAddVideo "https://example.com/v.mp4", "https://example.com/v.jpg", "clip-1"
LineAddVideo "https://example.com/v.mp4", "https://example.com/v.jpg"
LineAddAudio "https://example.com/a.m4a", 60000
LineAddLocation "ร้านเรา", "1 Rama I Road, Bangkok", 13.7466, -0.5
LineAddLocation "Zero", "Null Island", 0, .00001
Show "video, sound, place"

LineAddButtons "", "What would you like?"
LineButton LineActionMessage("Coffee")
LineButton LineActionMessage("Tea", "I'd like tea")
LineAddButtons "Menu", "Pick one", "Today", "https://example.com/m.jpg", "square", "contain"
LineTap LineActionLink("", "https://example.com/")
FOR i = 1 TO 5: LineButton LineActionPostback("B" + LTRIM$(STR$(i)), "b=" + LTRIM$(STR$(i))): NEXT
LineAddConfirm "", "Sure?", LineActionMessage("Yes"), "{'type':'message','label':'No','text':'it\'s no'}"
Show "buttons"

LineAddCarousel "Rooms", "square"
LineColumn "Sea view", "Room 1", "https://example.com/1.jpg"
LineTap LineActionMessage("Room 1")
LineButton LineActionDate("Book", "room=1", "datetime", "2026-12-31T14:00", "2026-01-01T00:00", "2027-12-31T23:59")
LineColumn "Garden view", "Room 2", "https://example.com/2.jpg"
LineButton LineActionDate("Book", "room=2")
LineAddPictures "Pictures"
LinePicture "https://example.com/1.jpg", LineActionMessage("One")
LinePicture "https://example.com/2.jpg", LineActionLink("Two", "https://example.com/2", "https://example.com/pc/2")
LineAddText "after them"
Show "carousels"

LineAddCarousel "Many"
FOR i = 1 TO 11: LineColumn "c" + LTRIM$(STR$(i)): LineButton LineActionMessage("x"): NEXT
LinePush "U1"
PRINT "11 columns:"; LineOk; " "; LineError; Count("messages[0].template.columns")
LineAddPictures "Many"
FOR i = 1 TO 11: LinePicture "https://example.com/1.jpg", LineActionMessage("x"): NEXT
LinePush "U1"
PRINT "11 pictures:"; LineOk; " "; LineError; Count("messages[0].template.columns")

LineAddImagemap "A map", "https://example.com/map", 585
LineMapLink 0, 0, 520, 585, "https://example.com/left", "Left"
LineMapMessage 520, 0, 260, 585, "right"
LineMapCopy 780, 0, 260, 585, "CODE-7"
LineMapVideo 0, 0, 1040, 585, "https://example.com/v.mp4", "https://example.com/v.jpg", "https://example.com/more", "More"
Show "imagemap"

' quick replies of all kinds
LineQuickAction LineActionCamera("Camera"), "https://example.com/i.png"
LineQuickAction LineActionPhotos("Photos")
LineQuickAction LineActionLocation("Where")
LineQuickAction LineActionDate("When", "when", "time", "18:30")
LineQuickAction LineActionCopy("Copy", "CODE-7")
LineQuickAction LineActionPostback("Write", "w", "", "openKeyboard", "Name: ")
LinePush "U1", "Send me something"
Show2 "quick replies"

' mentions, emoji, quotes, the sender, silence: for one send
LineFakeText "hello", "U7", "C1"
PRINT LinePoll
LineQuote
LineMention "who", LineUser: LineMention "all", "all": LineEmoji "ok", "5ac1bfd5040ab15980c9b435", "001"
LineSender "Cony", "https://example.com/cony.png": LineSilent
LineReply "Hi {who} {ok} {who}, {all}! {not} } {" + CHR$(10) + "ไทย"
Show2 "mention"
LineReply "plain {who}"
Show2 "next"
LineQuote "q-1": LineAddSticker "446", "1988": LineSender "", "https://example.com/i.png"
LineSilent: LineMulticast "U1", "x": Show2 "quote a sticker"

PRINT "--- mistakes"
LineQuote "q-2": LineAddImage "https://example.com/1.jpg": LinePush "U1": Say
LineMention "no way", "U1": Say
LineMention "who", "U1": LinePush "U1", "no name here": Say: PRINT LineRecordedBody(LineRecorded)
LineMention "who", "U1": LinePush "U1": Say
LineMention "who", "U1": LineAddSticker "1", "2": LinePush "U1": Say
n = LineRecorded
LineButton LineActionMessage("x"): Say
LineColumn "x": Say
LineTap "": Say
LinePicture "", "": Say
LineMapLink 0, 0, 1, 1, "x": Say
LineMapVideo 0, 0, 1, 1, "x", "y": Say
LinePush "U1": PRINT "sent:"; LineRecorded - n
FOR i = 1 TO 5: LineAddText "t": NEXT
LineAddButtons "", "one too many": LineButton LineActionMessage("x"): Say
LinePush "U1": PRINT Count("messages"); LineOk
LineAddText "a": Say
LineStop: PRINT LinePoll
PRINT "of this event: ["; LineQuotedNothing; "]"
SYSTEM

FUNCTION LineQuotedNothing$
    LineQuote: LineQuotedNothing$ = LineError
END FUNCTION

' Sends what was made to U1 and prints it.
SUB Show (title AS STRING)
    LinePush "U1"
    Show2 title
END SUB

' Prints the last request, one message a line, and checks that it is JSON.
SUB Show2 (title AS STRING)
    DIM h AS INTEGER, i AS LONG
    PRINT "--- "; title; ":"; LineOk; " "; LineError
    h = Json_Parse(LineRecordedBody(LineRecorded))
    IF h = 0 THEN PRINT "NOT JSON: "; LineRecordedBody(LineRecorded): EXIT SUB
    FOR i = 0 TO Json_Count(h, "messages") - 1
        PRINT Json_Stringify(Json_Get(h, "messages[" + LTRIM$(STR$(i)) + "]"))
    NEXT
    IF Json_Has(h, "notificationDisabled") THEN PRINT "silent: "; Json_Str(h, "notificationDisabled")
    Json_Free h
END SUB

FUNCTION Count& (path AS STRING)
    DIM h AS INTEGER
    h = Json_Parse(LineRecordedBody(LineRecorded))
    Count& = Json_Count(h, path)
    Json_Free h
END FUNCTION

SUB Say
    PRINT "error: "; LineError
END SUB
