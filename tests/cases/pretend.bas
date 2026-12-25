' Rich menus and all questions against the small LINE of LinePretend, with
' the errors LINE itself gives.
'$IMPORT:'linebot_admin'
$CONSOLE:ONLY
OPEN "menu.png" FOR OUTPUT AS #1
PRINT #1, CHR$(137); "PNG"; CHR$(13); CHR$(10); CHR$(26); CHR$(10); "pixels";
CLOSE #1
OPEN "menu.txt" FOR OUTPUT AS #1: PRINT #1, "text": CLOSE #1
OPEN "big.jpg" FOR OUTPUT AS #1: PRINT #1, CHR$(255); CHR$(216); CHR$(255); SPACE$(1048576);: CLOSE #1
LinePretend
PRINT "--- a rich menu"
LineRichMenuDefault "richmenu-9": Say "default without a menu"
Menu
id$ = LineRichMenuCreate("menu.txt"): Say "not a picture"
id$ = LineRichMenuCreate("big.jpg"): Say "too large"
id$ = LineRichMenuCreate("none.png"): Say "no file"
PRINT "requests:"; LineRecorded
PRINT "valid:"; LineRichMenuValid
a$ = LineRichMenuCreate: Say "created " + a$
PRINT LineRecordedBody(LineRecorded)
LineRichMenuDefault a$: Say "default without a picture"
LineRichMenuPicture a$, "menu.png": Say "picture"
LineRichMenuPicture a$, "menu.png": Say "picture again"
LineRichMenuDefault a$: Say "default"
PRINT LineRichMenuDefaultId
LineRichMenu "two", "More", 1200, 405, -1
LineRichArea 0, 0, 1200, 405, LineActionRichMenu("Back", "tab-1", "back")
b$ = LineRichMenuCreate("menu.png"): Say "created " + b$
LineRichMenuAlias "tab-1", a$: Say "alias"
LineRichMenuAlias "tab-1", b$: Say "alias moved"
LineRichMenuAlias "Tab 1", b$: Say "bad alias"
LineRichMenuAlias "tab-2", "nothing": Say "alias of nothing"
LineRichMenuAliasDelete "tab-1": Say "alias deleted"
LineRichMenuAliasDelete "tab-1": Say "and again"
LineRichMenuLink b$, "U1": Say "one user"
LineRichMenuLink b$, "U2, U3": Say "two users"
PRINT LineRichMenuOf("U1"); " "; LineRichMenuOf("U3")
LineRichMenuUnlink "U1": LineRichMenuUnlink "U2 U3": Say "unlinked"
PRINT "["; LineRichMenuOf("U3"); "]": Say "none"
PRINT LineRichMenuList; " "; LineAnswerField("richmenus[1].name")
LineRichMenuDelete a$: LineRichMenuDelete a$: Say "deleted twice"
LineRichMenuDefault: PRINT "["; LineRichMenuDefaultId; "]": Say "no default"
u$ = "": FOR i = 1 TO 501: u$ = u$ + " W" + LTRIM$(STR$(i)): NEXT
n = LineRecorded: LineRichMenuLink b$, u$: PRINT "501 users:"; LineRecorded - n; LineRichMenuOf("W501")

PRINT "--- mistakes in a rich menu"
LineRichMenu "x", "x", 700, 300: id$ = LineRichMenuCreate: Say "small"
LineRichMenu "x", "x", 1000, 1000: id$ = LineRichMenuCreate: Say "square"
LineRichMenu "x", "x": LineRichButton LineActionMessage("x"): id$ = LineRichMenuCreate: Say "no grid"
LineRichMenu "x", "x": LineRichGrid 1, 1: LineRichButton "": LineRichButton "": id$ = LineRichMenuCreate: Say "grid full"
LineRichMenu "x", "x": LineRichGrid 0, 1: id$ = LineRichMenuCreate: Say "grid 0"
LineRichMenu "x", "x": LineRichGrid 7, 3: FOR i = 1 TO 21: LineRichButton LineActionMessage("x"): NEXT
id$ = LineRichMenuCreate: Say "21 buttons"
LineRichMenuLink "", "U1": Say "no menu"
LineRichMenuLink b$, " , ": Say "no user"
LineRichMenuDelete "": Say "delete nothing"

PRINT "--- sends"
LineFakeText "hi"
IF LinePoll THEN LineReply "one": Say "reply " + LineAnswerField("sentMessages[0].id"): LineReply "two": Say "token used"
k$ = LineNewRetryKey
LineRetryKey k$: LinePush "U1", "once": Say "push": PRINT LineAnswerField("sentMessages[0].id")
LineRetryKey k$: LinePush "U1", "once": Say "the same key": PRINT LineAnswerField("sentMessages[0].id")
PRINT "used:"; LineQuotaUsed; "of"; LineQuota
PRINT "valid:"; LineMessagesValid: Say "nothing made"
LineAddText "x": PRINT "valid:"; LineMessagesValid("reply"); LineMessagesValid("mail"): Say "kind"
LineMulticast u$: Say "501 users": PRINT LineMulticastSent
LineMulticast u$ + u$, "too many": Say "limit": PRINT LineMulticastSent
LineTargetGender "female": LineNarrowcast "x": Say "narrowcast at the limit"

PRINT "turns left:"; LinePoll
PRINT "--- people"
LinePretend
PRINT "profile:"; LineProfile("U1"); LineAnswerField("displayName"); " "; LineDisplayName("U5", "C1")
PRINT LineRecordedUrl(LineRecorded)
PRINT LineGroupName("C1"); LineMemberCount("C1"); LineMembers("R1"); " "; LineFollowers
LineLeave "C1": Say "leave"
PRINT "bot:"; LineBotInfo; LineAnswerField("basicId")
PRINT "counts:"; LineSentCount("push", "2026-12-24"); LineFollowerCount("20261224"); LineSentCount("mail", "2026-12-24"); LineFollowerCount("24/12/26")
Say "bad day"
LineFakeReply "{" + CHR$(34) + "status" + CHR$(34) + ":" + CHR$(34) + "unready" + CHR$(34) + "}"
PRINT "not counted yet:"; LineFollowerCount("2026-12-25"); LineOk
PRINT "["; LineWebhookUrl; "]": Say "no webhook"
LineSetWebhookUrl "http://example.com": Say "not https"
LineSetWebhookUrl "https://example.com/line": PRINT LineWebhookUrl; " "; LineAnswerField("active"); LineTestWebhook
LineLoading: Say "loading without a user"
LineLoading 7, "U1": Say "loading": PRINT LineRecordedBody(LineRecorded)
LineFakeText "x": LineFakeText "x", "U1", "C1"
IF LinePoll THEN LineLoading 90: PRINT LineRecordedBody(LineRecorded): LineMarkRead: PRINT LineRecordedBody(LineRecorded)
IF LinePoll THEN LineLoading: Say "loading in a group"
PRINT LineNarrowcastStatus: Say "no narrowcast"
LineTargetArea "th_01": LineNarrowcast "x": Say "narrowcast": PRINT LineNarrowcastStatus; LineAnswerField("successCount")
r$ = LineCall("GET", "/v2/bot/nothing", ""): Say "unknown"
SYSTEM

SUB Menu
    LineRichMenu "main", "เมนู", 2500, 843
    LineRichGrid 3, 2
    LineRichButton LineActionMessage("Order")
    LineRichButton ""
    LineRichButton LineActionLink("Map", "https://example.com/map")
    LineRichButton LineActionRichMenu("Next", "tab-1", "next")
END SUB

SUB Say (what AS STRING)
    PRINT what; ":"; LineOk; LineStatus; " "; LineError
END SUB
