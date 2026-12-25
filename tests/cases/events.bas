' What the kinds of events tell, and what the bot remembers of each talk.
'$IMPORT:'linebot'
$CONSOLE:ONLY
LineRecord
Ev "{'type':'memberJoined','source':{'type':'group','groupId':'C1'},'joined':{'members':[{'type':'user','userId':'U1'},{'type':'user','userId':'U2'}]}}"
PRINT LineEvent; " "; LineMemberIds
Ev "{'type':'memberLeft','source':{'type':'group','groupId':'C1'},'left':{'members':[{'type':'user','userId':'U3'}]}}"
PRINT LineEvent; " "; LineMemberIds
Ev "{'type':'postback','source':{'type':'user','userId':'U1'},'postback':{'data':'book','params':{'datetime':'2026-12-31T18:30'}}}"
PRINT LinePostbackData; " "; LinePostbackDate
Ev "{'type':'postback','source':{'type':'user','userId':'U1'},'postback':{'data':'x'}}"
PRINT LinePostbackData; " ["; LinePostbackDate; "]"
Ev "{'type':'unsend','source':{'type':'user','userId':'U1'},'unsend':{'messageId':'325708'}}"
PRINT LineEvent; " "; LineUnsentId
Ev "{'type':'videoPlayComplete','source':{'type':'user','userId':'U1'},'videoPlayComplete':{'trackingId':'clip-1'}}"
PRINT LineEvent; " "; LineTrackingId
Ev "{'type':'message','webhookEventId':'01FZ','source':{'type':'user','userId':'U1'},'message':{'type':'location','id':'1','title':'ร้าน','address':'กรุงเทพ','latitude':13.7563,'longitude':100.5018}}"
PRINT USING "###.#### ###.####"; LineLatitude; LineLongitude
PRINT LineEventId
Ev "{'type':'message','source':{'type':'user','userId':'U1'},'message':{'type':'file','id':'2','fileName':'file.txt','fileSize':2138}}"
PRINT LineFileName; LineLatitude
Ev "{'type':'message','source':{'type':'group','groupId':'C1','userId':'U1'},'message':{'type':'text','id':'3','text':'@bot hi','mention':{'mentionees':[{'index':0,'length':4,'userId':'Ub','type':'user','isSelf':true}]}}}"
PRINT "mentioned:"; LineMentioned
Ev "{'type':'message','source':{'type':'group','groupId':'C1','userId':'U1'},'message':{'type':'text','id':'3','text':'@you hi','mention':{'mentionees':[{'index':0,'length':4,'userId':'U5','type':'user','isSelf':false}]}}}"
PRINT "mentioned:"; LineMentioned
Ev "{'type':'follow','source':{'type':'user','userId':'U1'}}"
PRINT "nothing:"; LineMentioned; "["; LineMemberIds; LineUnsentId; LineTrackingId; LineFileName; "]"

PRINT "--- a talk in steps"
LineFakeText "/start": LineFakeText "/start", "U2": LineFakeText "/start", "U1", "C1"
LineFakeText "สมชาย": LineFakeText "Ann", "U2": LineFakeText "/who": LineFakeText "/who", "U2": LineFakeText "/who", "U1", "C1"
LineFakeText "/forget": LineFakeText "/who": LineFakeText "/who", "U2"
LineFakePostback "day", "2026-12-31": LineFakePostback "day", "18:30", "U2", "R1"
DO WHILE LinePoll
    IF LinePostback("") THEN
        PRINT LinePostbackData; " "; LineField("postback.params.date"); LineField("postback.params.time"); " "; LinePostbackDate; " "; LineField("source.type"); " "; LineGroup
    ELSEIF LineCommand("start") THEN
        LineSetStep "name": LineRemember "n", "1": LineRemember "n", "22": LineRemember "", "name"
    ELSEIF LineCommand("who") THEN
        PRINT LineUser; " "; LineGroup; ": step ["; LineStep; "] name ["; LineRecall("name"); "] n ["; LineRecall("n"); "]"
    ELSEIF LineCommand("forget") THEN
        LineForget: LineForget
    ELSEIF LineStep = "name" THEN
        LineRemember "name", LineText: LineSetStep ""
    END IF
LOOP

PRINT "--- 10001 talks"
FOR i = 1 TO 10001
    LineFakeText "x", "V" + LTRIM$(STR$(i))
    IF LinePoll THEN LineRemember "i", STR$(i)
    IF i MOD 1000 = 0 THEN LineFakeText "x", "V1": IF LinePoll THEN r$ = LineRecall("i")
NEXT
FOR i = 1 TO 3
    LineFakeText "x", "V" + LTRIM$(STR$(i)): IF LinePoll THEN PRINT i; "["; LineRecall("i"); "]"
NEXT
LineFakeText "x", "V10001": IF LinePoll THEN PRINT "["; LineRecall("i"); "]"
SYSTEM

SUB Ev (s AS STRING)
    DIM i AS LONG, r AS STRING
    r = s
    FOR i = 1 TO LEN(r)
        IF MID$(r, i, 1) = "'" THEN MID$(r, i, 1) = CHR$(34)
    NEXT
    LineFakeEvent r
    IF NOT LinePoll THEN PRINT "no event"
END SUB
