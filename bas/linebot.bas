'===============================================================================
' linebot ('$IMPORT:'linebot')
'===============================================================================
' LINE bots as plain BASIC statements, on the LINE Messaging API:
'
'   '$IMPORT:'linebot'
'   LineToken Sys_Env("LINE_TOKEN")             ' channel access token
'   LineSecret Sys_Env("LINE_SECRET")           ' channel secret
'   LineWebhook 8080                            ' https://your-host/callback
'   DO WHILE LinePoll
'       IF LineText = "hi" THEN LineReply "Hello!"
'       IF LineCommand("menu") THEN
'           LineQuickReply "Coffee", "coffee": LineQuickReply "Tea", "tea"
'           LineReply "What would you like?"
'       END IF
'   LOOP
'
' LINE sends every event to the bot's webhook. LineWebhook starts a webnest
' server for it; each request is checked with its X-Line-Signature (HMAC-
' SHA256 of the body with the channel secret) before its events are read.
' LinePoll waits for the next event and gives -1: the loop runs once for
' every event. LINE needs an https:// address: put the server behind a
' reverse proxy or a tunnel that has a certificate.
'
' LineRecord turns the network off: every request to the API is kept
' (LineRecorded...) and answered by LineFakeReply. LineFakeEvent gives the
' loop an event without LINE. Tests and demos run without a channel.
'
' Names that start with ln are the module's own and may change.
'===============================================================================

'$IMPORT:'webnest'
'$IMPORT:'http'
'$IMPORT:'json'
'$IMPORT:'hash'

CONST lngMaxRec = 512 ' requests kept in record mode
CONST lngMaxMessages = 5 ' messages in one reply or push
CONST lngMaxQuick = 13 ' quick reply buttons

' the channel and the webhook
DIM SHARED lngToken AS STRING, lngSecret AS STRING, lngBase AS STRING, lngDataBase AS STRING
DIM SHARED lngPath AS STRING, lngServing AS LONG, lngStop AS LONG, lngBad AS LONG, lngNoSecret AS LONG, lngNoToken AS LONG, lngFaked AS LONG

' the events waiting: lngQN of them, after element lngQAt; and the event of
' this turn
REDIM SHARED lngQ(1 TO 64) AS STRING
DIM SHARED lngQN AS LONG, lngQAt AS LONG, lngEv AS STRING, lngCur AS INTEGER

' the last answer
DIM SHARED lngOk AS LONG, lngError AS STRING, lngStatus AS LONG, lngAnswer AS STRING

' the messages of the next reply or push, and their quick reply buttons
DIM SHARED lngMsgN AS LONG, lngMsg(1 TO 5) AS STRING, lngQuickN AS LONG, lngQuick AS STRING
DIM SHARED lngDropped AS STRING ' what of them was too much

' record mode
DIM SHARED lngRec AS LONG, lngRecN AS LONG
DIM SHARED lngRecMethod(1 TO 512) AS STRING, lngRecUrl(1 TO 512) AS STRING
DIM SHARED lngRecHead(1 TO 512) AS STRING, lngRecBody(1 TO 512) AS STRING
DIM SHARED lngFakeN AS LONG, lngFake(1 TO 128) AS STRING, lngFakeSt(1 TO 128) AS LONG

lngBase = "https://api.line.me"
lngDataBase = "https://api-data.line.me"
lngPath = "/callback"

'-------------------------------------------------------------------------------
' The channel
'-------------------------------------------------------------------------------

' The channel access token (LINE Developers console, Messaging API tab). Keep
' it out of the source: LineToken Sys_Env("LINE_TOKEN").
SUB LineToken (token AS STRING)
    lngToken = token
END SUB

' The channel secret (Basic settings tab): requests to the webhook are
' checked with it.
SUB LineSecret (secret AS STRING)
    lngSecret = secret
END SUB

' Where the Messaging API is: "https://api.line.me" (the default), or a fake
' one in a test.
SUB LineApiBase (url AS STRING)
    lngBase = lnNoSlash$(url)
END SUB

' Where the content of messages (images, video, audio, files) is:
' "https://api-data.line.me" (the default).
SUB LineDataBase (url AS STRING)
    lngDataBase = lnNoSlash$(url)
END SUB

' Starts the webhook server on port, for requests to path (default
' "/callback"). Set the Webhook URL of the channel to https://your-host/path.
' Other paths are answered 404. Lines for each request are off; WebQuiet 0
' turns them on.
SUB LineWebhook (port AS LONG, OPTIONAL path AS STRING = "/callback")
    lngPath = path
    IF LEFT$(lngPath, 1) <> "/" THEN lngPath = "/" + lngPath
    WebQuiet
    Web port
    lngServing = -1: lngStop = 0
END SUB

' Waits for the next event and gives -1 when it is there; 0 once LineStop
' was called. The loop of a bot:
'   DO WHILE LinePoll ... LOOP
' Without LineWebhook (record mode) it gives 0 when no LineFakeEvent is left.
FUNCTION LinePoll%
    DO
        IF LineCheck THEN LinePoll% = -1: EXIT FUNCTION
        IF lngStop THEN LinePoll% = 0: EXIT FUNCTION
        IF NOT lngServing THEN
            IF NOT lngRec AND NOT lngFaked THEN PRINT "linebot: no webhook (LineWebhook port)"
            LinePoll% = 0: EXIT FUNCTION
        END IF
        _DELAY 0.002
    LOOP
END FUNCTION

' Like LinePoll but never waits: -1 when an event is there now, else 0. For
' a program that does something else too.
FUNCTION LineCheck%
    LineCheck% = 0
    IF lnNext THEN LineCheck% = -1: EXIT FUNCTION
    IF lngStop THEN
        IF lngServing THEN WebClose: lngServing = 0
        lngStop = 1 ' the loop has ended: LineFakeEvent may begin another
        EXIT FUNCTION
    END IF
    IF NOT lngServing THEN EXIT FUNCTION
    IF lngToken = "" AND NOT lngRec AND NOT lngNoToken THEN PRINT "linebot: no channel access token (LineToken token$): nothing can be sent": lngNoToken = -1
    IF WebPoll THEN
        IF Route("POST", lngPath) THEN lnTakeWebhook
    END IF
    IF lnNext THEN LineCheck% = -1
END FUNCTION

' Ends the loop: LinePoll gives 0 after this turn, and the server closes.
SUB LineStop
    lngStop = -1
END SUB

' How many requests to the webhook were refused because their signature was
' not right.
FUNCTION LineRefused&
    LineRefused& = lngBad
END FUNCTION

'-------------------------------------------------------------------------------
' The event of this turn
'-------------------------------------------------------------------------------

' What happened: "message", "postback", "follow", "unfollow", "join",
' "leave", "memberJoined", "memberLeft", "beacon", ...
FUNCTION LineEvent$
    LineEvent$ = lnGet("type")
END FUNCTION

' The kind of message: "text", "sticker", "image", "video", "audio",
' "file", "location" ("" when the event is not a message).
FUNCTION LineMessageType$
    LineMessageType$ = lnGet("message.type")
END FUNCTION

' The text of a text message ("" for anything else).
FUNCTION LineText$
    IF lnGet("message.type") = "text" THEN LineText$ = lnGet("message.text")
END FUNCTION

' The id of the message (for LineContent).
FUNCTION LineMessageId$
    LineMessageId$ = lnGet("message.id")
END FUNCTION

' The sticker of a sticker message: its package and its id.
FUNCTION LinePackageId$
    LinePackageId$ = lnGet("message.packageId")
END FUNCTION

FUNCTION LineStickerId$
    LineStickerId$ = lnGet("message.stickerId")
END FUNCTION

' The user who sent it (U...; "" when LINE does not say).
FUNCTION LineUser$
    LineUser$ = lnGet("source.userId")
END FUNCTION

' The group or room it came from ("" in a one-to-one chat).
FUNCTION LineGroup$
    DIM g AS STRING
    g = lnGet("source.groupId")
    IF g = "" THEN g = lnGet("source.roomId")
    LineGroup$ = g
END FUNCTION

' Where to push an answer: the group or room, else the user.
FUNCTION LineTo$
    DIM t AS STRING
    t = LineGroup$
    IF t = "" THEN t = LineUser$
    LineTo$ = t
END FUNCTION

' The reply token of the event (LineReply uses it; it works once, within a
' minute).
FUNCTION LineReplyToken$
    LineReplyToken$ = lnGet("replyToken")
END FUNCTION

' -1 when the event is a postback (a button with data) with data$ ("" takes
' any postback).
FUNCTION LinePostback% (pbData AS STRING)
    LinePostback% = 0
    IF lnGet("type") <> "postback" THEN EXIT FUNCTION
    IF pbData = "" OR lnGet("postback.data") = pbData THEN LinePostback% = -1
END FUNCTION

' The data of a postback ("" for other events).
FUNCTION LinePostbackData$
    IF lnGet("type") = "postback" THEN LinePostbackData$ = lnGet("postback.data")
END FUNCTION

' -1 when the text is the command /name: "/menu" or "/menu something".
' Letters may be in any case.
FUNCTION LineCommand% (cmdName AS STRING)
    DIM want AS STRING
    LineCommand% = 0
    want = LCASE$(cmdName)
    IF LEFT$(want, 1) = "/" THEN want = MID$(want, 2)
    IF want <> "" AND LineCommandName$ = want THEN LineCommand% = -1
END FUNCTION

' The command, in lower case, without / ("" when the text is not a command).
FUNCTION LineCommandName$
    DIM w AS STRING
    w = lnFirstWord$(lnTrim$(LineText$))
    IF LEFT$(w, 1) <> "/" OR LEN(w) < 2 THEN EXIT FUNCTION
    LineCommandName$ = LCASE$(MID$(w, 2))
END FUNCTION

' The text after the command: "/say hello there" gives "hello there".
FUNCTION LineArgs$
    DIM t AS STRING, p AS LONG
    IF LineCommandName$ = "" THEN EXIT FUNCTION
    t = lnTrim$(LineText$)
    p = lnWordEnd(t)
    IF p THEN LineArgs$ = lnTrim$(MID$(t, p))
END FUNCTION

' -1 when LINE sends the event again because the bot did not answer in time.
FUNCTION LineIsRedelivery%
    LineIsRedelivery% = (lnGet("deliveryContext.isRedelivery") = "true")
END FUNCTION

' Any field of the event by its path in the API: LineField("message.latitude").
FUNCTION LineField$ (path AS STRING)
    LineField$ = lnGet(path)
END FUNCTION

' The whole event as JSON text.
FUNCTION LineEventJson$
    LineEventJson$ = lngEv
END FUNCTION

'-------------------------------------------------------------------------------
' Messages (up to 5 go out together with the next LineReply, LinePush, ...)
'-------------------------------------------------------------------------------

' A text message.
SUB LineAddText (text AS STRING)
    lnAdd "{" + lnPair("type", lnStr("text")) + "," + lnPair("text", lnStr(text)) + "}"
END SUB

' A sticker: LineAddSticker "446", "1988" (see the list of stickers that bots
' may send in the LINE Developers documentation).
SUB LineAddSticker (packageId AS STRING, stickerId AS STRING)
    lnAdd "{" + lnPair("type", lnStr("sticker")) + "," + lnPair("packageId", lnStr(packageId)) + "," + lnPair("stickerId", lnStr(stickerId)) + "}"
END SUB

' A picture by its https:// URL (JPEG or PNG), with a small one for the chat
' (the same picture when previewUrl$ is left out).
SUB LineAddImage (url AS STRING, OPTIONAL previewUrl AS STRING = "")
    DIM pv AS STRING
    pv = previewUrl
    IF pv = "" THEN pv = url
    lnAdd "{" + lnPair("type", lnStr("image")) + "," + lnPair("originalContentUrl", lnStr(url)) + "," + lnPair("previewImageUrl", lnStr(pv)) + "}"
END SUB

' A Flex message: contents$ is a bubble or carousel as JSON text (from the
' Flex Message Simulator); altText$ shows in notifications.
SUB LineAddFlex (altText AS STRING, contents AS STRING)
    lnAdd "{" + lnPair("type", lnStr("flex")) + "," + lnPair("altText", lnStr(altText)) + "," + lnPair("contents", lnJson$(contents)) + "}"
END SUB

' Any message object as JSON text.
SUB LineAddJson (message AS STRING)
    lnAdd lnJson$(message)
END SUB

' A quick reply button under the last message: tapping it sends text$ (label$
' when text$ is left out). Up to 13.
SUB LineQuickReply (label AS STRING, OPTIONAL text AS STRING = "")
    DIM t AS STRING
    t = text
    IF t = "" THEN t = label
    lnAddQuick "{" + lnPair("type", lnStr("message")) + "," + lnPair("label", lnStr(label)) + "," + lnPair("text", lnStr(t)) + "}"
END SUB

' A quick reply button that sends a postback (LinePostback(data$) is -1)
' and shows displayText$ in the chat when it is given.
SUB LineQuickPostback (label AS STRING, pbData AS STRING, OPTIONAL displayText AS STRING = "")
    DIM a AS STRING
    a = "{" + lnPair("type", lnStr("postback")) + "," + lnPair("label", lnStr(label)) + "," + lnPair("data", lnStr(pbData))
    IF displayText <> "" THEN a = a + "," + lnPair("displayText", lnStr(displayText))
    lnAddQuick a + "}"
END SUB

' Answers the event of this turn with the messages made (and text$ as one
' more text message when it is given). Free of charge.
SUB LineReply (OPTIONAL text AS STRING = "")
    DIM b AS STRING
    IF text <> "" THEN LineAddText text
    IF lnNothing THEN EXIT SUB
    b = "{" + lnPair("replyToken", lnStr(LineReplyToken$)) + "," + lnPair("messages", lnMessages$) + "}"
    lnPost "/v2/bot/message/reply", b
    IF lngCur = 0 AND lngError = "" THEN lngError = "no event to answer: LineReply works in the turn of an event"
END SUB

' Sends the messages made (and text$) to a user, group or room at any time.
' Counts toward the monthly message limit of the channel.
SUB LinePush (toId AS STRING, OPTIONAL text AS STRING = "")
    DIM b AS STRING
    IF text <> "" THEN LineAddText text
    IF lnNothing THEN EXIT SUB
    b = "{" + lnPair("to", lnStr(toId)) + "," + lnPair("messages", lnMessages$) + "}"
    lnPost "/v2/bot/message/push", b
END SUB

' Sends the messages made (and text$) to many users at once: their ids with
' commas or spaces between (up to 500).
SUB LineMulticast (userIds AS STRING, OPTIONAL text AS STRING = "")
    DIM b AS STRING, ids AS STRING, one AS STRING, i AS LONG, c AS STRING
    IF text <> "" THEN LineAddText text
    IF lnNothing THEN EXIT SUB
    FOR i = 1 TO LEN(userIds) + 1
        c = MID$(userIds, i, 1)
        IF c = "," OR c = " " OR c = "" OR c = CHR$(10) OR c = CHR$(13) OR c = CHR$(9) THEN
            IF one <> "" THEN
                IF ids <> "" THEN ids = ids + ","
                ids = ids + lnStr(one)
            END IF
            one = ""
        ELSE
            one = one + c
        END IF
    NEXT
    b = "{" + lnPair("to", "[" + ids + "]") + "," + lnPair("messages", lnMessages$) + "}"
    lnPost "/v2/bot/message/multicast", b
END SUB

' Sends the messages made (and text$) to every friend of the bot.
SUB LineBroadcast (OPTIONAL text AS STRING = "")
    IF text <> "" THEN LineAddText text
    IF lnNothing THEN EXIT SUB
    lnPost "/v2/bot/message/broadcast", "{" + lnPair("messages", lnMessages$) + "}"
END SUB

' The display name of a user (from their profile; "" when it cannot be read).
FUNCTION LineDisplayName$ (userId AS STRING)
    DIM r AS STRING, h AS INTEGER
    IF userId = "" THEN EXIT FUNCTION
    r = lnApi("GET", "/v2/bot/profile/" + userId, "")
    IF NOT lngOk THEN EXIT FUNCTION
    h = Json_Parse(r)
    IF h THEN LineDisplayName$ = Json_Str(h, "displayName"): Json_Free h
END FUNCTION

' The bytes of an image, video, audio or file a user sent (LineMessageId).
FUNCTION LineContent$ (messageId AS STRING)
    lnSend "GET", lngDataBase + "/v2/bot/message/" + messageId + "/content", ""
    IF lngOk THEN LineContent$ = lngAnswer
END FUNCTION

' Calls any route of the Messaging API: LineCall("GET", "/v2/bot/info", "")
' gives the answer (JSON text). LineOk and LineError tell how it went.
FUNCTION LineCall$ (verb AS STRING, route AS STRING, json AS STRING)
    LineCall$ = lnApi(UCASE$(verb), route, lnJson$(json))
END FUNCTION

' -1 when the last request worked.
FUNCTION LineOk%
    LineOk% = lngOk
END FUNCTION

' Why the last request did not work ("" when it did).
FUNCTION LineError$
    LineError$ = lngError
END FUNCTION

' The HTTP status of the last answer (200, 400, 429, ...; -1 when none came).
FUNCTION LineStatus&
    LineStatus& = lngStatus
END FUNCTION

'-------------------------------------------------------------------------------
' Signatures
'-------------------------------------------------------------------------------

' The X-Line-Signature of a request body: Base64 of HMAC-SHA256 of the body
' with the channel secret.
FUNCTION LineSignature$ (body AS STRING)
    LineSignature$ = Base64_Encode(Hex_Decode(LineHmacSha256$(lngSecret, body)))
END FUNCTION

' -1 when signature$ is the X-Line-Signature of body$ for the channel secret.
FUNCTION LineSignatureValid% (body AS STRING, signature AS STRING)
    LineSignatureValid% = 0
    IF lngSecret = "" OR signature = "" THEN EXIT FUNCTION
    LineSignatureValid% = SafeEqual(LineSignature$(body), signature)
END FUNCTION

' HMAC-SHA256 (RFC 2104) of message$ with key$, as lower-case hex.
FUNCTION LineHmacSha256$ (hmacKey AS STRING, message AS STRING)
    LineHmacSha256$ = HmacSha256$(hmacKey, message)
END FUNCTION

'-------------------------------------------------------------------------------
' Record mode: no network; for tests and demos
'-------------------------------------------------------------------------------

' From now on no request goes to the API: each one is kept and gets the next
' LineFakeReply, or an answer that says it worked. The webhook still works.
SUB LineRecord
    lngRec = -1
END SUB

' How many requests were kept.
FUNCTION LineRecorded&
    LineRecorded& = lngRecN
END FUNCTION

' The HTTP method of kept request n (1 is the first).
FUNCTION LineRecordedMethod$ (n AS LONG)
    IF n >= 1 AND n <= lngRecN AND n <= lngMaxRec THEN LineRecordedMethod$ = lngRecMethod(n)
END FUNCTION

' The URL of kept request n.
FUNCTION LineRecordedUrl$ (n AS LONG)
    IF n >= 1 AND n <= lngRecN AND n <= lngMaxRec THEN LineRecordedUrl$ = lngRecUrl(n)
END FUNCTION

' The header lines of kept request n, one per line (CHR$(10) between).
FUNCTION LineRecordedHeaders$ (n AS LONG)
    IF n >= 1 AND n <= lngRecN AND n <= lngMaxRec THEN LineRecordedHeaders$ = lngRecHead(n)
END FUNCTION

' The body of kept request n.
FUNCTION LineRecordedBody$ (n AS LONG)
    IF n >= 1 AND n <= lngRecN AND n <= lngMaxRec THEN LineRecordedBody$ = lngRecBody(n)
END FUNCTION

' Forgets the kept requests.
SUB LineRecordClear
    lngRecN = 0
END SUB

' The answer the next request gets in record mode (JSON text). status 0 is
' 200; -1 is no answer at all.
SUB LineFakeReply (json AS STRING, OPTIONAL status AS LONG = 0)
    IF lngFakeN >= 128 THEN EXIT SUB
    lngFakeN = lngFakeN + 1
    lngFake(lngFakeN) = json: lngFakeSt(lngFakeN) = status
END SUB

' An event for the loop, as if LINE had sent it (JSON text of one event
' object, as in the "events" array of a webhook).
SUB LineFakeEvent (json AS STRING)
    lngFaked = -1
    IF lngStop = 1 THEN lngStop = 0
    lnQueue lnJson$(json)
END SUB

'-------------------------------------------------------------------------------
' The module's own
'-------------------------------------------------------------------------------

' The request to the webhook path: check its signature, answer it, and put
' its events in the queue.
SUB lnTakeWebhook
    DIM body AS STRING, h AS INTEGER, n AS LONG, i AS LONG
    body = RequestBody
    IF lngSecret = "" THEN
        IF NOT lngNoSecret THEN PRINT "linebot: no channel secret (LineSecret secret$): webhook requests are refused": lngNoSecret = -1
        ReplyStatus 500, "no channel secret"
        EXIT SUB
    END IF
    IF NOT LineSignatureValid(body, RequestHeader("x-line-signature")) THEN
        lngBad = lngBad + 1
        ReplyStatus 401, "bad signature"
        EXIT SUB
    END IF
    h = Json_Parse(body)
    IF h = 0 THEN ReplyStatus 400, "not JSON": EXIT SUB
    n = Json_Count(h, "events")
    FOR i = 0 TO n - 1
        lnQueue Json_Stringify(Json_Get(h, "events[" + LTRIM$(STR$(i)) + "]"))
    NEXT
    Json_Free h
    ReplyJson "{}"
END SUB

' Puts an event at the end of the queue. It grows as needed: LINE was told
' the event has arrived and does not send it again.
SUB lnQueue (json AS STRING)
    DIM i AS LONG
    IF lngQAt + lngQN = UBOUND(lngQ) THEN
        IF lngQAt > lngQN THEN
            FOR i = 1 TO lngQN: lngQ(i) = lngQ(lngQAt + i): lngQ(lngQAt + i) = "": NEXT
            lngQAt = 0
        ELSE
            REDIM _PRESERVE lngQ(1 TO UBOUND(lngQ) * 2) AS STRING
        END IF
    END IF
    lngQN = lngQN + 1: lngQ(lngQAt + lngQN) = json
END SUB

' Takes the next event of the queue as the event of this turn.
FUNCTION lnNext%
    lnNext% = 0
    IF lngCur THEN Json_Free lngCur: lngCur = 0
    lngEv = ""
    IF lngStop THEN EXIT FUNCTION
    DO WHILE lngQN > 0
        lngQAt = lngQAt + 1: lngQN = lngQN - 1
        lngEv = lngQ(lngQAt): lngQ(lngQAt) = ""
        IF lngQN = 0 THEN lngQAt = 0
        lngCur = Json_Parse(lngEv)
        IF lngCur THEN lnNext% = -1: EXIT FUNCTION
        lngEv = "" ' not JSON: the next one
    LOOP
END FUNCTION

' Adds a message to the next send (up to 5; more are dropped, and so is an
' empty one, which would break the JSON of the others).
SUB lnAdd (message AS STRING)
    DIM m AS STRING
    m = lnTrim$(message)
    IF m = "" THEN EXIT SUB
    IF lngMsgN >= lngMaxMessages THEN lngDropped = "more than 5 messages in one answer: the rest were dropped": lngError = lngDropped: EXIT SUB
    lngMsgN = lngMsgN + 1
    lngMsg(lngMsgN) = m
END SUB

' Adds a quick reply button (an action object).
SUB lnAddQuick (action AS STRING)
    IF lngQuickN >= lngMaxQuick THEN lngDropped = "more than 13 quick reply buttons: the rest were dropped": lngError = lngDropped: EXIT SUB
    lngQuickN = lngQuickN + 1
    IF lngQuick <> "" THEN lngQuick = lngQuick + ","
    lngQuick = lngQuick + "{" + lnPair("type", lnStr("action")) + "," + lnPair("action", action) + "}"
END SUB

' -1 when no message was made: nothing is sent, and the quick reply buttons
' made for it are gone too.
FUNCTION lnNothing%
    lnNothing% = (lngMsgN = 0)
    IF lngMsgN > 0 OR lngQuickN = 0 THEN EXIT FUNCTION
    lngQuickN = 0: lngQuick = "": lngDropped = ""
    lnFail "no message to send: the quick reply buttons were dropped"
END FUNCTION

' The messages made, as a JSON array, the quick replies on the last one;
' they are gone after this.
FUNCTION lnMessages$
    DIM a AS STRING, i AS LONG, m AS STRING
    FOR i = 1 TO lngMsgN
        m = lngMsg(i)
        IF i = lngMsgN AND lngQuick <> "" THEN
            m = LEFT$(m, LEN(m) - 1) + "," + lnPair("quickReply", "{" + lnPair("items", "[" + lngQuick + "]") + "}") + "}"
        END IF
        IF i > 1 THEN a = a + ","
        a = a + m
    NEXT
    lngMsgN = 0: lngQuickN = 0: lngQuick = ""
    lnMessages$ = "[" + a + "]"
END FUNCTION

' Sends messages; LineError says when some of them were too much.
SUB lnPost (route AS STRING, body AS STRING)
    DIM r AS STRING
    r = lnApi("POST", route, body)
    IF lngOk THEN lngError = lngDropped
    lngDropped = ""
END SUB

' A request that is not made, and why.
SUB lnFail (why AS STRING)
    lngOk = 0: lngStatus = -1: lngAnswer = "": lngError = why
END SUB

' A request to a route of the Messaging API with the access token.
FUNCTION lnApi$ (verb AS STRING, route AS STRING, body AS STRING)
    lnSend verb, lngBase + route, body
    lnApi$ = lngAnswer
END FUNCTION

' One request: to the network, or kept in record mode.
SUB lnSend (verb AS STRING, url AS STRING, body AS STRING)
    DIM hd AS STRING, h AS INTEGER, st AS LONG
    IF lngToken = "" AND NOT lngRec THEN lnFail "no channel access token (LineToken token$)": EXIT SUB
    hd = "Authorization: Bearer " + lngToken
    IF body <> "" THEN hd = hd + CHR$(10) + "Content-Type: application/json"
    IF lngRec THEN
        lngRecN = lngRecN + 1
        IF lngRecN <= lngMaxRec THEN
            lngRecMethod(lngRecN) = verb: lngRecUrl(lngRecN) = url
            lngRecHead(lngRecN) = hd: lngRecBody(lngRecN) = body
        END IF
        lngAnswer = lnFakeAnswer$(url, st)
        lngStatus = st
    ELSE
        lngAnswer = Http_Request(verb, url, body, hd, 30000)
        lngStatus = Http_Status
    END IF
    lngOk = 0: lngError = ""
    IF lngStatus = -1 THEN
        IF lngRec THEN lngError = "no answer" ELSE lngError = "no answer: " + LastError
        EXIT SUB
    END IF
    IF lngStatus >= 200 AND lngStatus < 300 THEN
        lngOk = -1
    ELSE
        h = Json_Parse(lngAnswer)
        IF h THEN
            lngError = Json_Str(h, "message")
            IF Json_Count(h, "details") > 0 THEN lngError = lngError + ": " + Json_Str(h, "details[0].property") + " " + Json_Str(h, "details[0].message")
            Json_Free h
        END IF
        IF lngError = "" THEN lngError = "HTTP" + STR$(lngStatus)
    END IF
END SUB

' The answer to a request in record mode; st gets its status.
FUNCTION lnFakeAnswer$ (url AS STRING, st AS LONG)
    DIM i AS LONG, a AS STRING
    IF lngFakeN > 0 THEN
        a = lngFake(1): st = lngFakeSt(1)
        FOR i = 1 TO lngFakeN - 1: lngFake(i) = lngFake(i + 1): lngFakeSt(i) = lngFakeSt(i + 1): NEXT
        lngFakeN = lngFakeN - 1
        IF st = 0 THEN st = 200
        IF RIGHT$(url, 8) <> "/content" THEN a = lnJson$(a)
        lnFakeAnswer$ = a
        EXIT FUNCTION
    END IF
    st = 200
    IF INSTR(url, "/v2/bot/profile/") THEN
        lnFakeAnswer$ = "{" + lnPair("userId", lnStr(MID$(url, _INSTRREV(url, "/") + 1))) + "," + lnPair("displayName", lnStr("Tester")) + "}"
    ELSEIF RIGHT$(url, 8) = "/content" THEN
        lnFakeAnswer$ = "content bytes"
    ELSE
        lnFakeAnswer$ = "{}"
    END IF
END FUNCTION

' A field of the event of this turn as text.
FUNCTION lnGet$ (path AS STRING)
    IF lngCur = 0 THEN EXIT FUNCTION
    lnGet$ = Json_Str(lngCur, path)
END FUNCTION

FUNCTION lnNoSlash$ (url AS STRING)
    DIM u AS STRING
    u = url
    DO WHILE RIGHT$(u, 1) = "/"
        u = LEFT$(u, LEN(u) - 1)
    LOOP
    lnNoSlash$ = u
END FUNCTION

' The first word of text.
FUNCTION lnFirstWord$ (text AS STRING)
    DIM p AS LONG
    p = lnWordEnd(text)
    IF p = 0 THEN lnFirstWord$ = text ELSE lnFirstWord$ = LEFT$(text, p - 1)
END FUNCTION

' Where the first word of text ends (0 when it is all one word).
FUNCTION lnWordEnd& (text AS STRING)
    DIM i AS LONG, c AS LONG
    FOR i = 1 TO LEN(text)
        c = ASC(text, i)
        IF c = 32 OR c = 10 OR c = 13 OR c = 9 THEN lnWordEnd& = i: EXIT FUNCTION
    NEXT
    lnWordEnd& = 0
END FUNCTION

' text without spaces, tabs and line breaks at both ends.
FUNCTION lnTrim$ (text AS STRING)
    DIM a AS LONG, b AS LONG
    a = 1: b = LEN(text)
    DO WHILE a <= b
        IF INSTR(" " + CHR$(9) + CHR$(10) + CHR$(13), MID$(text, a, 1)) = 0 THEN EXIT DO
        a = a + 1
    LOOP
    DO WHILE b >= a
        IF INSTR(" " + CHR$(9) + CHR$(10) + CHR$(13), MID$(text, b, 1)) = 0 THEN EXIT DO
        b = b - 1
    LOOP
    lnTrim$ = MID$(text, a, b - a + 1)
END FUNCTION

' "name":value
FUNCTION lnPair$ (pname AS STRING, value AS STRING)
    lnPair$ = lnStr(pname) + ":" + value
END FUNCTION

' JSON text from the program. Text that starts with {' or [{' is JSON written
' with ' for " (\' for a ' inside a value); all other text stays as it is.
FUNCTION lnJson$ (text AS STRING)
    DIM r AS STRING, head AS STRING, i AS LONG, c AS LONG, q AS LONG
    FOR i = 1 TO LEN(text)
        c = ASC(text, i)
        IF c > 32 THEN head = head + CHR$(c)
        IF LEN(head) = 3 OR (c > 32 AND c <> 91 AND c <> 123) THEN EXIT FOR
    NEXT
    IF head <> "{'" AND head <> "[{'" THEN lnJson$ = text: EXIT FUNCTION
    FOR i = 1 TO LEN(text)
        c = ASC(text, i)
        IF c = 92 AND q <> 0 THEN
            i = i + 1
            IF MID$(text, i, 1) <> "'" THEN r = r + "\"
            r = r + MID$(text, i, 1)
        ELSEIF q = 0 AND (c = 39 OR c = 34) THEN
            q = c: r = r + CHR$(34)
        ELSEIF q <> 0 AND c = q THEN
            q = 0: r = r + CHR$(34)
        ELSE
            IF q = 39 AND c = 34 THEN r = r + "\"
            r = r + CHR$(c)
        END IF
    NEXT
    lnJson$ = r
END FUNCTION

' text as a JSON string, with its quotes.
FUNCTION lnStr$ (text AS STRING)
    lnStr$ = JsonText$(text)
END FUNCTION
