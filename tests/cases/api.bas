' The newer requests over real HTTP: a second copy of this program plays the
' Messaging API. Retry keys, repeats, uploads and downloads as bytes, PUT and
' DELETE, pages of ids, a content that is not ready (status 202).
'$IMPORT:'linebot_admin'
$CONSOLE:ONLY
'$INCLUDE:'fakeserver.bi'
DIM SHARED port AS LONG, picture AS STRING
picture = CHR$(137) + "PNG" + CHR$(13) + CHR$(10) + CHR$(26) + CHR$(10)
FOR i = 0 TO 255: picture = picture + CHR$(i): NEXT
IF LEFT$(COMMAND$, 6) = "serve " THEN port = VAL(MID$(COMMAND$, 7)): Serve: SYSTEM
port = FsStart
base$ = "http://127.0.0.1:" + LTRIM$(STR$(port))
LineApiBase base$: LineDataBase base$
LineToken "NET-TOKEN"
PRINT "--- content"
r$ = LineContent("busy"): Say "not ready [" + r$ + "]"
r$ = LineContent("pic"): Say "ready": PRINT r$ = picture; LineContentType
PRINT "ready:"; LineContentReady("busy"); LineContentReady("pic"): Say "transcoding"
PRINT "ready:"; LineContentReady("bad"): Say "never"
LineSaveContent "saved.png", "pic": Say "saved"
OPEN "saved.png" FOR BINARY AS #1: b$ = SPACE$(LOF(1)): GET #1, , b$: CLOSE #1
PRINT b$ = picture
LineSaveContent "saved.png", "pic", -1: Say "preview"
OPEN "saved.png" FOR BINARY AS #1: PRINT LOF(1): CLOSE #1
LineSaveContent "no such folder/x.png", "pic": Say "bad path"
LineSaveContent "gone.png", "gone": Say "gone": PRINT _FILEEXISTS("gone.png")
LineSaveContent "gone.png": Say "no message"
PRINT "--- repeats"
LineRetry 3, .01
LinePush "U1", "x": Say "twice busy, then 500": PRINT LineRequestId
LineRetryKey "123e4567-e89b-12d3-a456-426614174000": LinePush "sent", "x": Say "already sent": PRINT LineAnswerField("sentMessages[0].id")
LineReply "x": Say "a reply is not repeated"
LineRetry 0
PRINT "--- rich menu"
IF _FILEEXISTS("saved2.png") THEN KILL "saved2.png"
LineRichMenu "m", "Menu"
id$ = LineRichMenuCreate("saved2.png"): Say "no file"
OPEN "saved2.png" FOR OUTPUT AS #1: PRINT #1, picture;: CLOSE #1
id$ = LineRichMenuCreate("saved2.png"): Say id$
LineRichMenuDefault id$: Say "default"
LineRichMenuDefault: Say "no default"
PRINT "--- the rest"
PRINT LineFollowers; " ": Say "followers"
PRINT LineFollowers(2): Say "about 2"
PRINT LineMembers("Cbad"): Say "second page fails"
LineSetWebhookUrl "https://example.com/line": Say "webhook"
PRINT LineTestWebhook; LineAnswerField("reason")
PRINT LineDisplayName("U/../x?y"): Say "strange id"
LineBroadcast "x": Say "no JSON": PRINT "["; LineAnswerField("a"); "]"
r$ = Http_Get(base$ + "/quit")
Say "end"
LineApiBase "http://127.0.0.1:1": LineRetry 2, .01
PRINT LineProfile("U1"); LineOk; LineStatus; LEN(LineError) > 0
FsShowLog
SYSTEM

SUB Say (what AS STRING)
    PRINT what; ":"; LineOk; LineStatus; " "; LineError
END SUB

' The fake Messaging API.
SUB Serve
    DIM idle AS DOUBLE, p AS STRING, tries AS LONG, k AS STRING, firstKey AS STRING
    FsListen port
    idle = TIMER
    DO
        IF FsPoll THEN
            idle = TIMER
            p = FsPath
            IF fsMethod = "POST" AND FsHeader$("content-length") = "" THEN
                FsReply 411, "" ' a POST without a body has to say so
            ELSEIF FsHeader$("x-line-retry-key") = "123e4567-e89b-12d3-a456-426614174000" THEN
                FsReply 409, J("{'message':'The retry key is already accepted','sentMessages':[{'id':'461','quoteToken':'x'}]}")
            ELSEIF p = "/v2/bot/message/push" THEN
                tries = tries + 1
                k = FsHeader$("x-line-retry-key")
                IF tries = 1 THEN firstKey = k
                IF LEN(k) <> 36 OR k <> firstKey THEN
                    FsReply 400, J("{'message':'another retry key'}")
                ELSEIF tries < 3 THEN
                    FsReply 429, J("{'message':'The API rate limit has been exceeded. Try again later.'}")
                ELSEIF tries = 3 THEN
                    FsReply 500, ""
                ELSE
                    FsReply 200, J("{'sentMessages':[{'id':'1'}]}")
                END IF
            ELSEIF p = "/v2/bot/message/reply" THEN
                FsReply 500, J("{'message':'key [" + FsHeader$("x-line-retry-key") + "]'}")
            ELSEIF p = "/v2/bot/message/busy/content" THEN
                FsReply 202, ""
            ELSEIF p = "/v2/bot/message/pic/content" THEN
                FsReply 200, picture
            ELSEIF p = "/v2/bot/message/pic/content/preview" THEN
                FsReply 200, "small"
            ELSEIF p = "/v2/bot/message/gone/content" THEN
                FsReply 410, J("{'message':'Gone'}")
            ELSEIF p = "/v2/bot/message/busy/content/transcoding" THEN
                FsReply 200, J("{'status':'processing'}")
            ELSEIF p = "/v2/bot/message/pic/content/transcoding" THEN
                FsReply 200, J("{'status':'succeeded'}")
            ELSEIF p = "/v2/bot/message/bad/content/transcoding" THEN
                FsReply 200, J("{'status':'failed'}")
            ELSEIF p = "/v2/bot/richmenu" THEN
                FsReply 200, J("{'richMenuId':'richmenu-1'}")
            ELSEIF p = "/v2/bot/richmenu/richmenu-1/content" THEN
                IF fsBody = picture THEN fsBody = "(the picture)": FsReply 200, "{}" ELSE fsBody = "": FsReply 400, J("{'message':'not the picture'}")
            ELSEIF p = "/v2/bot/followers/ids?limit=1000" THEN
                FsReply 200, J("{'userIds':['U1','U2'],'next':'a+b='}")
            ELSEIF p = "/v2/bot/followers/ids?limit=1000&start=a%2Bb%3D" THEN
                FsReply 200, J("{'userIds':['U3']}")
            ELSEIF p = "/v2/bot/group/Cbad/members/ids" THEN
                FsReply 200, J("{'memberIds':['U1'],'next':'x'}")
            ELSEIF p = "/v2/bot/channel/webhook/test" THEN
                FsReply 200, J("{'success':false,'timestamp':'x','statusCode':404,'reason':'ERROR_STATUS_CODE','detail':'404'}")
            ELSEIF p = "/v2/bot/message/broadcast" THEN
                FsReply 200, "not JSON"
            ELSEIF LEFT$(p, 25) = "/v2/bot/user/all/richmenu" OR p = "/v2/bot/channel/webhook/endpoint" THEN
                FsReply 200, "{}"
            ELSEIF p = "/quit" THEN
                FsReply 200, "{}"
                EXIT DO
            ELSE
                FsReply 404, J("{'message':'Not found'}")
            END IF
        END IF
        IF TIMER - idle > 20 OR TIMER < idle THEN EXIT DO
        _DELAY 0.002
    LOOP
END SUB

' JSON text written with ' for ".
FUNCTION J$ (s AS STRING)
    DIM i AS LONG, r AS STRING
    r = s
    FOR i = 1 TO LEN(r)
        IF MID$(r, i, 1) = "'" THEN MID$(r, i, 1) = CHR$(34)
    NEXT
    J$ = r
END FUNCTION
'$INCLUDE:'fakeserver.bm'
