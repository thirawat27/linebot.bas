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
' A send has up to 5 messages: LineAddText, LineAddImage, LineAddVideo,
' LineAddLocation, LineAddButtons, LineAddCarousel, LineFlex and others make
' them, LineReply, LinePush, LineMulticast or LineBroadcast sends them.
' LineAction... is what a tap on a button does, LineSetStep and LineRemember
' what the bot remembers. The module linebot_admin has rich menus, messages to
' a part of the friends, and numbers.
'
' LineRecord turns the network off: every request to the API is kept
' (LineRecorded...) and answered by LineFakeReply. LineFakeEvent gives the
' loop an event without LINE. Tests and demos run without a channel, and
' with LinePretend against a small LINE that remembers.
'
' Names that start with ln are the module's own and may change.
'===============================================================================

'$IMPORT:'webnest'
'$IMPORT:'http'
'$IMPORT:'json'
'$IMPORT:'hash'
'$IMPORT:'strings'

CONST lngMaxRec = 512 ' requests kept in record mode
CONST lngMaxMessages = 5 ' messages in one reply or push
CONST lngMaxQuick = 13 ' quick reply buttons
CONST lngMaxIds = 500 ' users in one multicast or rich menu request
CONST lngMaxDeep = 19 ' boxes in the block of a Flex bubble
CONST lngMaxTalks = 10000 ' talks remembered

' the kinds of messages that are made in several statements
CONST lngButtons = 1, lngCarousel = 2, lngPictures = 3, lngImagemap = 4, lngFlex = 5

' the channel and the webhook
DIM SHARED lngToken AS STRING, lngSecret AS STRING, lngBase AS STRING, lngDataBase AS STRING
DIM SHARED lngPath AS STRING, lngServing AS LONG, lngStop AS LONG, lngBad AS LONG, lngNoSecret AS LONG, lngNoToken AS LONG, lngFaked AS LONG

' the events waiting: the last lngHookN of a webhook (its JSON value, and its
' text), then those of LineFakeEvent: lngQN of them, after element lngQAt
DIM SHARED lngHook AS INTEGER, lngHookN AS LONG, lngHookText AS STRING
REDIM SHARED lngQ(1 TO 64) AS STRING
DIM SHARED lngQN AS LONG, lngQAt AS LONG

' the event of this turn: its JSON value and text; and what was read of it
DIM SHARED lngCur AS INTEGER, lngEv AS STRING
DIM SHARED lngRead AS LONG, lngText AS STRING, lngCommand AS STRING, lngWho AS STRING

' the last answer
DIM SHARED lngOk AS LONG, lngError AS STRING, lngStatus AS LONG, lngAnswer AS STRING

' the messages of the next reply or push, and their quick reply buttons
DIM SHARED lngMsgN AS LONG, lngMsg(1 TO 5) AS STRING, lngQuickN AS LONG, lngQuick AS STRING
DIM SHARED lngDropped AS STRING ' what of them was too much
DIM SHARED lngQuote AS STRING, lngPut AS STRING, lngSender AS STRING, lngSilent AS LONG ' for the next message or send

' the message that is being made: its kind (0 is none), its place in lngMsg
' (0 when it was one too many), its JSON so far and its parts
DIM SHARED lngOpenKind AS LONG, lngOpenAt AS LONG, lngOpenHead AS STRING
DIM SHARED lngParts AS STRING, lngPartN AS LONG, lngLook AS STRING
DIM SHARED lngColHead AS STRING, lngColTap AS STRING, lngColItems AS STRING, lngColN AS LONG

' a Flex message: the bubbles made, the blocks of this one (1 header, 2 hero,
' 3 body, 4 footer) and the boxes that are open in the block
DIM SHARED lngFxBubbles AS STRING, lngFxBubbleN AS LONG, lngFxSize AS STRING
DIM SHARED lngFxHead(1 TO 4) AS STRING, lngFxItems(1 TO 4) AS STRING, lngFxBlock AS LONG
DIM SHARED lngFxBox(1 TO 19) AS STRING, lngFxIn(1 TO 19) AS STRING, lngFxDeep AS LONG

' the next request: headers, what its body is, more time; and how it is
' repeated
DIM SHARED lngExtra AS STRING, lngBodyType AS STRING, lngSlow AS LONG
DIM SHARED lngRetry AS LONG, lngRetryWait AS DOUBLE, lngKey AS STRING

' more of the last answer
DIM SHARED lngAnswerH AS INTEGER, lngAnswerBox AS INTEGER, lngNotJson AS LONG, lngRequestId AS STRING, lngType AS STRING
DIM SHARED lngSentTo AS LONG, lngNarrowId AS STRING ' the request of the last narrowcast

' the styles of Flex parts used last, and their JSON
DIM SHARED lngStyle(1 TO 32) AS STRING, lngStyleJson(1 TO 32) AS STRING, lngStyleAt AS LONG

' ids taken apart
REDIM SHARED lngId(1 TO 64) AS STRING
DIM SHARED lngIdN AS LONG

' what is remembered of each talk; lngTalkHead and lngTalkNext chain those
' with the same checksum of who it is
REDIM SHARED lngTalkBag(1 TO 16) AS STRING, lngTalkWho(1 TO 16) AS STRING, lngTalkUsed(1 TO 16) AS _INTEGER64
REDIM SHARED lngTalkHead(0 TO 0) AS LONG, lngTalkNext(1 TO 16) AS LONG
DIM SHARED lngTalkN AS LONG, lngTalkTime AS _INTEGER64

' record mode
DIM SHARED lngRec AS LONG, lngRecN AS LONG
DIM SHARED lngRecMethod(1 TO 512) AS STRING, lngRecUrl(1 TO 512) AS STRING
DIM SHARED lngRecHead(1 TO 512) AS STRING, lngRecBody(1 TO 512) AS STRING
DIM SHARED lngPretend AS LONG, lngWorld AS STRING, lngWorldN AS LONG, lngWorldMsg AS LONG, lngWorldMenu AS LONG, lngFakeId AS LONG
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
        IF lnTurn(0.5) THEN LinePoll% = -1: EXIT FUNCTION
        IF lngStop THEN LinePoll% = 0: EXIT FUNCTION
        IF NOT lngServing THEN
            IF NOT lngRec AND NOT lngFaked THEN PRINT "linebot: no webhook (LineWebhook port)"
            LinePoll% = 0: EXIT FUNCTION
        END IF
    LOOP
END FUNCTION

' Like LinePoll but never waits: -1 when an event is there now, else 0. For
' a program that does something else too.
FUNCTION LineCheck%
    LineCheck% = lnTurn(0)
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
' "leave", "memberJoined", "memberLeft", "unsend", "videoPlayComplete",
' "messageEdited", "beacon", "accountLink", "membership", ...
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
    lnReadText
    LineText$ = lngText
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
    lnReadText
    LineCommandName$ = lngCommand
END FUNCTION

' The text after the command: "/say hello there" gives "hello there".
FUNCTION LineArgs$
    DIM t AS STRING, p AS LONG
    IF LineCommandName$ = "" THEN EXIT FUNCTION
    t = Str_Trim(LineText$)
    p = lnWordEnd(t)
    IF p THEN LineArgs$ = Str_Trim(MID$(t, p))
END FUNCTION

' The people who joined ("memberJoined") or left ("memberLeft") a group or
' room: their ids with commas between, as LineMulticast takes them.
FUNCTION LineMemberIds$
    DIM l AS STRING
    IF lngCur = 0 THEN EXIT FUNCTION
    l = "joined.members"
    IF lnGet("type") = "memberLeft" THEN l = "left.members"
    LineMemberIds$ = lnIds$(lngCur, l, ".userId")
END FUNCTION

' The date a user picked with a LineActionDate button: "2026-12-31", "18:30"
' or "2026-12-31T18:30", as the mode of the button was ("" for others).
FUNCTION LinePostbackDate$
    DIM d AS STRING
    d = lnGet("postback.params.date")
    IF d = "" THEN d = lnGet("postback.params.time")
    IF d = "" THEN d = lnGet("postback.params.datetime")
    LinePostbackDate$ = d
END FUNCTION

' -1 when the message mentions the bot (@name of the bot, in a group).
FUNCTION LineMentioned%
    DIM i AS LONG
    LineMentioned% = 0
    IF lngCur = 0 THEN EXIT FUNCTION
    FOR i = 0 TO Json_Count(lngCur, "message.mention.mentionees") - 1
        IF lnGet("message.mention.mentionees[" + lnInt$(i) + "].isSelf") = "true" THEN LineMentioned% = -1: EXIT FUNCTION
    NEXT
END FUNCTION

' The id of the message a user took back ("unsend"): forget what it said.
FUNCTION LineUnsentId$
    LineUnsentId$ = lnGet("unsend.messageId")
END FUNCTION

' The trackingId$ of the LineAddVideo a user watched to its end
' ("videoPlayComplete").
FUNCTION LineTrackingId$
    LineTrackingId$ = lnGet("videoPlayComplete.trackingId")
END FUNCTION

' The place of a location message, in degrees (its words are in
' LineField("message.title") and LineField("message.address")).
FUNCTION LineLatitude#
    LineLatitude# = Json_Num(lngCur, "message.latitude")
END FUNCTION

FUNCTION LineLongitude#
    LineLongitude# = Json_Num(lngCur, "message.longitude")
END FUNCTION

' The name of a file a user sent, without folders and without signs that a
' file name may not have: safe for LineSaveContent.
FUNCTION LineFileName$
    DIM n AS STRING, r AS STRING, i AS LONG, c AS LONG
    n = lnGet("message.fileName")
    FOR i = 1 TO LEN(n)
        c = ASC(n, i)
        SELECT CASE c
            CASE 47, 92: r = "" ' / and \ : what came before was a folder
            CASE 0 TO 31, 127, 34, 42, 58, 60, 62, 63, 124: r = r + "_"
            CASE ELSE: r = r + CHR$(c)
        END SELECT
    NEXT
    DO WHILE LEFT$(r, 1) = "." OR LEFT$(r, 1) = " ": r = MID$(r, 2): LOOP
    DO WHILE RIGHT$(r, 1) = "." OR RIGHT$(r, 1) = " ": r = LEFT$(r, LEN(r) - 1): LOOP
    LineFileName$ = r
END FUNCTION

' The id of the event: the same one when LINE sends the event again.
FUNCTION LineEventId$
    LineEventId$ = lnGet("webhookEventId")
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
    IF lngEv = "" AND lngCur <> 0 THEN lngEv = Json_Stringify(lngCur)
    LineEventJson$ = lngEv
END FUNCTION

'-------------------------------------------------------------------------------
' Messages (up to 5 go out together with the next LineReply, LinePush, ...)
'-------------------------------------------------------------------------------

' A text message.
SUB LineAddText (text AS STRING)
    IF lngPut <> "" THEN lnAdd "{" + lnFilled$(text) + lnQuoted$ + "}": EXIT SUB
    lnAdd "{" + JsonField("type", "text") + "," + JsonField("text", text) + lnQuoted$ + "}"
END SUB

' A sticker: LineAddSticker "446", "1988" (see the list of stickers that bots
' may send in the LINE Developers documentation).
SUB LineAddSticker (packageId AS STRING, stickerId AS STRING)
    lnAdd "{" + JsonField("type", "sticker") + "," + JsonField("packageId", packageId) + "," + JsonField("stickerId", stickerId) + lnQuoted$ + "}"
END SUB

' A picture by its https:// URL (JPEG or PNG), with a small one for the chat
' (the same picture when previewUrl$ is left out).
SUB LineAddImage (url AS STRING, OPTIONAL previewUrl AS STRING = "")
    DIM pv AS STRING
    pv = previewUrl
    IF pv = "" THEN pv = url
    lnAdd "{" + JsonField("type", "image") + "," + JsonField("originalContentUrl", url) + "," + JsonField("previewImageUrl", pv) + "}"
END SUB

' A Flex message: contents$ is a bubble or carousel as JSON text (from the
' Flex Message Simulator); altText$ shows in notifications.
SUB LineAddFlex (altText AS STRING, contents AS STRING)
    lnAdd "{" + JsonField("type", "flex") + "," + JsonField("altText", altText) + "," + JsonPair("contents", lnJson$(contents)) + "}"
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
    lnAddQuick "{" + JsonField("type", "message") + "," + JsonField("label", label) + "," + JsonField("text", t) + "}", ""
END SUB

' A quick reply button that sends a postback (LinePostback(data$) is -1)
' and shows displayText$ in the chat when it is given.
SUB LineQuickPostback (label AS STRING, pbData AS STRING, OPTIONAL displayText AS STRING = "")
    DIM a AS STRING
    a = "{" + JsonField("type", "postback") + "," + JsonField("label", label) + "," + JsonField("data", pbData)
    IF displayText <> "" THEN a = a + "," + JsonField("displayText", displayText)
    lnAddQuick a + "}", ""
END SUB

' A video by its https:// URL (mp4), with a picture for the chat (JPEG or
' PNG). With trackingId$ a "videoPlayComplete" event comes when the user has
' watched it (one-to-one chats only).
SUB LineAddVideo (url AS STRING, previewUrl AS STRING, OPTIONAL trackingId AS STRING = "")
    lnAdd "{" + JsonField("type", "video") + "," + JsonField("originalContentUrl", url) + "," + JsonField("previewImageUrl", previewUrl) + lnMore("trackingId", trackingId) + "}"
END SUB

' A sound by its https:// URL (mp3 or m4a) and its length in milliseconds.
SUB LineAddAudio (url AS STRING, milliseconds AS LONG)
    lnAdd "{" + JsonField("type", "audio") + "," + JsonField("originalContentUrl", url) + "," + JsonPair("duration", lnInt$(milliseconds)) + "}"
END SUB

' A place on the map: LineAddLocation "Our shop", "1 Rama I Road, Bangkok",
' 13.7466, 100.5347. Neither text may be empty.
SUB LineAddLocation (title AS STRING, address AS STRING, latitude AS DOUBLE, longitude AS DOUBLE)
    lnAdd "{" + JsonField("type", "location") + "," + JsonField("title", title) + "," + JsonField("address", address) + "," + JsonPair("latitude", lnNum$(latitude)) + "," + JsonPair("longitude", lnNum$(longitude)) + "}"
END SUB

' The next text or sticker made answers a message with a quote of it: the
' message of this turn, or the one whose quote token is given
' (LineAnswerField("sentMessages[0].quoteToken") after a send).
'   LineQuote: LineReply "Yes, we are open."
SUB LineQuote (OPTIONAL quoteToken AS STRING = "")
    lngQuote = quoteToken
    IF lngQuote = "" THEN lngQuote = lnGet("message.quoteToken")
    IF lngQuote = "" THEN lnDrop "this message cannot be quoted (it has no quote token)"
END SUB

' {who$} in the next text made is a mention of a user, or of everybody with
' "all" (in groups and rooms, with LineReply and LinePush). who$ is letters,
' digits and _ (up to 20):
'   LineMention "new", LineUser: LineReply "Welcome, {new}!"
SUB LineMention (who AS STRING, userId AS STRING)
    DIM m AS STRING
    m = JsonField("type", "user") + "," + JsonField("userId", userId)
    IF userId = "all" THEN m = JsonField("type", "all")
    lnPut who, "{" + JsonField("type", "mention") + "," + JsonPair("mentionee", "{" + m + "}") + "}"
END SUB

' {what$} in the next text made is a LINE emoji (see the list of emoji that
' bots may send in the LINE Developers documentation):
'   LineEmoji "ok", "5ac1bfd5040ab15980c9b435", "001": LineReply "Done {ok}"
SUB LineEmoji (what AS STRING, productId AS STRING, emojiId AS STRING)
    lnPut what, "{" + JsonField("type", "emoji") + "," + JsonField("productId", productId) + "," + JsonField("emojiId", emojiId) + "}"
END SUB

' The messages of the next send come under this name (up to 20 characters)
' and picture (https://, PNG, as wide as high) instead of those of the bot.
SUB LineSender (senderName AS STRING, OPTIONAL iconUrl AS STRING = "")
    lngSender = ""
    IF senderName <> "" THEN lngSender = JsonField("name", senderName)
    IF iconUrl <> "" THEN lngSender = lngSender + LEFT$(",", -(lngSender <> "")) + JsonField("iconUrl", iconUrl)
END SUB

' The messages of the next send arrive without a sound or a notification.
SUB LineSilent
    lngSilent = -1
END SUB

'-------------------------------------------------------------------------------
' Actions: what a tap on a button, a picture or a part of a menu does
'-------------------------------------------------------------------------------
' Each gives an action as JSON text for LineButton, LineQuickAction,
' LineFlexButton, LineRichButton, ...:  LineButton LineActionLink("Map", url$)

' Sends text$ (label$ when it is left out) as a message of the user.
FUNCTION LineActionMessage$ (label AS STRING, OPTIONAL text AS STRING = "")
    DIM t AS STRING
    t = text
    IF t = "" THEN t = label
    LineActionMessage$ = "{" + JsonField("type", "message") + lnMore("label", label) + "," + JsonField("text", t) + "}"
END FUNCTION

' Sends a postback event with pbData$ (LinePostback(pbData$) is -1);
' displayText$ shows in the chat. inputOption$ can be "closeRichMenu",
' "openRichMenu", "openKeyboard" (with fillInText$ in it) or "openVoice".
FUNCTION LineActionPostback$ (label AS STRING, pbData AS STRING, OPTIONAL displayText AS STRING = "", OPTIONAL inputOption AS STRING = "", OPTIONAL fillInText AS STRING = "")
    LineActionPostback$ = "{" + JsonField("type", "postback") + lnMore("label", label) + "," + JsonField("data", pbData) + lnMore("displayText", displayText) + lnMore("inputOption", inputOption) + lnMore("fillInText", fillInText) + "}"
END FUNCTION

' Opens a URL: https:, http:, tel: (a call) or line:. desktopUrl$ is for
' LINE on a computer.
FUNCTION LineActionLink$ (label AS STRING, url AS STRING, OPTIONAL desktopUrl AS STRING = "")
    DIM d AS STRING
    IF desktopUrl <> "" THEN d = "," + JsonPair("altUri", "{" + JsonField("desktop", desktopUrl) + "}")
    LineActionLink$ = "{" + JsonField("type", "uri") + lnMore("label", label) + "," + JsonField("uri", url) + d + "}"
END FUNCTION

' Lets the user pick a "date" ("2026-12-31"), a "time" ("18:30") or a
' "datetime" ("2026-12-31T18:30"). A postback event with pbData$ brings it:
' LinePostbackDate. The first value shown and the limits are written like it.
FUNCTION LineActionDate$ (label AS STRING, pbData AS STRING, OPTIONAL mode AS STRING = "date", OPTIONAL initial AS STRING = "", OPTIONAL earliest AS STRING = "", OPTIONAL latest AS STRING = "")
    LineActionDate$ = "{" + JsonField("type", "datetimepicker") + lnMore("label", label) + "," + JsonField("data", pbData) + "," + JsonField("mode", mode) + lnMore("initial", initial) + lnMore("max", latest) + lnMore("min", earliest) + "}"
END FUNCTION

' Copies text$ to the clipboard of the phone.
FUNCTION LineActionCopy$ (label AS STRING, text AS STRING)
    LineActionCopy$ = "{" + JsonField("type", "clipboard") + lnMore("label", label) + "," + JsonField("clipboardText", text) + "}"
END FUNCTION

' Opens the camera, the photos or the map (quick reply buttons only).
FUNCTION LineActionCamera$ (label AS STRING)
    LineActionCamera$ = "{" + JsonField("type", "camera") + "," + JsonField("label", label) + "}"
END FUNCTION

FUNCTION LineActionPhotos$ (label AS STRING)
    LineActionPhotos$ = "{" + JsonField("type", "cameraRoll") + "," + JsonField("label", label) + "}"
END FUNCTION

FUNCTION LineActionLocation$ (label AS STRING)
    LineActionLocation$ = "{" + JsonField("type", "location") + "," + JsonField("label", label) + "}"
END FUNCTION

' Changes to the rich menu with an alias (LineRichMenuAlias), and sends a
' postback event with pbData$ (rich menus only).
FUNCTION LineActionRichMenu$ (label AS STRING, aliasId AS STRING, pbData AS STRING)
    LineActionRichMenu$ = "{" + JsonField("type", "richmenuswitch") + lnMore("label", label) + "," + JsonField("richMenuAliasId", aliasId) + "," + JsonField("data", pbData) + "}"
END FUNCTION

' A quick reply button with any action, and a small picture on it (https://,
' PNG): LineQuickAction LineActionCamera("Take a photo")
SUB LineQuickAction (action AS STRING, OPTIONAL iconUrl AS STRING = "")
    lnAddQuick lnJson$(action), iconUrl
END SUB

'-------------------------------------------------------------------------------
' Template messages: a text or pictures with buttons under them
'-------------------------------------------------------------------------------

' A text with up to 4 buttons (a LineButton for each after it), and a title
' and a picture when they are given. altText$ shows in notifications ("" is
' the text). shape$ is "rectangle" or "square", fit$ "cover" or "contain".
SUB LineAddButtons (altText AS STRING, text AS STRING, OPTIONAL title AS STRING = "", OPTIONAL imageUrl AS STRING = "", OPTIONAL shape AS STRING = "", OPTIONAL fit AS STRING = "")
    lnOpen lngButtons, lnTemplate$(altText, text)
    lngLook = lnMore("imageAspectRatio", shape) + lnMore("imageSize", fit)
    lnColumn text, title, imageUrl
END SUB

' A question with two buttons:
'   LineAddConfirm "", "Sure?", LineActionMessage("Yes"), LineActionMessage("No")
SUB LineAddConfirm (altText AS STRING, text AS STRING, action1 AS STRING, action2 AS STRING)
    lnAdd lnTemplate$(altText, text) + "," + JsonPair("template", "{" + JsonField("type", "confirm") + "," + JsonField("text", text) + "," + JsonPair("actions", "[" + lnJson$(action1) + "," + lnJson$(action2) + "]") + "}") + "}"
END SUB

' Up to 10 columns to move through sideways: a LineColumn for each after it,
' with its LineButton lines.
SUB LineAddCarousel (altText AS STRING, OPTIONAL shape AS STRING = "", OPTIONAL fit AS STRING = "")
    lnOpen lngCarousel, lnTemplate$(altText, "")
    lngLook = lnMore("imageAspectRatio", shape) + lnMore("imageSize", fit)
END SUB

' A column of a LineAddCarousel, with up to 3 buttons. LINE wants the same
' number of buttons in every column, and a title or picture in all or none.
SUB LineColumn (text AS STRING, OPTIONAL title AS STRING = "", OPTIONAL imageUrl AS STRING = "")
    IF lngOpenKind <> lngCarousel THEN lnDrop "LineColumn goes after LineAddCarousel": EXIT SUB
    lnEndColumn
    lnColumn text, title, imageUrl
END SUB

' A button of the LineAddButtons or LineColumn before it.
SUB LineButton (action AS STRING)
    DIM most AS LONG
    IF lngColHead = "" THEN lnDrop "LineButton goes after LineAddButtons or LineColumn": EXIT SUB
    most = 3
    IF lngOpenKind = lngButtons THEN most = 4
    IF lngColN >= most THEN lnDrop "more than" + STR$(most) + " buttons: the rest were dropped": EXIT SUB
    lngColN = lngColN + 1
    lnJoin lngColItems, lnJson$(action)
END SUB

' What a tap on the picture, title or text of the LineAddButtons or
' LineColumn before it does.
SUB LineTap (action AS STRING)
    IF lngColHead = "" THEN lnDrop "LineTap goes after LineAddButtons or LineColumn": EXIT SUB
    lngColTap = "," + JsonPair("defaultAction", lnJson$(action))
END SUB

' Up to 10 square pictures to move through sideways, each with an action: a
' LinePicture for each after it.
SUB LineAddPictures (altText AS STRING)
    lnOpen lngPictures, lnTemplate$(altText, "")
END SUB

SUB LinePicture (imageUrl AS STRING, action AS STRING)
    IF lngOpenKind <> lngPictures THEN lnDrop "LinePicture goes after LineAddPictures": EXIT SUB
    lnPart "{" + JsonField("imageUrl", imageUrl) + "," + JsonPair("action", lnJson$(action)) + "}", 10, "pictures"
END SUB

'-------------------------------------------------------------------------------
' Imagemaps: a picture with places to tap
'-------------------------------------------------------------------------------

' A picture 1040 wide and height& high, whose parts LineMapLink,
' LineMapMessage and LineMapCopy after it make tappable (up to 50). LINE
' loads it as baseUrl$/240, /300, /460, /700 and /1040 (its widths; JPEG or
' PNG, no .jpg in the URL).
SUB LineAddImagemap (altText AS STRING, baseUrl AS STRING, OPTIONAL height AS LONG = 1040)
    lnOpen lngImagemap, "{" + JsonField("type", "imagemap") + "," + JsonField("baseUrl", baseUrl) + "," + JsonField("altText", altText) + "," + JsonPair("baseSize", "{" + JsonPair("width", "1040") + "," + JsonPair("height", lnInt$(height)) + "}")
END SUB

' The part at x, y (from the top left), w wide and h high opens a URL ...
SUB LineMapLink (x AS LONG, y AS LONG, w AS LONG, h AS LONG, url AS STRING, OPTIONAL label AS STRING = "")
    lnMapPart JsonField("type", "uri") + lnMore("label", label) + "," + JsonField("linkUri", url), x, y, w, h
END SUB

' ... sends text$ as a message of the user ...
SUB LineMapMessage (x AS LONG, y AS LONG, w AS LONG, h AS LONG, text AS STRING, OPTIONAL label AS STRING = "")
    lnMapPart JsonField("type", "message") + lnMore("label", label) + "," + JsonField("text", text), x, y, w, h
END SUB

' ... or copies text$.
SUB LineMapCopy (x AS LONG, y AS LONG, w AS LONG, h AS LONG, text AS STRING, OPTIONAL label AS STRING = "")
    lnMapPart JsonField("type", "clipboard") + lnMore("label", label) + "," + JsonField("clipboardText", text), x, y, w, h
END SUB

' A video (https://, mp4) that plays on the picture, and a link with a label
' that shows when it has ended.
SUB LineMapVideo (x AS LONG, y AS LONG, w AS LONG, h AS LONG, url AS STRING, previewUrl AS STRING, OPTIONAL linkUrl AS STRING = "", OPTIONAL linkLabel AS STRING = "")
    DIM v AS STRING
    IF lngOpenKind <> lngImagemap THEN lnDrop "LineMapVideo goes after LineAddImagemap": EXIT SUB
    v = JsonField("originalContentUrl", url) + "," + JsonField("previewImageUrl", previewUrl) + "," + lnArea$("area", x, y, w, h)
    IF linkUrl <> "" THEN v = v + "," + JsonPair("externalLink", "{" + JsonField("linkUri", linkUrl) + "," + JsonField("label", linkLabel) + "}")
    lngLook = "," + JsonPair("video", "{" + v + "}")
END SUB

'-------------------------------------------------------------------------------
' Flex messages in plain statements
'-------------------------------------------------------------------------------
'   LineFlex "Your table"
'   LineFlexText "Table 4", "bold xl"
'   LineFlexRow "Guests", "2"
'   LineFlexFooter
'   LineFlexButton LineActionPostback("Cancel", "cancel=4"), "secondary"
'   LineReply
'
' style$ is words with spaces between. Short ones: a colour (#06C755), a size
' (xxs xs sm md lg xl xxl 3xl 4xl 5xl, full for a picture), bold, italic,
' underline, line-through, nowrap, start, center, end, top, bottom, primary,
' secondary, link, cover, fit, 20:13 (a picture's shape). Any other property
' of the part is written name=value: margin=md flex=2 cornerRadius=8px.

' Starts a Flex message with one bubble. altText$ shows in notifications;
' size$ is nano, micro, deca, hecto, kilo, mega (LINE's default) or giga.
SUB LineFlex (altText AS STRING, OPTIONAL size AS STRING = "")
    lnOpen lngFlex, "{" + JsonField("type", "flex") + "," + JsonField("altText", altText)
    lngFxSize = size
END SUB

' Another bubble beside those before it: the message becomes a carousel (up
' to 12 bubbles of the same size).
SUB LineFlexBubble
    IF lnNoFlex("LineFlexBubble") THEN EXIT SUB
    lnEndBubble
END SUB

' What comes next goes to this block of the bubble: the header, the body
' (where everything goes when no block is named) or the footer. style$ is
' that of a box; it counts when the block is named first.
SUB LineFlexHeader (OPTIONAL style AS STRING = "")
    lnBlock 1, "LineFlexHeader", style
END SUB

SUB LineFlexBody (OPTIONAL style AS STRING = "")
    lnBlock 3, "LineFlexBody", style
END SUB

SUB LineFlexFooter (OPTIONAL style AS STRING = "")
    lnBlock 4, "LineFlexFooter", style
END SUB

' A picture (https://) across the top of the bubble, 20:13 unless style$
' says so, and what a tap on it does.
SUB LineFlexHero (url AS STRING, OPTIONAL style AS STRING = "", OPTIONAL action AS STRING = "")
    IF lnNoFlex("LineFlexHero") THEN EXIT SUB
    lngFxHead(2) = "{" + JsonField("type", "image") + "," + JsonField("url", url) + lnStyle$("image", "full 20:13 cover " + style) + lnTapped$(action) + "}"
END SUB

' A video (https://, mp4) across the top of the bubble instead, its picture
' before it plays, and its shape. Not in a carousel, nor in small bubbles
' (kilo, mega and giga have it).
SUB LineFlexVideo (url AS STRING, previewUrl AS STRING, OPTIONAL shape AS STRING = "16:9")
    IF lnNoFlex("LineFlexVideo") THEN EXIT SUB
    lngFxHead(2) = "{" + JsonField("type", "video") + "," + JsonField("url", url) + "," + JsonField("previewUrl", previewUrl) + "," + JsonPair("altContent", "{" + JsonField("type", "image") + "," + JsonField("url", previewUrl) + lnStyle$("image", "full cover " + shape) + "}") + "," + JsonField("aspectRatio", shape) + "}"
END SUB

' A text. Long ones go on in the next line (nowrap: cut off with ...).
SUB LineFlexText (text AS STRING, OPTIONAL style AS STRING = "", OPTIONAL action AS STRING = "")
    IF lnNoFlex("LineFlexText") THEN EXIT SUB
    lnFlexPart "{" + JsonField("type", "text") + "," + JsonField("text", text) + lnStyle$("text", "wrap=true " + style) + lnTapped$(action) + "}"
END SUB

' Two texts on one line: left$ at the left, right$ at the right.
SUB LineFlexRow (leftText AS STRING, rightText AS STRING, OPTIONAL leftStyle AS STRING = "", OPTIONAL rightStyle AS STRING = "")
    IF lnNoFlex("LineFlexRow") THEN EXIT SUB
    lnRow leftText, rightText, leftStyle, rightStyle, ""
END SUB

' A picture (https://, JPEG or PNG) inside the block or box.
SUB LineFlexImage (url AS STRING, OPTIONAL style AS STRING = "", OPTIONAL action AS STRING = "")
    IF lnNoFlex("LineFlexImage") THEN EXIT SUB
    lnFlexPart "{" + JsonField("type", "image") + "," + JsonField("url", url) + lnStyle$("image", style) + lnTapped$(action) + "}"
END SUB

' A small picture beside a text, in a LineFlexBox "baseline".
SUB LineFlexIcon (url AS STRING, OPTIONAL style AS STRING = "")
    IF lnNoFlex("LineFlexIcon") THEN EXIT SUB
    lnFlexPart "{" + JsonField("type", "icon") + "," + JsonField("url", url) + lnStyle$("icon", style) + "}"
END SUB

' A button: LineFlexButton LineActionLink("Open", url$), "primary #06C755"
SUB LineFlexButton (action AS STRING, OPTIONAL style AS STRING = "")
    IF lnNoFlex("LineFlexButton") THEN EXIT SUB
    lnFlexPart "{" + JsonField("type", "button") + "," + JsonPair("action", lnJson$(action)) + lnStyle$("button", style) + "}"
END SUB

' A line between two parts.
SUB LineFlexLine (OPTIONAL style AS STRING = "margin=md")
    IF lnNoFlex("LineFlexLine") THEN EXIT SUB
    lnFlexPart "{" + JsonField("type", "separator") + lnStyle$("separator", style) + "}"
END SUB

' A box: what comes next goes into it, "horizontal" (side by side),
' "vertical" or "baseline" (texts and icons on one line), until
' LineFlexBoxEnd. Boxes may stand in boxes.
SUB LineFlexBox (layout AS STRING, OPTIONAL style AS STRING = "", OPTIONAL action AS STRING = "")
    DIM l AS STRING
    IF lnNoFlex("LineFlexBox") THEN EXIT SUB
    IF lngFxBlock = 0 THEN lnBlock 3, "", ""
    l = LCASE$(layout)
    IF l <> "horizontal" AND l <> "vertical" AND l <> "baseline" THEN lnDrop "LineFlexBox: no layout " + layout + " (horizontal, vertical, baseline)": l = "vertical"
    lngFxDeep = lngFxDeep + 1
    IF lngFxDeep > lngMaxDeep THEN lnDrop "boxes in more than 20 levels: the rest were dropped": EXIT SUB
    lngFxBox(lngFxDeep) = "{" + JsonField("type", "box") + "," + JsonField("layout", l) + lnStyle$("box", style) + lnTapped$(action)
    lngFxIn(lngFxDeep) = ""
END SUB

SUB LineFlexBoxEnd
    DIM b AS STRING
    IF lnNoFlex("LineFlexBoxEnd") THEN EXIT SUB
    IF lngFxDeep = 0 THEN lnDrop "LineFlexBoxEnd without LineFlexBox": EXIT SUB
    IF lngFxDeep > lngMaxDeep THEN lngFxDeep = lngFxDeep - 1: EXIT SUB
    b = lngFxBox(lngFxDeep) + "," + JsonPair("contents", "[" + lngFxIn(lngFxDeep) + "]") + "}"
    lngFxDeep = lngFxDeep - 1
    lnFlexPart b
END SUB

' Any other component as JSON text.
SUB LineFlexJson (component AS STRING)
    IF lnNoFlex("LineFlexJson") THEN EXIT SUB
    IF Str_Trim(component) <> "" THEN lnFlexPart lnJson$(component)
END SUB

' Ready layouts, made with the statements above: more of them may follow.

' A receipt: its title, the shop, a small note (the date), then a
' LineReceiptItem for each line and a LineReceiptTotal.
SUB LineReceipt (title AS STRING, shop AS STRING, OPTIONAL note AS STRING = "", OPTIONAL altText AS STRING = "")
    DIM alt AS STRING
    alt = altText
    IF alt = "" THEN alt = title + " " + shop
    LineFlex alt
    IF title <> "" THEN LineFlexText title, "bold sm #06C755"
    IF shop <> "" THEN LineFlexText shop, "bold xl margin=md"
    IF note <> "" THEN LineFlexText note, "xs #888888"
    LineFlexLine "margin=lg"
END SUB

SUB LineReceiptItem (item AS STRING, amount AS STRING)
    IF lnNoFlex("LineReceiptItem") THEN EXIT SUB
    lnRow item, amount, "sm #555555", "sm #111111", "margin=md"
END SUB

SUB LineReceiptTotal (amount AS STRING, OPTIONAL label AS STRING = "Total")
    IF lnNoFlex("LineReceiptTotal") THEN EXIT SUB
    LineFlexLine "margin=lg"
    lnRow label, amount, "bold", "bold", "margin=lg"
END SUB

' A card: a picture ("" for none), a title and a text, then its
' LineCardButton lines. LineNextCard puts another one beside it.
SUB LineCard (title AS STRING, text AS STRING, OPTIONAL imageUrl AS STRING = "", OPTIONAL altText AS STRING = "")
    DIM alt AS STRING
    alt = altText
    IF alt = "" THEN alt = title
    LineFlex alt
    lnCard title, text, imageUrl
END SUB

SUB LineNextCard (title AS STRING, text AS STRING, OPTIONAL imageUrl AS STRING = "")
    IF lnNoFlex("LineNextCard") THEN EXIT SUB
    lnEndBubble
    lnCard title, text, imageUrl
END SUB

SUB LineCardButton (action AS STRING, OPTIONAL style AS STRING = "primary #06C755")
    IF lnNoFlex("LineCardButton") THEN EXIT SUB
    lnBlock 4, "", "spacing=sm"
    LineFlexButton action, "sm " + style
END SUB

' A menu: a title and a picture ("" for none), then a LineMenuItem for each
' thing with its price and what a tap on it does.
SUB LineMenu (title AS STRING, OPTIONAL imageUrl AS STRING = "", OPTIONAL altText AS STRING = "")
    DIM alt AS STRING
    alt = altText
    IF alt = "" THEN alt = title
    LineFlex alt
    IF imageUrl <> "" THEN LineFlexHero imageUrl
    LineFlexText title, "bold xl"
END SUB

SUB LineMenuItem (item AS STRING, price AS STRING, OPTIONAL action AS STRING = "")
    IF lnNoFlex("LineMenuItem") THEN EXIT SUB
    LineFlexLine
    LineFlexBox "horizontal", "margin=md", action
    LineFlexText item, "flex=3"
    IF price <> "" THEN LineFlexText price, "flex=2 end bold #06C755"
    LineFlexBoxEnd
END SUB

'-------------------------------------------------------------------------------
' Sending
'-------------------------------------------------------------------------------

' Answers the event of this turn with the messages made (and text$ as one
' more text message when it is given). Free of charge.
SUB LineReply (OPTIONAL text AS STRING = "")
    DIM b AS STRING
    IF text <> "" THEN LineAddText text
    IF lnNothing THEN EXIT SUB
    b = "{" + JsonPair("replyToken", JsonText(LineReplyToken$)) + "," + JsonPair("messages", lnMessages$) + lnTail$ + "}"
    lnPost "/v2/bot/message/reply", b
    IF lngCur = 0 AND lngError = "" THEN lngError = "no event to answer: LineReply works in the turn of an event"
END SUB

' Sends the messages made (and text$) to a user, group or room at any time.
' Counts toward the monthly message limit of the channel.
SUB LinePush (toId AS STRING, OPTIONAL text AS STRING = "")
    DIM b AS STRING
    IF text <> "" THEN LineAddText text
    IF lnNothing THEN EXIT SUB
    b = "{" + JsonField("to", toId) + "," + JsonPair("messages", lnMessages$) + lnTail$ + "}"
    lnPost "/v2/bot/message/push", b
END SUB

' Sends the messages made (and text$) to many users at once: their ids with
' commas or spaces between. LINE takes 500 in one request: more go out in
' parts, until one fails (LineMulticastSent tells how many users got it).
SUB LineMulticast (userIds AS STRING, OPTIONAL text AS STRING = "")
    DIM m AS STRING, firstKey AS STRING, note AS STRING, n AS LONG, parts AS LONG, p AS LONG, first AS LONG, last AS LONG
    IF text <> "" THEN LineAddText text
    lngSentTo = 0
    IF lnNothing THEN EXIT SUB
    lnSplit userIds
    n = lngIdN: parts = (n + lngMaxIds - 1) \ lngMaxIds
    IF parts < 1 THEN parts = 1
    m = JsonPair("messages", lnMessages$) + lnTail$
    firstKey = lngKey: note = lngDropped
    FOR p = 1 TO parts
        first = (p - 1) * lngMaxIds + 1: last = first + lngMaxIds - 1
        IF last > n THEN last = n
        IF p > 1 AND firstKey <> "" THEN lngKey = lnPartKey$(firstKey, p)
        lnPost "/v2/bot/message/multicast", "{" + JsonPair("to", lnIdList$(first, last)) + "," + m + "}"
        IF NOT lngOk THEN
            IF parts > 1 THEN lngError = "users" + STR$(first) + " to" + STR$(last) + ": " + lngError
            EXIT SUB
        END IF
        lngSentTo = last
    NEXT
    lngError = note
END SUB

' Sends the messages made (and text$) to every friend of the bot.
SUB LineBroadcast (OPTIONAL text AS STRING = "")
    IF text <> "" THEN LineAddText text
    IF lnNothing THEN EXIT SUB
    lnPost "/v2/bot/message/broadcast", "{" + JsonPair("messages", lnMessages$) + lnTail$ + "}"
END SUB

' The display name of a user (from their profile; "" when it cannot be read).
' With groupId$ (LineGroup) also that of a member who is not a friend.
FUNCTION LineDisplayName$ (userId AS STRING, OPTIONAL groupId AS STRING = "")
    IF userId = "" THEN EXIT FUNCTION
    LineDisplayName$ = lnAsk$(lnProfileRoute$(userId, groupId), "displayName")
END FUNCTION

' The bytes of an image, video, audio or file a user sent (LineMessageId).
' LineOk is 0 while LINE is still preparing a long video.
FUNCTION LineContent$ (messageId AS STRING)
    lnSend "GET", lngDataBase + "/v2/bot/message/" + UrlEncode(messageId) + "/content", ""
    lnNotReady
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

' The last answer of LINE (JSON text, or the bytes of a content).
FUNCTION LineAnswer$
    LineAnswer$ = lngAnswer
END FUNCTION

' A field of the last answer by its path: LineAnswerField("displayName"),
' LineAnswerField("sentMessages[0].id") ("" when there is none).
FUNCTION LineAnswerField$ (path AS STRING)
    IF lnParsed THEN LineAnswerField$ = Json_Str(lngAnswerH, path)
END FUNCTION

' The id LINE gave the last request (X-Line-Request-Id): keep it to ask
' about a narrowcast later, or for the support of LINE.
FUNCTION LineRequestId$
    LineRequestId$ = lngRequestId
END FUNCTION

' How many users the last LineMulticast went to: with LineOk 0, the ids after
' that many have not got it.
FUNCTION LineMulticastSent&
    LineMulticastSent& = lngSentTo
END FUNCTION

' Asks LINE whether the messages made so far are right for "reply", "push",
' "multicast", "narrowcast" or "broadcast", without sending them; they stay
' for the next send. LineError says what is wrong.
FUNCTION LineMessagesValid% (OPTIONAL kind AS STRING = "push")
    DIM r AS STRING
    LineMessagesValid% = 0
    IF INSTR("|reply|push|multicast|narrowcast|broadcast|", "|" + LCASE$(kind) + "|") = 0 THEN lnFail "no kind " + kind + " (reply, push, multicast, narrowcast, broadcast)": EXIT FUNCTION
    lnClose
    IF lngMsgN = 0 THEN lnFail "no message to check": EXIT FUNCTION
    r = lnApi("POST", "/v2/bot/message/validate/" + LCASE$(kind), "{" + JsonPair("messages", lnMessageList$) + "}")
    LineMessagesValid% = lngOk
END FUNCTION

'-------------------------------------------------------------------------------
' Safe repeats
'-------------------------------------------------------------------------------

' From now on a request is made again, up to times& more, when that is safe:
' LINE was busy (status 429, but not a used up monthly limit), or it gave no
' answer or an error of its own (5xx) to a LinePush, LineMulticast,
' LineNarrowcast, LineBroadcast (they get a retry key, so that nobody gets a
' message twice) or a question. The first wait is waitSeconds, each one after
' it twice as long, up to a minute; the program stands still meanwhile.
' LineRetry 0 turns it off (as at the start).
SUB LineRetry (times AS LONG, OPTIONAL waitSeconds AS DOUBLE = 1)
    lngRetry = times
    IF lngRetry < 0 THEN lngRetry = 0
    IF lngRetry > 20 THEN lngRetry = 20
    lngRetryWait = waitSeconds
    IF lngRetryWait < 0 THEN lngRetryWait = 0
END SUB

' A new key for LineRetryKey (a random UUID).
FUNCTION LineNewRetryKey$
    LineNewRetryKey$ = Uuid$
END FUNCTION

' The next push, multicast, narrowcast or broadcast has this retry key. When
' the program makes the same send again with the same key within 24 hours
' (after a crash, say), LINE does not send it twice: LineOk is -1 and
' LineStatus 409.
SUB LineRetryKey (retryKey AS STRING)
    lngKey = LCASE$(Str_Trim(retryKey))
    IF NOT lnIsUuid(lngKey) THEN lngKey = "?"
END SUB

'-------------------------------------------------------------------------------
' People, groups and the bot itself
'-------------------------------------------------------------------------------

' Asks for the profile of a user (of a member of a group or room, friend or
' not, when groupId$ is given) and gives -1 when it came:
'   IF LineProfile(LineUser) THEN PRINT LineAnswerField("displayName")
' Also "pictureUrl", and for friends "statusMessage" and "language".
FUNCTION LineProfile% (userId AS STRING, OPTIONAL groupId AS STRING = "")
    DIM r AS STRING
    LineProfile% = 0
    IF userId = "" THEN lnFail "no user": EXIT FUNCTION
    r = lnApi("GET", lnProfileRoute$(userId, groupId), "")
    LineProfile% = lngOk
END FUNCTION

' The name of a group (rooms have none).
FUNCTION LineGroupName$ (groupId AS STRING)
    IF groupId = "" THEN lnFail "no group": EXIT FUNCTION
    LineGroupName$ = lnAsk$(lnChat$(groupId) + "/summary", "groupName")
END FUNCTION

' How many people are in a group or room, without the bot.
FUNCTION LineMemberCount& (groupId AS STRING)
    IF groupId = "" THEN lnFail "no group": EXIT FUNCTION
    LineMemberCount& = NumberOf(lnAsk$(lnChat$(groupId) + "/members/count", "count"), 0, 0, 2147483647)
END FUNCTION

' The bot leaves a group or room.
SUB LineLeave (groupId AS STRING)
    IF groupId = "" THEN lnFail "no group": EXIT SUB
    lnDo "POST", lnChat$(groupId) + "/leave", ""
END SUB

' Asks about the bot and gives -1 when the answer came: LineAnswerField
' ("displayName"), "basicId" (@...), "userId", "pictureUrl", "chatMode".
FUNCTION LineBotInfo%
    DIM r AS STRING
    r = lnApi("GET", "/v2/bot/info", "")
    LineBotInfo% = lngOk
END FUNCTION

' Shows the user that an answer is being made: three moving dots, until the
' next message or for seconds& (5 to 60, in steps of 5). One-to-one chats only.
SUB LineLoading (OPTIONAL seconds AS LONG = 20, OPTIONAL userId AS STRING = "")
    DIM u AS STRING, s AS LONG
    u = userId
    IF u = "" AND LineGroup$ = "" THEN u = LineUser$
    IF u = "" THEN lnFail "LineLoading needs a user (one-to-one chats only)": EXIT SUB
    s = seconds
    IF s > 60 THEN s = 60
    IF s < 5 THEN s = 5
    lnDo "POST", "/v2/bot/chat/loading/start", "{" + JsonField("chatId", u) + "," + JsonPair("loadingSeconds", lnInt$(((s + 4) \ 5) * 5)) + "}"
END SUB

' Marks the message of this turn, and those before it, as read (or the one a
' message.markAsReadToken belongs to).
SUB LineMarkRead (OPTIONAL readToken AS STRING = "")
    DIM t AS STRING
    t = readToken
    IF t = "" THEN t = lnGet("message.markAsReadToken")
    IF t = "" THEN lnFail "this event has no message to mark as read": EXIT SUB
    lnDo "POST", "/v2/bot/chat/markAsRead", "{" + JsonField("markAsReadToken", t) + "}"
END SUB

'-------------------------------------------------------------------------------
' Pictures, videos and files from users
'-------------------------------------------------------------------------------

' Saves the picture, video, sound or file of the message of this turn (or of
' messageId$) in a file; preview& -1 takes the small picture of a picture or
' video. LineOk tells; LineContentType is what it is ("image/jpeg").
SUB LineSaveContent (file AS STRING, OPTIONAL messageId AS STRING = "", OPTIONAL preview AS LONG = 0)
    DIM m AS STRING, r AS STRING, f AS LONG, e AS LONG
    m = messageId
    IF m = "" THEN m = LineMessageId$
    IF m = "" THEN lnFail "no message to save": EXIT SUB
    r = "/v2/bot/message/" + UrlEncode(m) + "/content"
    IF preview THEN r = r + "/preview"
    lngSlow = -1
    lnSend "GET", lngDataBase + r, ""
    lnNotReady
    IF NOT lngOk THEN EXIT SUB
    TRY
        f = FREEFILE
        OPEN file FOR OUTPUT AS #f: CLOSE #f
        OPEN file FOR BINARY AS #f
        PUT #f, , lngAnswer
        CLOSE #f
    CATCH e
        CLOSE #f
        lngOk = 0: lngError = "cannot write " + file
    END TRY
END SUB

' -1 when a video or sound that a user sent can be fetched: LINE needs some
' time for long ones. LineError says why when it never will be.
FUNCTION LineContentReady% (OPTIONAL messageId AS STRING = "")
    DIM m AS STRING, s AS STRING
    LineContentReady% = 0
    m = messageId
    IF m = "" THEN m = LineMessageId$
    IF m = "" THEN lnFail "no message to ask about": EXIT FUNCTION
    lnSend "GET", lngDataBase + "/v2/bot/message/" + UrlEncode(m) + "/content/transcoding", ""
    IF NOT lngOk THEN EXIT FUNCTION
    s = LineAnswerField$("status")
    IF s = "failed" THEN lngOk = 0: lngError = "LINE could not prepare this content"
    LineContentReady% = (s = "succeeded")
END FUNCTION

' The Content-Type of the last answer: "image/jpeg", "video/mp4", ...
FUNCTION LineContentType$
    LineContentType$ = lngType
END FUNCTION

'-------------------------------------------------------------------------------
' What the bot remembers about a talk
'-------------------------------------------------------------------------------
' Each user has their own memory, and another one in every group. It lasts as
' long as the program runs, for the last 10000 talks.
'   IF LineStep = "name" THEN
'       LineRemember "name", LineText: LineSetStep ""
'       LineReply "Hello, " + LineRecall("name") + "!"
'   ELSEIF LineCommand("start") THEN
'       LineSetStep "name": LineReply "What is your name?"
'   END IF

' Where the talk with the user of this turn is ("" at the start).
FUNCTION LineStep$
    LineStep$ = LineRecall$("")
END FUNCTION

SUB LineSetStep (stepName AS STRING)
    LineRemember "", stepName
END SUB

' Keeps a value for the user of this turn under a name.
SUB LineRemember (what AS STRING, value AS STRING)
    DIM i AS LONG
    i = lnTalk&(-1)
    lnBagSet lngTalkBag(i), what, value
END SUB

' The value kept under a name ("" when there is none).
FUNCTION LineRecall$ (what AS STRING)
    DIM i AS LONG
    i = lnTalk&(0)
    IF i THEN LineRecall$ = lnBagGet$(lngTalkBag(i), what)
END FUNCTION

' Forgets all that was kept for the user of this turn, the step too.
SUB LineForget
    DIM i AS LONG
    i = lnTalk&(0)
    IF i THEN lngTalkBag(i) = "": lngTalkUsed(i) = 0 ' its place is the first to be taken
END SUB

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

' Like LineRecord, but the answers are those of a small LINE that remembers:
' rich menus, their pictures, aliases and users, the webhook URL, reply
' tokens that work once, retry keys, a limit of 1000 messages a month. It has
' three users (U1, U2, U3) who are friends of the bot and in every group.
' LineFakeReply still goes first. Called again, it starts anew.
SUB LinePretend
    lngRec = -1: lngPretend = -1
    lngWorld = "": lngWorldN = 0: lngWorldMsg = 0: lngWorldMenu = 0: lngNarrowId = ""
END SUB

' A text message for the loop, as if a user (in a group) had sent it.
SUB LineFakeText (text AS STRING, OPTIONAL userId AS STRING = "U1", OPTIONAL groupId AS STRING = "")
    DIM n AS STRING
    lngFakeId = lngFakeId + 1: n = lnInt$(lngFakeId)
    LineFakeEvent lnFakeHead$("message", userId, groupId) + "," + JsonPair("message", "{" + JsonField("id", n) + "," + JsonField("type", "text") + "," + JsonField("quoteToken", "fake-quote-" + n) + "," + JsonField("markAsReadToken", "fake-read-" + n) + "," + JsonField("text", text) + "}") + "}"
END SUB

' A tap on a postback button; picked$ is the date, time or both of a
' LineActionDate button.
SUB LineFakePostback (pbData AS STRING, OPTIONAL picked AS STRING = "", OPTIONAL userId AS STRING = "U1", OPTIONAL groupId AS STRING = "")
    DIM p AS STRING, k AS STRING
    lngFakeId = lngFakeId + 1
    IF picked <> "" THEN
        k = "date"
        IF INSTR(picked, ":") THEN k = "time"
        IF INSTR(picked, "T") THEN k = "datetime"
        p = "," + JsonPair("params", "{" + JsonField(k, picked) + "}")
    END IF
    LineFakeEvent lnFakeHead$("postback", userId, groupId) + "," + JsonPair("postback", "{" + JsonField("data", pbData) + p + "}") + "}"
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

' The next event as the event of this turn: -1 when there is one, now or
' within seconds.
FUNCTION lnTurn% (seconds AS DOUBLE)
    lnTurn% = 0
    IF lnNext THEN lnTurn% = -1: EXIT FUNCTION
    IF lngStop THEN
        IF lngServing THEN WebClose: lngServing = 0
        lngStop = 1 ' the loop has ended: LineFakeEvent may begin another
        EXIT FUNCTION
    END IF
    IF NOT lngServing THEN EXIT FUNCTION
    IF lngToken = "" AND NOT lngRec AND NOT lngNoToken THEN PRINT "linebot: no channel access token (LineToken token$): nothing can be sent": lngNoToken = -1
    IF WebWait(seconds) THEN
        IF Route("POST", lngPath) THEN lnTakeWebhook
    END IF
    IF lnNext THEN lnTurn% = -1
END FUNCTION

' The request to the webhook path: check its signature, answer it, and put
' its events come next.
SUB lnTakeWebhook
    DIM body AS STRING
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
    lngHook = Json_Parse(body) ' no event waits now, so there is no other one
    IF lngHook = 0 THEN ReplyStatus 400, "not JSON": EXIT SUB
    lngHookN = Json_Count(lngHook, "events"): lngHookText = body
    lnMark
    ReplyJson "{}"
END SUB

' Marks the webhook's JSON as the module's own. When the program gives all JSON
' values back (Json_FreeAll) and makes new ones, one of them may have the same
' number: without the mark it is not freed.
SUB lnMark
    IF lngHook THEN Json_SetStr lngHook, "linebot", "events"
END SUB

FUNCTION lnMarked%
    lnMarked% = (Json_Str(lngHook, "linebot") = "events")
END FUNCTION

' Makes the text of one event look like a webhook with it alone.
SUB lnWrap (json AS STRING)
    DIM e AS INTEGER, list AS INTEGER
    e = Json_Parse(json)
    IF e = 0 THEN EXIT SUB
    lngHook = Json_Object: list = Json_Array
    Json_Push list, e: Json_Set lngHook, "events", list
    lnMark
    lngHookN = 1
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

' Takes the next event that waits as the event of this turn.
FUNCTION lnNext%
    lnNext% = 0
    IF lngCur <> 0 AND lnMarked THEN Json_Free lngCur
    IF lngHook <> 0 AND lngHookN = 0 THEN
        IF lnMarked THEN Json_Free lngHook
        lngHook = 0: lngHookText = ""
    END IF
    lngCur = 0: lngEv = "": lngRead = 0: lngWho = ""
    IF lngStop THEN EXIT FUNCTION
    DO WHILE lngHookN = 0 AND lngQN > 0
        lngQAt = lngQAt + 1: lngQN = lngQN - 1
        lngEv = lngQ(lngQAt): lngQ(lngQAt) = ""
        IF lngQN = 0 THEN lngQAt = 0
        lnWrap lngEv ' nothing when it is not JSON: the next one
    LOOP
    IF lngHookN = 0 THEN lngEv = "": EXIT FUNCTION
    IF NOT lnMarked THEN
        lngHook = Json_Parse(lngHookText): lnMark
        DO WHILE Json_Count(lngHook, "events") > lngHookN: Json_Free Json_Get(lngHook, "events[0]"): LOOP
    END IF
    lngHookN = lngHookN - 1
    lngCur = Json_Get(lngHook, "events[0]") ' each one is freed after its turn
    lnNext% = (lngCur <> 0)
END FUNCTION

' Reads the text and the command of this event, once in a turn.
SUB lnReadText
    DIM w AS STRING
    IF lngRead THEN EXIT SUB
    lngRead = -1: lngText = "": lngCommand = ""
    IF lnGet("message.type") = "text" THEN lngText = lnGet("message.text")
    w = lnFirstWord$(Str_Trim(lngText))
    IF LEFT$(w, 1) = "/" THEN lngCommand = LCASE$(MID$(w, 2))
END SUB

' Adds a message to the next send (up to 5; more are dropped, and so is an
' empty one, which would break the JSON of the others).
SUB lnAdd (message AS STRING)
    DIM m AS STRING
    m = Str_Trim(message)
    IF m = "" THEN EXIT SUB
    lnClose
    IF lngMsgN >= lngMaxMessages THEN lngDropped = "more than 5 messages in one answer: the rest were dropped": lngError = lngDropped: EXIT SUB
    lngMsgN = lngMsgN + 1
    lngMsg(lngMsgN) = m
END SUB

' Adds a quick reply button (an action object, and a picture for it).
SUB lnAddQuick (action AS STRING, iconUrl AS STRING)
    IF lngQuickN >= lngMaxQuick THEN lngDropped = "more than 13 quick reply buttons: the rest were dropped": lngError = lngDropped: EXIT SUB
    lngQuickN = lngQuickN + 1
    IF lngQuick <> "" THEN lngQuick = lngQuick + ","
    lngQuick = lngQuick + "{" + JsonField("type", "action") + lnMore$("imageUrl", iconUrl) + "," + JsonPair("action", action) + "}"
END SUB

' -1 when no message was made: nothing is sent, and the quick reply buttons
' made for it are gone too.
FUNCTION lnNothing%
    DIM q AS LONG
    lnClose
    lnNothing% = (lngMsgN = 0)
    IF lngMsgN > 0 THEN EXIT FUNCTION
    q = lngQuickN
    lnForget
    lngKey = ""
    IF q > 0 THEN lnFail "no message to send: the quick reply buttons were dropped"
END FUNCTION

' Forgets the messages made and what was set for them.
SUB lnForget
    lnClose
    lngMsgN = 0: lngQuickN = 0: lngQuick = "": lngDropped = ""
    lngQuote = "": lngPut = "": lngSender = "": lngSilent = 0
END SUB

' The messages made, as a JSON array, the quick replies on the last one.
FUNCTION lnMessageList$
    DIM a AS STRING, i AS LONG, m AS STRING
    FOR i = 1 TO lngMsgN
        m = lngMsg(i)
        IF lngSender <> "" THEN m = LEFT$(m, LEN(m) - 1) + "," + JsonPair("sender", "{" + lngSender + "}") + "}"
        IF i = lngMsgN AND lngQuick <> "" THEN
            m = LEFT$(m, LEN(m) - 1) + "," + JsonPair("quickReply", "{" + JsonPair("items", "[" + lngQuick + "]") + "}") + "}"
        END IF
        IF i > 1 THEN a = a + ","
        a = a + m
    NEXT
    lnMessageList$ = "[" + a + "]"
END FUNCTION

' The same for a send: they are gone after this (lnTail comes next).
FUNCTION lnMessages$
    DIM note AS STRING, silent AS LONG
    IF lngQuote <> "" THEN lnDrop "LineQuote goes before a text or a sticker"
    IF lngPut <> "" THEN lnDrop "LineMention and LineEmoji go before a text"
    lnMessages$ = lnMessageList$
    note = lngDropped: silent = lngSilent
    lnForget
    lngDropped = note: lngSilent = silent
END FUNCTION

' The other fields of a send.
FUNCTION lnTail$
    IF lngSilent THEN lnTail$ = "," + JsonPair("notificationDisabled", "true")
    lngSilent = 0
END FUNCTION

' Sends messages; LineError says when some of them were too much. Sends that
' LINE knows retry keys for (all but a reply) get one when there is one or
' they may be repeated.
SUB lnPost (route AS STRING, body AS STRING)
    DIM r AS STRING, u AS STRING
    IF RIGHT$(route, 6) <> "/reply" THEN
        u = lngKey: lngKey = ""
        IF u = "?" THEN lngDropped = "": lnFail "the retry key is not a UUID (LineNewRetryKey)": EXIT SUB
        IF u = "" AND lngRetry > 0 THEN u = Uuid$
        IF u <> "" THEN lngExtra = "X-Line-Retry-Key: " + u
    END IF
    r = lnApi("POST", route, body)
    IF lngStatus = 409 AND u <> "" THEN lngOk = -1 ' LINE has sent it already
    IF lngOk THEN lngError = lngDropped
    lngDropped = ""
END SUB

' A request that is not made, and why.
SUB lnFail (why AS STRING)
    lnNewAnswer
    lngRequestId = "": lngType = ""
    lngOk = 0: lngStatus = -1: lngAnswer = "": lngError = why
END SUB

' A request to a route of the Messaging API with the access token.
FUNCTION lnApi$ (verb AS STRING, route AS STRING, body AS STRING)
    lnSend verb, lngBase + route, body
    lnApi$ = lngAnswer
END FUNCTION

' A request, repeated as LineRetry says.
SUB lnSend (verb AS STRING, url AS STRING, body AS STRING)
    DIM i AS LONG, pause AS DOUBLE
    IF lngToken = "" AND NOT lngRec THEN
        lnFail "no channel access token (LineToken token$)"
    ELSE
        pause = lngRetryWait
        FOR i = 0 TO lngRetry
            IF i > 0 THEN
                IF pause > 60 THEN pause = 60
                _DELAY pause
                pause = pause * 2
            END IF
            lnSendOnce verb, url, body
            IF lngOk THEN EXIT FOR
            IF NOT lnMayRepeat(verb, lngExtra <> "") THEN EXIT FOR
        NEXT
    END IF
    lngExtra = "": lngBodyType = "": lngSlow = 0
END SUB

' One request: to the network, or kept in record mode.
SUB lnSendOnce (verb AS STRING, url AS STRING, body AS STRING)
    DIM hd AS STRING, h AS INTEGER, st AS LONG, kind AS STRING, most AS LONG
    lnNewAnswer
    lngRequestId = "": lngType = ""
    kind = lngBodyType
    IF kind = "" THEN kind = "application/json"
    hd = "Authorization: Bearer " + lngToken
    IF body <> "" THEN hd = hd + CHR$(10) + "Content-Type: " + kind
    IF lngExtra <> "" THEN hd = hd + CHR$(10) + lngExtra
    IF lngRec THEN
        lngRecN = lngRecN + 1
        IF lngRecN <= lngMaxRec THEN
            lngRecMethod(lngRecN) = verb: lngRecUrl(lngRecN) = url
            lngRecHead(lngRecN) = hd: lngRecBody(lngRecN) = body
        END IF
        lngAnswer = lnFakeAnswer$(verb, url, body, st)
        lngStatus = st
    ELSE
        most = 30000
        IF lngSlow THEN most = 300000
        lngAnswer = Http_Request(verb, url, body, hd, most)
        lngStatus = Http_Status
        lngRequestId = Http_Header("x-line-request-id"): lngType = Http_Header("content-type")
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
FUNCTION lnFakeAnswer$ (verb AS STRING, url AS STRING, body AS STRING, st AS LONG)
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
    IF lngPretend THEN lnFakeAnswer$ = lnPretend$(verb, url, body, st): EXIT FUNCTION
    st = 200
    IF INSTR(url, "/v2/bot/profile/") THEN
        lnFakeAnswer$ = "{" + JsonPair("userId", JsonText(MID$(url, _INSTRREV(url, "/") + 1))) + "," + JsonField("displayName", "Tester") + "}"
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

' ,"name":"text", or nothing when text is empty.
FUNCTION lnMore$ (pname AS STRING, text AS STRING)
    IF text <> "" THEN lnMore$ = "," + JsonField(pname, text)
END FUNCTION

' Adds one to a list with commas between.
SUB lnJoin (list AS STRING, one AS STRING)
    IF list <> "" THEN list = list + ","
    list = list + one
END SUB

FUNCTION lnInt$ (n AS LONG)
    lnInt$ = LTRIM$(STR$(n))
END FUNCTION

' A number as JSON.
FUNCTION lnNum$ (n AS DOUBLE)
    DIM h AS INTEGER
    h = JsonCreateNumber(n)
    lnNum$ = Json_Stringify(h)
    Json_Free h
END FUNCTION

' -1 when text is 1 to most characters, all of them in allowed.
FUNCTION lnOnly% (text AS STRING, allowed AS STRING, most AS LONG)
    DIM i AS LONG
    lnOnly% = 0
    IF text = "" OR LEN(text) > most THEN EXIT FUNCTION
    FOR i = 1 TO LEN(text)
        IF INSTR(allowed, MID$(text, i, 1)) = 0 THEN EXIT FUNCTION
    NEXT
    lnOnly% = -1
END FUNCTION

' JSON text from the program. Text that starts with {' or [{' is JSON written
' with ' for " (\' for a ' inside a value); all other text stays as it is.
FUNCTION lnJson$ (text AS STRING)
    DIM r AS STRING, head AS STRING, i AS LONG, c AS LONG, q AS LONG, plain AS LONG
    FOR i = 1 TO LEN(text)
        c = ASC(text, i)
        IF c > 32 THEN head = head + CHR$(c)
        IF LEN(head) = 3 OR (c > 32 AND c <> 91 AND c <> 123) THEN EXIT FOR
    NEXT
    IF head <> "{'" AND head <> "[{'" THEN lnJson$ = text: EXIT FUNCTION
    plain = 1 ' where the text begins that is not in r yet
    FOR i = 1 TO LEN(text)
        c = ASC(text, i)
        IF c = 39 OR c = 34 OR c = 92 THEN
            IF c = 92 THEN
                IF q THEN
                    IF MID$(text, i + 1, 1) = "'" THEN r = r + MID$(text, plain, i - plain): plain = i + 1
                    i = i + 1
                END IF
            ELSEIF q = 0 OR c = q THEN
                IF q = 0 THEN q = c ELSE q = 0
                IF c = 39 THEN r = r + MID$(text, plain, i - plain) + CHR$(34): plain = i + 1
            ELSEIF c = 34 THEN
                r = r + MID$(text, plain, i - plain) + "\": plain = i
            END IF
        END IF
    NEXT
    lnJson$ = r + MID$(text, plain)
END FUNCTION

'-------------------------------------------------------------------------------
' The module's own: messages that are made in several statements
'-------------------------------------------------------------------------------

' Something of the next send was too much or not right: it is left out, and
' LineError says so now and after the send.
SUB lnDrop (why AS STRING)
    lngDropped = why: lngError = why
END SUB

' Starts a message that more statements add to; head is its JSON so far. It
' has its place among the messages from here on.
SUB lnOpen (kind AS LONG, head AS STRING)
    lnClose
    lngOpenKind = kind: lngOpenHead = head: lngOpenAt = 0
    lngParts = "": lngPartN = 0: lngLook = "": lngColHead = ""
    lngFxBubbles = "": lngFxBubbleN = 0
    lnNewBubble
    IF lngMsgN >= lngMaxMessages THEN lnDrop "more than 5 messages in one answer: the rest were dropped": EXIT SUB
    lngMsgN = lngMsgN + 1: lngOpenAt = lngMsgN
    lngMsg(lngOpenAt) = ""
END SUB

' Ends it: its JSON takes its place.
SUB lnClose
    DIM m AS STRING
    SELECT CASE lngOpenKind
        CASE 0: EXIT SUB
        CASE lngButtons: m = "," + JsonPair("template", "{" + JsonField("type", "buttons") + "," + lnColumnJson$ + lngLook + "}")
        CASE lngCarousel
            lnEndColumn
            m = "," + JsonPair("template", "{" + JsonField("type", "carousel") + "," + JsonPair("columns", "[" + lngParts + "]") + lngLook + "}")
        CASE lngPictures: m = "," + JsonPair("template", "{" + JsonField("type", "image_carousel") + "," + JsonPair("columns", "[" + lngParts + "]") + "}")
        CASE lngImagemap: m = lngLook + "," + JsonPair("actions", "[" + lngParts + "]")
        CASE lngFlex
            lnEndBubble
            m = lngFxBubbles
            IF lngFxBubbleN > 1 THEN m = "{" + JsonField("type", "carousel") + "," + JsonPair("contents", "[" + m + "]") + "}"
            IF m = "" THEN m = "{" + JsonField("type", "bubble") + "}"
            m = "," + JsonPair("contents", m)
    END SELECT
    IF lngOpenAt THEN lngMsg(lngOpenAt) = lngOpenHead + m + "}"
    lngOpenKind = 0: lngOpenAt = 0: lngColHead = ""
END SUB

' Adds a part (a column, an area, a picture) to the message being made.
SUB lnPart (part AS STRING, most AS LONG, what AS STRING)
    IF lngPartN >= most THEN lnDrop "more than" + STR$(most) + " " + what + ": the rest were dropped": EXIT SUB
    lngPartN = lngPartN + 1
    lnJoin lngParts, part
END SUB

FUNCTION lnTemplate$ (altText AS STRING, text AS STRING)
    DIM a AS STRING
    a = altText
    IF a = "" THEN a = text
    lnTemplate$ = "{" + JsonField("type", "template") + "," + JsonField("altText", a)
END FUNCTION

' The text of a buttons message or a column; its buttons come after.
SUB lnColumn (text AS STRING, title AS STRING, imageUrl AS STRING)
    lngColHead = MID$(lnMore("thumbnailImageUrl", imageUrl) + lnMore("title", title) + "," + JsonField("text", text), 2)
    lngColTap = "": lngColItems = "": lngColN = 0
END SUB

FUNCTION lnColumnJson$
    lnColumnJson$ = lngColHead + lngColTap + "," + JsonPair("actions", "[" + lngColItems + "]")
END FUNCTION

SUB lnEndColumn
    IF lngColHead <> "" THEN lnPart "{" + lnColumnJson$ + "}", 10, "columns"
    lngColHead = ""
END SUB

SUB lnMapPart (action AS STRING, x AS LONG, y AS LONG, w AS LONG, h AS LONG)
    IF lngOpenKind <> lngImagemap THEN lnDrop "LineMap... goes after LineAddImagemap": EXIT SUB
    lnPart "{" + action + "," + lnArea$("area", x, y, w, h) + "}", 50, "parts to tap"
END SUB

FUNCTION lnArea$ (pname AS STRING, x AS LONG, y AS LONG, w AS LONG, h AS LONG)
    lnArea$ = JsonPair(pname, "{" + JsonPair("x", lnInt$(x)) + "," + JsonPair("y", lnInt$(y)) + "," + JsonPair("width", lnInt$(w)) + "," + JsonPair("height", lnInt$(h)) + "}")
END FUNCTION

' {who} in the next text stands for json.
SUB lnPut (who AS STRING, json AS STRING)
    IF NOT lnOnly(who, "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_", 20) THEN lnDrop "{" + who + "}: a name is 1 to 20 letters, digits and _": EXIT SUB
    lnBagSet lngPut, who, json
END SUB

' A text message whose {who} are mentions and emoji. All other { and } in it
' are doubled, as LINE wants them.
FUNCTION lnFilled$ (text AS STRING)
    DIM r AS STRING, s AS STRING, k AS STRING, used AS STRING, i AS LONG, p AS LONG, c AS LONG, plain AS LONG
    plain = 1
    FOR i = 1 TO LEN(text)
        c = ASC(text, i)
        IF c = 123 OR c = 125 THEN
            k = "": p = 0
            IF c = 123 THEN p = INSTR(MID$(text, i, 22), "}")
            IF p > 2 THEN k = MID$(text, i + 1, p - 2)
            IF k <> "" AND lnBagHas(lngPut, k) THEN
                IF NOT lnBagHas(used, k) THEN lnBagSet used, k, "": lnJoin s, JsonPair(k, lnBagGet$(lngPut, k))
                i = i + p - 1
            ELSE
                r = r + MID$(text, plain, i - plain + 1): plain = i ' it comes twice
            END IF
        END IF
    NEXT
    r = r + MID$(text, plain)
    lngPut = ""
    IF s = "" THEN
        lnDrop "the text has no {name} of a LineMention or LineEmoji"
        lnFilled$ = JsonField("type", "text") + "," + JsonField("text", text)
    ELSE
        lnFilled$ = JsonField("type", "textV2") + "," + JsonField("text", r) + "," + JsonPair("substitution", "{" + s + "}")
    END IF
END FUNCTION

' ,"quoteToken":... for the text or sticker after a LineQuote.
FUNCTION lnQuoted$
    lnQuoted$ = lnMore("quoteToken", lngQuote)
    lngQuote = ""
END FUNCTION

'-------------------------------------------------------------------------------
' The module's own: Flex messages
'-------------------------------------------------------------------------------

' -1 (and why) when no Flex message is being made.
FUNCTION lnNoFlex% (what AS STRING)
    lnNoFlex% = 0
    IF lngOpenKind <> lngFlex THEN lnDrop what + " goes after LineFlex": lnNoFlex% = -1
END FUNCTION

SUB lnNewBubble
    DIM i AS LONG
    FOR i = 1 TO 4: lngFxHead(i) = "": lngFxItems(i) = "": NEXT
    lngFxBlock = 0: lngFxDeep = 0
END SUB

' Ends the bubble being made and begins the next one.
SUB lnEndBubble
    DIM b AS STRING, i AS LONG
    lnEndBoxes
    FOR i = 1 TO 4
        IF lngFxHead(i) <> "" THEN
            b = b + "," + JsonText(RTRIM$(MID$("headerhero  body  footer", i * 6 - 5, 6))) + ":" + lngFxHead(i)
            IF i <> 2 THEN b = b + "," + JsonPair("contents", "[" + lngFxItems(i) + "]") + "}"
        END IF
    NEXT
    lnNewBubble
    IF b = "" THEN EXIT SUB
    IF lngFxBubbleN >= 12 THEN lnDrop "more than 12 bubbles: the rest were dropped": EXIT SUB
    lngFxBubbleN = lngFxBubbleN + 1
    lnJoin lngFxBubbles, "{" + JsonField("type", "bubble") + lnMore("size", lngFxSize) + b + "}"
END SUB

SUB lnEndBoxes
    DO WHILE lngFxDeep > 0: LineFlexBoxEnd: LOOP
END SUB

' What comes next goes to a block: 1 header, 3 body, 4 footer.
SUB lnBlock (block AS LONG, what AS STRING, style AS STRING)
    IF lnNoFlex(what) THEN EXIT SUB
    lnEndBoxes
    lngFxBlock = block
    IF lngFxHead(block) = "" THEN lngFxHead(block) = "{" + JsonField("type", "box") + "," + JsonField("layout", "vertical") + lnStyle$("box", style)
END SUB

' Adds a component to the box or block being made.
SUB lnFlexPart (part AS STRING)
    IF lngFxBlock = 0 THEN lnBlock 3, "", ""
    IF lngFxDeep > lngMaxDeep THEN EXIT SUB
    IF lngFxDeep > 0 THEN lnJoin lngFxIn(lngFxDeep), part ELSE lnJoin lngFxItems(lngFxBlock), part
END SUB

SUB lnRow (leftText AS STRING, rightText AS STRING, leftStyle AS STRING, rightStyle AS STRING, boxStyle AS STRING)
    LineFlexBox "horizontal", boxStyle
    LineFlexText leftText, "flex=3 " + leftStyle
    LineFlexText rightText, "flex=2 end " + rightStyle
    LineFlexBoxEnd
END SUB

SUB lnCard (title AS STRING, text AS STRING, imageUrl AS STRING)
    IF imageUrl <> "" THEN LineFlexHero imageUrl
    LineFlexText title, "bold xl"
    IF text <> "" THEN LineFlexText text, "sm #555555 margin=md"
END SUB

FUNCTION lnTapped$ (action AS STRING)
    IF action <> "" THEN lnTapped$ = "," + JsonPair("action", lnJson$(action))
END FUNCTION

' The words of a style as properties of a component; the last one of a kind
' counts. A program uses the same few again and again: they are kept.
FUNCTION lnStyle$ (part AS STRING, style AS STRING)
    DIM key AS STRING, bag AS STRING, r AS STRING, i AS LONG, p AS LONG, e AS LONG, bad AS LONG
    key = part + " " + style
    FOR i = 1 TO 32
        IF lngStyle(i) = key THEN lnStyle$ = lngStyleJson(i): EXIT FUNCTION
    NEXT
    p = 1
    DO WHILE p <= LEN(style)
        e = INSTR(p, style, " "): IF e = 0 THEN e = LEN(style) + 1
        IF e > p THEN IF NOT lnStyleWord(part, MID$(style, p, e - p), bag) THEN bad = -1
        p = e + 1
    LOOP
    p = 1
    DO WHILE p < LEN(bag)
        r = r + "," + JsonPair(lnBagKey$(bag, p), lnBagValue$(bag, p))
        p = lnBagNext&(bag, p)
    LOOP
    lnStyle$ = r
    IF bad THEN EXIT FUNCTION ' LineError has to say so each time
    lngStyleAt = (lngStyleAt MOD 32) + 1
    lngStyle(lngStyleAt) = key: lngStyleJson(lngStyleAt) = r
END FUNCTION

' Puts one word of a style into bag as a property and its JSON value; 0 when
' the part has no such style.
FUNCTION lnStyleWord% (part AS STRING, styleWord AS STRING, bag AS STRING)
    DIM w AS STRING, n AS STRING, v AS STRING, known AS STRING, kind AS STRING, p AS LONG
    w = LCASE$(styleWord): v = w
    p = INSTR(styleWord, "=")
    IF p THEN
        n = LEFT$(styleWord, p - 1): v = MID$(styleWord, p + 1)
    ELSEIF LEFT$(w, 1) = "#" THEN
        n = "color": v = styleWord
        IF part = "box" OR part = "image" THEN n = "backgroundColor"
    ELSEIF INSTR("|xxs|xs|sm|md|lg|xl|xxl|3xl|4xl|5xl|", "|" + w + "|") > 0 THEN
        n = "size"
        IF part = "button" THEN n = "height"
    ELSEIF INSTR(w, ":") > 0 THEN
        n = "aspectRatio"
    ELSE
        SELECT CASE part + " " + w
            CASE "text bold": n = "weight"
            CASE "text italic": n = "style"
            CASE "text underline", "text line-through": n = "decoration"
            CASE "text nowrap": n = "wrap": v = "false"
            CASE "text start", "text center", "text end", "image start", "image center", "image end": n = "align"
            CASE "text top", "text bottom", "image top", "image bottom", "button top", "button bottom": n = "gravity"
            CASE "button primary", "button secondary", "button link": n = "style"
            CASE "image cover", "image fit": n = "aspectMode"
            CASE "image full": n = "size"
        END SELECT
    END IF
    ' # after a property is a number, ? is true or false
    known = "|margin|position|offsetTop|offsetBottom|offsetStart|offsetEnd|"
    SELECT CASE part
        CASE "text": known = known + "flex#|size|align|gravity|wrap?|lineSpacing|maxLines#|weight|color|style|decoration|adjustMode|scaling?|"
        CASE "image": known = known + "flex#|size|align|gravity|aspectRatio|aspectMode|backgroundColor|animated?|"
        CASE "button": known = known + "flex#|height|style|color|gravity|adjustMode|scaling?|"
        CASE "icon": known = known + "size|scaling?|aspectRatio|"
        CASE "separator": known = "|margin|color|"
        CASE "box": known = known + "flex#|backgroundColor|borderColor|borderWidth|cornerRadius|width|maxWidth|height|maxHeight|spacing|paddingAll|paddingTop|paddingBottom|paddingStart|paddingEnd|justifyContent|alignItems|"
    END SELECT
    p = 0
    IF n <> "" AND v <> "" THEN
        p = INSTR(LCASE$(known), "|" + LCASE$(n))
        IF p THEN kind = MID$(known, p + 1 + LEN(n), 1): n = MID$(known, p + 1, LEN(n))
        IF INSTR("#?|", kind) = 0 THEN p = 0
        IF kind = "#" AND NOT lnOnly(v, "0123456789", 9) THEN p = 0
        IF kind = "?" THEN v = LCASE$(v): IF v <> "true" AND v <> "false" THEN p = 0
        IF LEFT$(v, 1) = "#" THEN IF (LEN(v) <> 7 AND LEN(v) <> 9) OR NOT lnOnly(MID$(v, 2), "0123456789abcdefABCDEF", 8) THEN p = 0
    END IF
    IF p = 0 THEN lnDrop "a " + part + " has no style " + styleWord: lnStyleWord% = 0: EXIT FUNCTION
    IF kind = "|" THEN v = JsonText(v)
    lnBagCut bag, n: lnBagSet bag, n, v ' at the end: the last word counts
    lnStyleWord% = -1
END FUNCTION

'-------------------------------------------------------------------------------
' The module's own: asking LINE
'-------------------------------------------------------------------------------

' A request whose answer nobody needs but LineOk and LineAnswerField.
SUB lnDo (verb AS STRING, route AS STRING, body AS STRING)
    DIM r AS STRING
    r = lnApi(verb, route, body)
END SUB

' One field of the answer to a GET request.
FUNCTION lnAsk$ (route AS STRING, field AS STRING)
    DIM r AS STRING
    r = lnApi("GET", route, "")
    IF lngOk THEN lnAsk$ = LineAnswerField$(field)
END FUNCTION

' -1 when the last answer is JSON; lngAnswerH is it.
FUNCTION lnParsed%
    DIM h AS INTEGER
    lnParsed% = -1
    IF Json_Str(lngAnswerBox, "linebot") = "answer" THEN EXIT FUNCTION
    lngAnswerH = 0: lngAnswerBox = 0
    IF NOT lngNotJson THEN h = Json_Parse(lngAnswer)
    IF h = 0 THEN lngNotJson = -1: lnParsed% = 0: EXIT FUNCTION
    lngAnswerBox = Json_Object
    Json_SetStr lngAnswerBox, "linebot", "answer": Json_Set lngAnswerBox, "it", h
    lngAnswerH = h
END FUNCTION

SUB lnNewAnswer
    IF Json_Str(lngAnswerBox, "linebot") = "answer" THEN Json_Free lngAnswerBox
    lngAnswerH = 0: lngAnswerBox = 0: lngNotJson = 0
END SUB

' A content that LINE is still preparing (202) is no content.
SUB lnNotReady
    IF lngOk AND lngStatus = 202 THEN lngOk = 0: lngError = "the content is not ready yet: try again later"
END SUB

' The texts of an array of the JSON value h (or a field of each), with
' commas between.
FUNCTION lnIds$ (h AS INTEGER, path AS STRING, field AS STRING)
    DIM r AS STRING, one AS STRING, i AS LONG
    FOR i = 0 TO Json_Count(h, path) - 1
        one = Json_Str(h, path + "[" + lnInt$(i) + "]" + field)
        IF one <> "" THEN lnJoin r, one
    NEXT
    lnIds$ = r
END FUNCTION

' The route of a group (C...) or room (R...).
FUNCTION lnChat$ (id AS STRING)
    IF LEFT$(id, 1) = "R" THEN lnChat$ = "/v2/bot/room/" + UrlEncode(id) ELSE lnChat$ = "/v2/bot/group/" + UrlEncode(id)
END FUNCTION

FUNCTION lnProfileRoute$ (userId AS STRING, groupId AS STRING)
    IF groupId = "" THEN lnProfileRoute$ = "/v2/bot/profile/" + UrlEncode(userId) ELSE lnProfileRoute$ = lnChat$(groupId) + "/member/" + UrlEncode(userId)
END FUNCTION

' -1 when the request just made may be made again: LINE did not take it, or
' taking it twice does no harm.
FUNCTION lnMayRepeat% (verb AS STRING, keyed AS LONG)
    lnMayRepeat% = 0
    IF lngStatus = 429 THEN lnMayRepeat% = (INSTR(LCASE$(lngError), "monthly limit") = 0): EXIT FUNCTION
    IF lngStatus = -1 OR lngStatus >= 500 THEN lnMayRepeat% = (verb = "GET" OR keyed <> 0)
END FUNCTION

FUNCTION lnIsUuid% (u AS STRING)
    DIM i AS LONG
    lnIsUuid% = 0
    IF LEN(u) <> 36 THEN EXIT FUNCTION
    FOR i = 1 TO 36
        IF i = 9 OR i = 14 OR i = 19 OR i = 24 THEN
            IF MID$(u, i, 1) <> "-" THEN EXIT FUNCTION
        ELSEIF INSTR("0123456789abcdef", MID$(u, i, 1)) = 0 THEN
            EXIT FUNCTION
        END IF
    NEXT
    lnIsUuid% = -1
END FUNCTION

' The retry key of part n of a multicast: another one for each part, and the
' same one when the program sends it all again.
FUNCTION lnPartKey$ (u AS STRING, n AS LONG)
    DIM h AS STRING
    h = HmacSha256$(u, "part" + STR$(n))
    lnPartKey$ = MID$(h, 1, 8) + "-" + MID$(h, 9, 4) + "-4" + MID$(h, 14, 3) + "-8" + MID$(h, 18, 3) + "-" + MID$(h, 21, 12)
END FUNCTION

' Splits ids with commas, spaces or line breaks between into lngId(1 TO
' lngIdN).
SUB lnSplit (list AS STRING)
    DIM i AS LONG, a AS LONG, c AS LONG
    lngIdN = 0: a = 1
    FOR i = 1 TO LEN(list) + 1
        c = 44
        IF i <= LEN(list) THEN c = ASC(list, i)
        IF c = 44 OR c = 32 OR c = 10 OR c = 13 OR c = 9 THEN
            IF i > a THEN
                IF lngIdN = UBOUND(lngId) THEN REDIM _PRESERVE lngId(1 TO lngIdN * 2) AS STRING
                lngIdN = lngIdN + 1: lngId(lngIdN) = MID$(list, a, i - a)
            END IF
            a = i + 1
        END IF
    NEXT
END SUB

' Ids first to last of lngId as a JSON array.
FUNCTION lnIdList$ (first AS LONG, last AS LONG)
    DIM r AS STRING, i AS LONG
    FOR i = first TO last: lnJoin r, JsonText(lngId(i)): NEXT
    lnIdList$ = "[" + r + "]"
END FUNCTION

'-------------------------------------------------------------------------------
' The module's own: what is remembered
'-------------------------------------------------------------------------------

' The place of the talk of this turn in lngTalkWho; 0 when there is none, or
' a new one with make.
FUNCTION lnTalk& (make AS LONG)
    DIM i AS LONG, old AS LONG, c AS LONG
    IF lngWho = "" THEN lngWho = LineGroup$ + " " + LineUser$
    IF UBOUND(lngTalkHead) = 0 THEN
        IF NOT make THEN EXIT FUNCTION
        REDIM lngTalkHead(0 TO 16383) AS LONG
    END IF
    lngTalkTime = lngTalkTime + 1
    c = Hash_Crc32(lngWho) AND 16383
    i = lngTalkHead(c)
    DO WHILE i > 0
        IF lngTalkWho(i) = lngWho THEN lngTalkUsed(i) = lngTalkTime: lnTalk& = i: EXIT FUNCTION
        i = lngTalkNext(i)
    LOOP
    IF NOT make THEN EXIT FUNCTION
    IF lngTalkN >= lngMaxTalks THEN
        i = 1 ' the one not used for the longest time makes room
        FOR old = 2 TO lngTalkN: IF lngTalkUsed(old) < lngTalkUsed(i) THEN i = old
        NEXT
        lnTalkUnlink i
        lngTalkBag(i) = ""
    ELSE
        IF lngTalkN = UBOUND(lngTalkWho) THEN
            REDIM _PRESERVE lngTalkWho(1 TO lngTalkN * 2) AS STRING
            REDIM _PRESERVE lngTalkBag(1 TO lngTalkN * 2) AS STRING
            REDIM _PRESERVE lngTalkUsed(1 TO lngTalkN * 2) AS _INTEGER64
            REDIM _PRESERVE lngTalkNext(1 TO lngTalkN * 2) AS LONG
        END IF
        lngTalkN = lngTalkN + 1: i = lngTalkN
    END IF
    lngTalkWho(i) = lngWho: lngTalkUsed(i) = lngTalkTime
    lngTalkNext(i) = lngTalkHead(c): lngTalkHead(c) = i
    lnTalk& = i
END FUNCTION

' Takes talk i out of its chain.
SUB lnTalkUnlink (i AS LONG)
    DIM c AS LONG, p AS LONG
    c = Hash_Crc32(lngTalkWho(i)) AND 16383
    p = lngTalkHead(c)
    IF p = i THEN lngTalkHead(c) = lngTalkNext(i): EXIT SUB
    DO WHILE lngTalkNext(p) <> i: p = lngTalkNext(p): LOOP
    lngTalkNext(p) = lngTalkNext(i)
END SUB

'-------------------------------------------------------------------------------
' The module's own: a few values under names, in one string (a bag)
'-------------------------------------------------------------------------------
' Each one is the length of its name, that of its value, the name, the value.

' Where the entry of a name begins in bag; 0 when there is none.
FUNCTION lnBagAt& (bag AS STRING, key AS STRING)
    DIM p AS LONG
    p = 1
    DO WHILE p < LEN(bag)
        IF CVL(MID$(bag, p, 4)) = LEN(key) THEN
            IF MID$(bag, p + 8, LEN(key)) = key THEN lnBagAt& = p: EXIT FUNCTION
        END IF
        p = lnBagNext&(bag, p)
    LOOP
    lnBagAt& = 0
END FUNCTION

FUNCTION lnBagNext& (bag AS STRING, p AS LONG)
    lnBagNext& = p + 8 + CVL(MID$(bag, p, 4)) + CVL(MID$(bag, p + 4, 4))
END FUNCTION

FUNCTION lnBagKey$ (bag AS STRING, p AS LONG)
    lnBagKey$ = MID$(bag, p + 8, CVL(MID$(bag, p, 4)))
END FUNCTION

FUNCTION lnBagValue$ (bag AS STRING, p AS LONG)
    lnBagValue$ = MID$(bag, p + 8 + CVL(MID$(bag, p, 4)), CVL(MID$(bag, p + 4, 4)))
END FUNCTION

FUNCTION lnBagHas% (bag AS STRING, key AS STRING)
    lnBagHas% = (lnBagAt&(bag, key) > 0)
END FUNCTION

FUNCTION lnBagGet$ (bag AS STRING, key AS STRING)
    DIM p AS LONG
    p = lnBagAt&(bag, key)
    IF p THEN lnBagGet$ = lnBagValue$(bag, p)
END FUNCTION

SUB lnBagSet (bag AS STRING, key AS STRING, value AS STRING)
    DIM p AS LONG, one AS STRING
    one = MKL$(LEN(key)) + MKL$(LEN(value)) + key + value
    p = lnBagAt&(bag, key)
    IF p THEN bag = LEFT$(bag, p - 1) + one + MID$(bag, lnBagNext&(bag, p)) ELSE bag = bag + one
END SUB

SUB lnBagCut (bag AS STRING, key AS STRING)
    DIM p AS LONG
    p = lnBagAt&(bag, key)
    IF p THEN bag = LEFT$(bag, p - 1) + MID$(bag, lnBagNext&(bag, p))
END SUB

'-------------------------------------------------------------------------------
' The module's own: the small LINE of LinePretend
'-------------------------------------------------------------------------------

FUNCTION lnPretend$ (verb AS STRING, url AS STRING, body AS STRING, st AS LONG)
    DIM r AS STRING, q AS STRING, h AS INTEGER, p AS LONG
    IF LEFT$(url, LEN(lngDataBase)) = lngDataBase THEN r = MID$(url, LEN(lngDataBase) + 1) ELSE r = MID$(url, LEN(lngBase) + 1)
    p = INSTR(r, "?")
    IF p THEN q = MID$(r, p + 1): r = LEFT$(r, p - 1)
    lngWorldN = lngWorldN + 1
    lngRequestId = "pretend-" + lnInt$(lngWorldN)
    st = 200
    IF body <> "" AND lngBodyType = "" THEN
        h = Json_Parse(body)
        IF h = 0 THEN st = 400: lnPretend$ = lnSays$("The request body could not be parsed as JSON (line: -, column: -)"): EXIT FUNCTION
    END IF
    IF LEFT$(r, 16) = "/v2/bot/message/" THEN
        lnPretend$ = lnPretendMessage$(MID$(r, 17), h, st)
    ELSEIF LEFT$(r, 13) = "/v2/bot/user/" OR LEFT$(r, 16) = "/v2/bot/richmenu" THEN
        lnPretend$ = lnPretendMenu$(verb, r, h, body, st)
    ELSE
        lnPretend$ = lnPretendRest$(verb, r, h, st)
    END IF
    IF h THEN Json_Free h
END FUNCTION

FUNCTION lnSays$ (message AS STRING)
    lnSays$ = "{" + JsonField("message", message) + "}"
END FUNCTION

FUNCTION lnSaysField$ (message AS STRING, property AS STRING)
    lnSaysField$ = "{" + JsonField("message", "The request body has 1 error(s)") + "," + JsonPair("details", "[{" + JsonField("message", message) + "," + JsonField("property", property) + "}]") + "}"
END FUNCTION

' Sends, the quota, contents. r is the route after /v2/bot/message/.
FUNCTION lnPretendMessage$ (r AS STRING, h AS INTEGER, st AS LONG)
    DIM kind AS STRING, n AS LONG, i AS LONG, used AS LONG, cost AS LONG, a AS STRING, k AS STRING, id AS STRING
    used = VAL(lnBagGet$(lngWorld, "used"))
    kind = r
    IF LEFT$(r, 9) = "validate/" THEN kind = MID$(r, 10)
    IF INSTR("|reply|push|multicast|narrowcast|broadcast|", "|" + kind + "|") > 0 THEN
        n = Json_Count(h, "messages")
        IF n < 1 OR n > 5 THEN st = 400: lnPretendMessage$ = lnSaysField$("Size must be between 1 and 5", "messages"): EXIT FUNCTION
        IF kind <> r THEN lnPretendMessage$ = "{}": EXIT FUNCTION
        IF lngExtra <> "" THEN
            k = lnBagGet$(lngWorld, "key " + lngExtra)
            IF k <> "" THEN st = 409: lnPretendMessage$ = "{" + JsonField("message", "The retry key is already accepted") + MID$(k, 2): EXIT FUNCTION
        END IF
        SELECT CASE kind
            CASE "reply"
                k = "reply " + Json_Str(h, "replyToken")
                IF k = "reply " OR lnBagHas(lngWorld, k) THEN st = 400: lnPretendMessage$ = lnSays$("Invalid reply token"): EXIT FUNCTION
            CASE "push"
                IF Json_Str(h, "to") = "" THEN st = 400: lnPretendMessage$ = lnSays$("The property, 'to', in the request body is invalid (line: -, column: -)"): EXIT FUNCTION
                cost = 1
            CASE "multicast"
                cost = Json_Count(h, "to")
                IF cost < 1 OR cost > lngMaxIds THEN st = 400: lnPretendMessage$ = lnSaysField$("Size must be between 1 and 500", "to"): EXIT FUNCTION
            CASE ELSE: cost = 3
        END SELECT
        IF used + cost > 1000 THEN st = 429: lnPretendMessage$ = lnSays$("You have reached your monthly limit."): EXIT FUNCTION
        lnBagSet lngWorld, "used", lnInt$(used + cost)
        IF kind = "reply" THEN lnBagSet lngWorld, k, "1"
        IF kind = "narrowcast" THEN st = 202
        a = "}"
        IF kind = "reply" OR kind = "push" THEN
            a = ""
            FOR i = 1 TO n
                lngWorldMsg = lngWorldMsg + 1: id = lnInt$(lngWorldMsg)
                lnJoin a, "{" + JsonField("id", id) + "," + JsonField("quoteToken", "pretend-quote-" + id) + "}"
            NEXT
            a = JsonPair("sentMessages", "[" + a + "]") + "}"
        END IF
        ' with a "," before the fields for the answer to a second try
        k = a
        IF k <> "}" THEN k = "," + k
        IF lngExtra <> "" THEN lnBagSet lngWorld, "key " + lngExtra, "{" + k
        lnPretendMessage$ = "{" + a
        EXIT FUNCTION
    END IF
    SELECT CASE r
        CASE "quota": a = "{" + JsonField("type", "limited") + "," + JsonPair("value", "1000") + "}"
        CASE "quota/consumption": a = "{" + JsonPair("totalUsage", lnInt$(used)) + "}"
        CASE "progress/narrowcast": a = "{" + JsonField("phase", "succeeded") + "," + JsonPair("successCount", "3") + "," + JsonPair("failureCount", "0") + "," + JsonPair("targetCount", "3") + "}"
        CASE "delivery/reply", "delivery/push", "delivery/multicast", "delivery/broadcast": a = "{" + JsonField("status", "ready") + "," + JsonPair("success", "3") + "}"
        CASE ELSE
            IF RIGHT$(r, 20) = "/content/transcoding" THEN
                a = "{" + JsonField("status", "succeeded") + "}"
            ELSEIF RIGHT$(r, 8) = "/content" OR RIGHT$(r, 16) = "/content/preview" THEN
                a = "content bytes"
            ELSE
                st = 404: a = lnSays$("Not found")
            END IF
    END SELECT
    lnPretendMessage$ = a
END FUNCTION

' Rich menus: "menu <id>" holds the menu, "picture <id>" its picture, "alias
' <alias>", "user <id>" and "default" the id of a menu.
FUNCTION lnPretendMenu$ (verb AS STRING, r AS STRING, h AS INTEGER, body AS STRING, st AS LONG)
    DIM s4 AS STRING, s5 AS STRING, s6 AS STRING, id AS STRING, k AS STRING, a AS STRING, i AS LONG
    s4 = lnSegment$(r, 4): s5 = lnSegment$(r, 5): s6 = lnSegment$(r, 6)
    lnPretendMenu$ = "{}"
    IF lnSegment$(r, 3) = "user" THEN
        IF s5 = "linkToken" THEN lnPretendMenu$ = "{" + JsonField("linkToken", "pretend-link") + "}": EXIT FUNCTION
        k = "user " + s4
        IF s4 = "all" THEN k = "default"
        IF verb = "DELETE" THEN lnBagCut lngWorld, k: EXIT FUNCTION
        IF verb = "GET" THEN
            id = lnBagGet$(lngWorld, k)
            IF id <> "" THEN lnPretendMenu$ = "{" + JsonField("richMenuId", id) + "}": EXIT FUNCTION
            st = 404: a = "the user has no richmenu"
            IF s4 = "all" THEN a = "no default richmenu"
            lnPretendMenu$ = lnSays$(a)
            EXIT FUNCTION
        END IF
        a = lnMenuTrouble$(s6, st)
        IF a <> "" THEN lnPretendMenu$ = a ELSE lnBagSet lngWorld, k, s6
        EXIT FUNCTION
    END IF
    SELECT CASE s4
        CASE "validate"
        CASE ""
            lngWorldMenu = lngWorldMenu + 1: id = "richmenu-" + lnInt$(lngWorldMenu)
            lnBagSet lngWorld, "menu " + id, "{" + JsonField("richMenuId", id) + "," + MID$(body, 2)
            lnPretendMenu$ = "{" + JsonField("richMenuId", id) + "}"
        CASE "list"
            lnPretendMenu$ = "{" + JsonPair("richmenus", "[" + lnWorldList$("menu ") + "]") + "}"
        CASE "bulk"
            id = Json_Str(h, "richMenuId")
            IF s5 = "link" THEN a = lnMenuTrouble$(id, st)
            IF a <> "" THEN lnPretendMenu$ = a: EXIT FUNCTION
            st = 202
            FOR i = 0 TO Json_Count(h, "userIds") - 1
                k = "user " + Json_Str(h, "userIds[" + lnInt$(i) + "]")
                IF s5 = "link" THEN lnBagSet lngWorld, k, id ELSE lnBagCut lngWorld, k
            NEXT
        CASE "alias"
            IF s5 = "list" THEN lnPretendMenu$ = "{" + JsonPair("aliases", "[" + lnWorldList$("alias ") + "]") + "}": EXIT FUNCTION
            id = s5
            IF s5 = "" THEN id = Json_Str(h, "richMenuAliasId")
            k = "alias " + id
            IF s5 = "" AND lnBagHas(lngWorld, k) THEN st = 400: lnPretendMenu$ = lnSays$("conflict richmenu alias id"): EXIT FUNCTION
            IF s5 <> "" AND NOT lnBagHas(lngWorld, k) THEN st = 404: lnPretendMenu$ = lnSays$("richmenu alias not found"): EXIT FUNCTION
            IF verb = "GET" THEN lnPretendMenu$ = lnBagGet$(lngWorld, k): EXIT FUNCTION
            IF verb = "DELETE" THEN lnBagCut lngWorld, k: EXIT FUNCTION
            a = Json_Str(h, "richMenuId")
            IF lnMenuTrouble$(a, st) <> "" THEN st = 400: lnPretendMenu$ = lnSays$("richmenu not found"): EXIT FUNCTION
            lnBagSet lngWorld, k, "{" + JsonField("richMenuAliasId", id) + "," + JsonField("richMenuId", a) + "}"
        CASE ELSE
            IF NOT lnBagHas(lngWorld, "menu " + s4) THEN st = 404: lnPretendMenu$ = lnSays$("Not found"): EXIT FUNCTION
            IF s5 = "content" THEN
                IF verb = "GET" THEN lnPretendMenu$ = lnBagGet$(lngWorld, "picture " + s4): EXIT FUNCTION
                IF lnBagHas(lngWorld, "picture " + s4) THEN st = 400: lnPretendMenu$ = lnSays$("An image has already been uploaded to the richmenu"): EXIT FUNCTION
                lnBagSet lngWorld, "picture " + s4, body
            ELSEIF verb = "DELETE" THEN
                lnBagCut lngWorld, "menu " + s4: lnBagCut lngWorld, "picture " + s4
            ELSE
                lnPretendMenu$ = lnBagGet$(lngWorld, "menu " + s4)
            END IF
    END SELECT
END FUNCTION

' Why a rich menu cannot be shown ("" when it can).
FUNCTION lnMenuTrouble$ (id AS STRING, st AS LONG)
    IF NOT lnBagHas(lngWorld, "menu " + id) THEN
        st = 404: lnMenuTrouble$ = lnSays$("Not found")
    ELSEIF NOT lnBagHas(lngWorld, "picture " + id) THEN
        st = 400: lnMenuTrouble$ = lnSays$("must upload richmenu image before applying it to user")
    END IF
END FUNCTION

' The values whose names start with a word, with commas between.
FUNCTION lnWorldList$ (start AS STRING)
    DIM p AS LONG, r AS STRING
    p = 1
    DO WHILE p < LEN(lngWorld)
        IF LEFT$(lnBagKey$(lngWorld, p), LEN(start)) = start THEN lnJoin r, lnBagValue$(lngWorld, p)
        p = lnBagNext&(lngWorld, p)
    LOOP
    lnWorldList$ = r
END FUNCTION

' People, the bot, the webhook and the chat.
FUNCTION lnPretendRest$ (verb AS STRING, r AS STRING, h AS INTEGER, st AS LONG)
    DIM a AS STRING, s AS STRING
    s = lnSegment$(r, 5)
    SELECT CASE lnSegment$(r, 3)
        CASE "profile": a = "{" + JsonField("userId", UrlDecode(lnSegment$(r, 4))) + "," + JsonField("displayName", "Tester") + "," + JsonField("language", "th") + "}"
        CASE "group", "room"
            IF s = "summary" THEN a = "{" + JsonField("groupId", lnSegment$(r, 4)) + "," + JsonField("groupName", "Test group") + "}"
            IF s = "members" THEN
                a = "{" + JsonPair("count", "3") + "}"
                IF lnSegment$(r, 6) = "ids" THEN a = "{" + JsonPair("memberIds", JsonList("U1,U2,U3")) + "}"
            END IF
            IF s = "member" THEN a = "{" + JsonField("userId", UrlDecode(lnSegment$(r, 6))) + "," + JsonField("displayName", "Tester") + "}"
            IF s = "leave" THEN a = "{}"
        CASE "followers": a = "{" + JsonPair("userIds", JsonList("U1,U2,U3")) + "}"
        CASE "insight"
            IF lnSegment$(r, 4) = "followers" THEN a = "{" + JsonField("status", "ready") + "," + JsonPair("followers", "3") + "," + JsonPair("targetedReaches", "3") + "," + JsonPair("blocks", "0") + "}"
        CASE "info": a = "{" + JsonField("userId", "Ubot") + "," + JsonField("basicId", "@pretend") + "," + JsonField("displayName", "Test bot") + "," + JsonField("chatMode", "bot") + "," + JsonField("markAsReadMode", "auto") + "}"
        CASE "chat"
            a = "{}"
            IF lnSegment$(r, 4) = "loading" THEN st = 202
        CASE "channel"
            s = lnBagGet$(lngWorld, "webhook")
            IF verb = "PUT" THEN
                lnBagSet lngWorld, "webhook", Json_Str(h, "endpoint"): a = "{}"
            ELSEIF s = "" AND Json_Str(h, "endpoint") = "" THEN
                st = 404: a = lnSays$("Webhook endpoint not found")
            ELSEIF verb = "GET" THEN
                a = "{" + JsonField("endpoint", s) + "," + JsonPair("active", "true") + "}"
            ELSE
                a = "{" + JsonPair("success", "true") + "," + JsonPair("statusCode", "200") + "," + JsonField("reason", "OK") + "," + JsonField("detail", "200") + "}"
            END IF
    END SELECT
    IF a = "" THEN st = 404: a = lnSays$("Not found")
    lnPretendRest$ = a
END FUNCTION

' Part n of a route: 1 is v2 in /v2/bot/info.
FUNCTION lnSegment$ (route AS STRING, n AS LONG)
    DIM i AS LONG, p AS LONG, q AS LONG
    p = 1
    FOR i = 1 TO n
        IF p = 0 THEN EXIT FUNCTION
        q = p + 1: p = INSTR(q, route, "/")
    NEXT
    IF p = 0 THEN lnSegment$ = MID$(route, q) ELSE lnSegment$ = MID$(route, q, p - q)
END FUNCTION

' The start of an event a user made.
FUNCTION lnFakeHead$ (kind AS STRING, userId AS STRING, groupId AS STRING)
    DIM s AS STRING, n AS STRING
    n = lnInt$(lngFakeId)
    s = JsonField("type", "user")
    IF groupId <> "" THEN s = JsonField("type", "group") + "," + JsonField("groupId", groupId)
    IF LEFT$(groupId, 1) = "R" THEN s = JsonField("type", "room") + "," + JsonField("roomId", groupId)
    lnFakeHead$ = "{" + JsonField("type", kind) + "," + JsonField("mode", "active") + "," + JsonPair("source", "{" + s + lnMore("userId", userId) + "}") + "," + JsonField("webhookEventId", "fake-event-" + n) + "," + JsonPair("deliveryContext", "{" + JsonPair("isRedelivery", "false") + "}") + "," + JsonField("replyToken", "fake-reply-" + n)
END FUNCTION
