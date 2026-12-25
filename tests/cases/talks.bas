' What is remembered of many talks: values that replace others, empty ones,
' values with any byte, and more talks than are kept (10000).
'$IMPORT:'linebot'
$CONSOLE:ONLY
DIM i AS LONG, n AS LONG, w AS STRING, bytes AS STRING, wrong AS LONG
LineRecord
FOR i = 0 TO 255: bytes = bytes + CHR$(i): NEXT

Talk "A"
FOR i = 1 TO 200: LineRemember "k" + LTRIM$(STR$(i)), STRING$(i, 65 + i MOD 26): NEXT
FOR i = 200 TO 1 STEP -3: LineRemember "k" + LTRIM$(STR$(i)), LTRIM$(STR$(i)): NEXT
FOR i = 1 TO 200
    IF (200 - i) MOD 3 = 0 THEN w = LTRIM$(STR$(i)) ELSE w = STRING$(i, 65 + i MOD 26)
    IF LineRecall("k" + LTRIM$(STR$(i))) <> w THEN wrong = wrong + 1
NEXT
PRINT "wrong of 200:"; wrong
LineRemember bytes, bytes: LineRemember "", "no name": LineRemember "K1", "other": LineRemember "k2", ""
PRINT LineRecall(bytes) = bytes; "["; LineRecall(""); "] ["; LineRecall("K1"); "] ["; LineRecall("k1"); "] ["; LineRecall("k2"); "] ["; LineRecall("none"); "]"
LineSetStep "name"

Talk "B"
PRINT "B ["; LineStep; "] ["; LineRecall("K1"); "]"
LineRemember "K1", "of B"
Talk "A"
PRINT "A ["; LineStep; "] ["; LineRecall("K1"); "]"
LineForget
PRINT "A forgot ["; LineStep; "] ["; LineRecall("K1"); "]"
LineSetStep "again"
Talk "B"
PRINT "B ["; LineRecall("K1"); "]"

' B is the oldest of 10000 others, then used again: C1 has to go
FOR i = 1 TO 9998: Talk "C" + LTRIM$(STR$(i)): LineRemember "n", STR$(i): NEXT
Talk "A": PRINT "A ["; LineStep; "]"
Talk "B": PRINT "B ["; LineRecall("K1"); "]"
Talk "D": LineRemember "n", "D"
Talk "C1": PRINT "C1 ["; LineRecall("n"); "]"
wrong = 0
FOR i = 2 TO 9998
    Talk "C" + LTRIM$(STR$(i))
    IF LineRecall("n") <> STR$(i) THEN wrong = wrong + 1
NEXT
PRINT "wrong of 9997:"; wrong
Talk "D": PRINT "D ["; LineRecall("n"); "]"
SYSTEM

SUB Talk (who AS STRING)
    LineFakeText "hi", who
    IF NOT LineCheck THEN PRINT "no event for "; who
END SUB
