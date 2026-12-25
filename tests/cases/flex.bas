' Flex messages in plain statements: blocks, boxes, styles, carousels and the
' ready layouts.
'$IMPORT:'linebot'
'$IMPORT:'json'
$CONSOLE:ONLY
LineRecord
LineFlex "Hello": LineFlexText "สวัสดี " + CHR$(34) + "you" + CHR$(34)
Show "one text"

LineFlex "Your table", "kilo"
LineFlexHeader "#06C755": LineFlexText "Table 4", "bold xl #FFFFFF nowrap"
LineFlexHero "https://example.com/t.jpg", "1:1 fit", LineActionLink("", "https://example.com/")
LineFlexBody "spacing=md paddingAll=12px"
LineFlexText "Free", "italic underline line-through flex=2 margin=lg maxLines=3 scaling=true center top", LineActionMessage("Free")
LineFlexBox "horizontal", "#EEEEEE80 cornerRadius=8px alignItems=center"
LineFlexImage "https://example.com/i.png", "xs start"
LineFlexBox "baseline"
LineFlexIcon "https://example.com/star.png", "sm"
LineFlexText "4.0"
LineFlexBoxEnd
LineFlexBoxEnd
LineFlexLine: LineFlexLine "#CCCCCC"
LineFlexRow "Guests", "2"
LineFlexFooter
LineFlexButton LineActionPostback("Cancel", "cancel=4"), "secondary sm"
LineFlexBody "ignored=now": LineFlexJson "{'type':'text','text':'at the end of the body'}"
Show "all parts"

LineFlex "Two", "micro"
LineFlexText "1"
LineFlexBox "vertical": LineFlexText "inside" ' LineFlexBubble ends the box
LineFlexBubble: LineFlexText "2"
Show "carousel"

LineFlex "Video", "mega": LineFlexVideo "https://example.com/v.mp4", "https://example.com/v.jpg", "20:13": LineFlexText "Watch"
Show "video"

LineReceipt "RECEIPT", "Coffee House", "31 Dec 2026"
LineReceiptItem "Latte x2", "120.00": LineReceiptItem "ชาเย็น", "45.00"
LineReceiptTotal "165.00", "รวม"
Show "receipt"

LineCard "Room 1", "Sea view", "https://example.com/1.jpg": LineCardButton LineActionPostback("Book", "1")
LineCardButton LineActionLink("More", "https://example.com/1"), "link"
LineNextCard "Room 2", "": LineCardButton LineActionPostback("Book", "2")
Show "cards"

LineMenu "Drinks", "https://example.com/d.jpg"
LineMenuItem "Coffee", "60", LineActionMessage("Coffee"): LineMenuItem "Water", ""
LineReply: Show2 "menu"

PRINT "--- mistakes"
LineFlexText "x": Say
LineFlexBubble: Say
LineReceiptItem "x", "1": Say
LineCardButton "": Say
LineFlexBody: Say
LineFlex "x"
LineFlexBoxEnd: Say
LineFlexBox "round": Say
LineFlexBoxEnd
bad$ = "blink #12345 #GG0000 flex=two scaling=yes size= =x cover"
FOR i = 1 TO LEN(bad$)
    c$ = MID$(bad$ + " ", i, 1)
    IF c$ <> " " THEN w$ = w$ + c$
    IF c$ = " " OR i = LEN(bad$) THEN LineFlexText "x", w$: Say: w$ = ""
NEXT
LineFlexText "last counts", "sm xl size=xxl COLOR=#ff0000"
LinePush "U1": PRINT LineRecordedBody(LineRecorded)

LineFlex "Deep"
FOR i = 1 TO 25: LineFlexBox "vertical": NEXT
LineFlexText "lost"
FOR i = 1 TO 6: LineFlexBoxEnd: NEXT
LineFlexText "level 20"
LinePush "U1": Say
PRINT "levels:"; Times(LineRecordedBody(LineRecorded), "vertical"); Times(LineRecordedBody(LineRecorded), "lost"); Times(LineRecordedBody(LineRecorded), "level 20")
LineFlex "Many"
FOR i = 1 TO 13: LineFlexText "b": LineFlexBubble: NEXT
LinePush "U1": Say
PRINT "bubbles:"; Times(LineRecordedBody(LineRecorded), "bubble")
LineFlex "Nothing in it": LinePush "U1": PRINT LineRecordedBody(LineRecorded)
SYSTEM

SUB Show (title AS STRING)
    LinePush "U1"
    Show2 title
END SUB

SUB Show2 (title AS STRING)
    DIM h AS INTEGER
    PRINT "--- "; title; ":"; LineOk; " "; LineError
    h = Json_Parse(LineRecordedBody(LineRecorded))
    IF h = 0 THEN PRINT "NOT JSON: "; LineRecordedBody(LineRecorded): EXIT SUB
    PRINT Json_Stringify(Json_Get(h, "messages[0]"))
    Json_Free h
END SUB

SUB Say
    PRINT "error: "; LineError
END SUB

FUNCTION Times& (text AS STRING, part AS STRING)
    DIM p AS LONG, n AS LONG
    p = INSTR(text, part)
    DO WHILE p: n = n + 1: p = INSTR(p + 1, text, part): LOOP
    Times& = n
END FUNCTION
