'===============================================================================
' linebot_admin ('$IMPORT:'linebot_admin', which brings linebot)
'===============================================================================
' For what most bots do once or never, often in a program of its own: rich menus,
' messages to a part of the friends (narrowcast), how many messages went out and
' how many friends there are, and the webhook address LINE has. All of linebot
' comes with it:
'
'   '$IMPORT:'linebot_admin'
'   LineToken Sys_Env("LINE_TOKEN")
'   LineRichMenu "main", "Menu", 2500, 843
'   LineRichGrid 2, 1
'   LineRichButton LineActionMessage("Order")
'   LineRichButton LineActionLink("Map", "https://example.com/map")
'   id$ = LineRichMenuCreate("menu.png")
'   IF LineOk THEN LineRichMenuDefault id$
'
' Names that start with ln are the module's own and may change.
'===============================================================================

'$IMPORT:'linebot'

' who gets the next narrowcast: filters, and audiences in and out
DIM SHARED lngTarget AS STRING, lngTargetN AS LONG, lngTargetBad AS STRING
DIM SHARED lngAud(1 TO 2) AS STRING, lngAudN(1 TO 2) AS LONG

' the rich menu that is being made
DIM SHARED lngRichHead AS STRING, lngRichAreas AS STRING, lngRichN AS LONG, lngRichBad AS STRING
DIM SHARED lngRichW AS LONG, lngRichH AS LONG, lngRichCols AS LONG, lngRichRows AS LONG, lngRichAt AS LONG

'-------------------------------------------------------------------------------
' Rich menus: the picture with buttons under a chat
'-------------------------------------------------------------------------------
'   LineRichMenu "main", "Menu", 2500, 843
'   LineRichGrid 3, 1
'   LineRichButton LineActionMessage("Order")
'   LineRichButton LineActionLink("Map", "https://example.com/map")
'   LineRichButton LineActionMessage("Help")
'   id$ = LineRichMenuCreate("menu.png")
'   IF LineOk THEN LineRichMenuDefault id$

' Starts a rich menu: a name for yourself, the text of the bar that opens it
' (up to 14 characters), the size of its picture (800 to 2500 wide, 250 or
' more high, at least 1.45 times as wide as high), and whether it is open at
' the start.
SUB LineRichMenu (menuName AS STRING, barText AS STRING, OPTIONAL w AS LONG = 2500, OPTIONAL h AS LONG = 1686, OPTIONAL isOpen AS LONG = 0)
    lngRichBad = "": lngRichAreas = "": lngRichN = 0: lngRichCols = 0
    lngRichW = w: lngRichH = h
    IF w < 800 OR w > 2500 OR h < 250 OR w < h * 1.45# THEN lngRichBad = "a rich menu is 800 to 2500 wide, 250 or more high and at least 1.45 times as wide as high"
    lngRichHead = JsonPair("size", "{" + JsonPair("width", lnInt$(w)) + "," + JsonPair("height", lnInt$(h)) + "}") + "," + JsonPair("selected", MID$("falsetrue", 1 - 5 * (isOpen <> 0), 5)) + "," + JsonField("name", menuName) + "," + JsonField("chatBarText", barText)
END SUB

' A part of the picture that can be tapped: x, y from the top left.
SUB LineRichArea (x AS LONG, y AS LONG, w AS LONG, h AS LONG, action AS STRING)
    IF lngRichHead = "" THEN lngRichBad = "LineRichArea goes after LineRichMenu"
    IF lngRichN >= 20 THEN lngRichBad = "more than 20 buttons in a rich menu": EXIT SUB
    lngRichN = lngRichN + 1
    lnJoin lngRichAreas, "{" + lnArea$("bounds", x, y, w, h) + "," + JsonPair("action", lnJson$(action)) + "}"
END SUB

' Parts the picture evenly for the LineRichButton lines that follow.
SUB LineRichGrid (columns AS LONG, rows AS LONG)
    IF columns < 1 OR rows < 1 OR columns > 20 OR rows > 20 THEN lngRichBad = "LineRichGrid: 1 to 20 columns and rows": EXIT SUB
    lngRichCols = columns: lngRichRows = rows: lngRichAt = 0
END SUB

' The action of the next part of the grid, from left to right and then the
' next row; "" leaves the part without one.
SUB LineRichButton (action AS STRING)
    DIM c AS LONG, r AS LONG, x AS LONG, y AS LONG
    IF lngRichCols = 0 THEN lngRichBad = "LineRichButton goes after LineRichGrid": EXIT SUB
    IF lngRichAt >= lngRichCols * lngRichRows THEN lngRichBad = "more buttons than parts of the LineRichGrid": EXIT SUB
    c = lngRichAt MOD lngRichCols: r = lngRichAt \ lngRichCols
    lngRichAt = lngRichAt + 1
    IF action = "" THEN EXIT SUB
    x = c * lngRichW \ lngRichCols: y = r * lngRichH \ lngRichRows
    LineRichArea x, y, (c + 1) * lngRichW \ lngRichCols - x, (r + 1) * lngRichH \ lngRichRows - y, action
END SUB

' Asks LINE whether the rich menu made is right, without creating it.
FUNCTION LineRichMenuValid%
    LineRichMenuValid% = 0
    IF NOT lnRichReady THEN EXIT FUNCTION
    lnDo "POST", "/v2/bot/richmenu/validate", lnRichJson$
    LineRichMenuValid% = lngOk
END FUNCTION

' Creates the rich menu made, with its picture (a JPEG or PNG file up to
' 1 MB) when it is given, and gives its id. When only the picture fails, the
' id is given and LineOk is 0: try LineRichMenuPicture again.
FUNCTION LineRichMenuCreate$ (OPTIONAL pictureFile AS STRING = "")
    DIM id AS STRING, kind AS STRING, bytes AS STRING
    IF NOT lnRichReady THEN EXIT FUNCTION
    IF pictureFile <> "" THEN
        bytes = lnPicture$(pictureFile, kind)
        IF bytes = "" THEN EXIT FUNCTION
    END IF
    lnDo "POST", "/v2/bot/richmenu", lnRichJson$
    IF NOT lngOk THEN EXIT FUNCTION
    id = LineAnswerField$("richMenuId")
    lngRichHead = "": lngRichCols = 0
    LineRichMenuCreate$ = id
    IF bytes <> "" THEN lnUpload id, bytes, kind
END FUNCTION

' Gives a rich menu its picture, once: another picture needs a new menu.
SUB LineRichMenuPicture (menuId AS STRING, pictureFile AS STRING)
    DIM kind AS STRING, bytes AS STRING
    bytes = lnPicture$(pictureFile, kind)
    IF bytes <> "" THEN lnUpload menuId, bytes, kind
END SUB

' The rich menu everybody sees who has none of their own; "" is none.
SUB LineRichMenuDefault (OPTIONAL menuId AS STRING = "")
    IF menuId = "" THEN
        lnDo "DELETE", "/v2/bot/user/all/richmenu", ""
    ELSE
        lnDo "POST", "/v2/bot/user/all/richmenu/" + UrlEncode(menuId), ""
    END IF
END SUB

FUNCTION LineRichMenuDefaultId$
    LineRichMenuDefaultId$ = lnAsk$("/v2/bot/user/all/richmenu", "richMenuId")
END FUNCTION

' Gives a rich menu to a user, or to many (ids with commas or spaces
' between, sent in parts of 500).
SUB LineRichMenuLink (menuId AS STRING, userIds AS STRING)
    IF menuId = "" THEN lnFail "no rich menu": EXIT SUB
    lnRichUsers "link", menuId, userIds
END SUB

' Takes it from them again: they see the default one.
SUB LineRichMenuUnlink (userIds AS STRING)
    lnRichUsers "unlink", "", userIds
END SUB

' The id of the rich menu a user was given ("" and LineStatus 404: none).
FUNCTION LineRichMenuOf$ (userId AS STRING)
    IF userId = "" THEN lnFail "no user": EXIT FUNCTION
    LineRichMenuOf$ = lnAsk$("/v2/bot/user/" + UrlEncode(userId) + "/richmenu", "richMenuId")
END FUNCTION

' Gives a rich menu an alias for LineActionRichMenu (a-z, 0-9, _ and -, up
' to 32). An alias that exists moves to this menu.
SUB LineRichMenuAlias (aliasId AS STRING, menuId AS STRING)
    IF NOT lnOnly(aliasId, "abcdefghijklmnopqrstuvwxyz0123456789_-", 32) THEN lnFail "an alias is 1 to 32 of a-z, 0-9, _ and -": EXIT SUB
    lnDo "POST", "/v2/bot/richmenu/alias", "{" + JsonField("richMenuAliasId", aliasId) + "," + JsonField("richMenuId", menuId) + "}"
    IF lngStatus = 400 AND INSTR(LCASE$(lngError), "conflict") > 0 THEN lnDo "POST", "/v2/bot/richmenu/alias/" + aliasId, "{" + JsonField("richMenuId", menuId) + "}"
END SUB

SUB LineRichMenuAliasDelete (aliasId AS STRING)
    IF aliasId = "" THEN lnFail "no alias": EXIT SUB
    lnDo "DELETE", "/v2/bot/richmenu/alias/" + UrlEncode(aliasId), ""
END SUB

SUB LineRichMenuDelete (menuId AS STRING)
    IF menuId = "" THEN lnFail "no rich menu": EXIT SUB
    lnDo "DELETE", "/v2/bot/richmenu/" + UrlEncode(menuId), ""
END SUB

' The ids of all rich menus made with the API, with commas between.
' LineAnswerField("richmenus[0].name") has the rest.
FUNCTION LineRichMenuList$
    DIM r AS STRING
    r = lnApi("GET", "/v2/bot/richmenu/list", "")
    IF NOT lngOk THEN EXIT FUNCTION
    IF lnParsed THEN LineRichMenuList$ = lnIds$(lngAnswerH, "richmenus", ".richMenuId")
END FUNCTION

'-------------------------------------------------------------------------------
' Narrowcast: messages to the friends of the bot that LineTarget... describe
'-------------------------------------------------------------------------------
'   LineTargetArea "th_01": LineTargetAge 20, 40
'   LineNarrowcast "New shop in Bangkok!"

' The next LineNarrowcast goes only to users of a gender: "male", "female".
' Several LineTarget... lines: only those all of them fit.
SUB LineTargetGender (gender AS STRING)
    lnTargetOneOf "gender", gender, "|male|female|"
END SUB

' ... from an age on and below another: 15, 20, 25 ... 70 (0 is no limit).
SUB LineTargetAge (fromAge AS LONG, OPTIONAL belowAge AS LONG = 0)
    lnTargetRange "age", "age_", fromAge, belowAge, "|15|20|25|30|35|40|45|50|55|60|65|70|"
END SUB

' ... who have been friends for some days: 7, 30, 90, 180, 365 (0 is no
' limit): LineTargetFriendDays 0, 30 is the new ones.
SUB LineTargetFriendDays (fromDays AS LONG, OPTIONAL belowDays AS LONG = 0)
    lnTargetRange "subscriptionPeriod", "day_", fromDays, belowDays, "|7|30|90|180|365|"
END SUB

' ... in some areas, with commas between: "th_01, th_03" (the codes are in
' the Messaging API reference: th_01 is Bangkok).
SUB LineTargetArea (areas AS STRING)
    lnTargetOneOf "area", areas, ""
END SUB

' ... with a phone of a kind: "ios", "android".
SUB LineTargetPhone (phones AS STRING)
    lnTargetOneOf "appType", phones, "|ios|android|"
END SUB

' ... that a demographic filter object describes (JSON text).
SUB LineTargetJson (filter AS STRING)
    lnTarget lnJson$(filter)
END SUB

' ... in an audience (its number). With more than one: in any of them.
SUB LineTargetAudience (audienceId AS STRING)
    lnAudience audienceId, 1
END SUB

' ... not in an audience.
SUB LineTargetExcept (audienceId AS STRING)
    lnAudience audienceId, 2
END SUB

' Sends the messages made (and text$) to the friends the LineTarget... lines
' describe, to most& of them at the most when it is given. LINE sends them
' later: LineNarrowcastStatus tells how it goes. Without any target or most&
' nothing is sent (LineBroadcast is for everybody).
SUB LineNarrowcast (OPTIONAL text AS STRING = "", OPTIONAL most AS LONG = 0)
    DIM b AS STRING, bad AS STRING, r AS STRING
    IF text <> "" THEN LineAddText text
    bad = lngTargetBad
    IF lngTargetN > 10 THEN bad = "more than 10 targets"
    IF lngAudN(1) + lngAudN(2) > 10 THEN bad = "more than 10 audiences"
    IF most < 0 THEN bad = "a narrowcast to fewer than 0 users"
    IF bad = "" AND lngTargetN + lngAudN(1) + lngAudN(2) = 0 AND most = 0 THEN bad = "LineNarrowcast has no target (LineTarget...; LineBroadcast sends to everybody)"
    IF lngAudN(1) > 0 THEN r = lnAll$(lngAud(1), lngAudN(1), "or")
    IF lngAudN(2) > 0 THEN
        lnJoin r, "{" + JsonField("type", "operator") + "," + JsonPair("not", lnAll$(lngAud(2), lngAudN(2), "or")) + "}"
        IF lngAudN(1) > 0 THEN r = "{" + JsonField("type", "operator") + "," + JsonPair("and", "[" + r + "]") + "}"
    END IF
    IF r <> "" THEN b = "," + JsonPair("recipient", r)
    IF lngTargetN > 0 THEN b = b + "," + JsonPair("filter", "{" + JsonPair("demographic", lnAll$(lngTarget, lngTargetN, "and")) + "}")
    IF most > 0 THEN b = b + "," + JsonPair("limit", "{" + JsonPair("max", lnInt$(most)) + "}")
    lngTarget = "": lngTargetN = 0: lngTargetBad = ""
    lngAud(1) = "": lngAud(2) = "": lngAudN(1) = 0: lngAudN(2) = 0
    IF bad <> "" THEN lnForget: lngKey = "": lnFail bad: EXIT SUB
    IF lnNothing THEN EXIT SUB
    b = "{" + JsonPair("messages", lnMessages$) + b + lnTail$ + "}"
    lnPost "/v2/bot/message/narrowcast", b
    IF lngOk THEN lngNarrowId = lngRequestId
END SUB

' How the last LineNarrowcast goes (or the one with a LineRequestId):
' "waiting", "sending", "succeeded" or "failed". LineAnswerField has the rest:
' "successCount", "failureCount", "targetCount", "failedDescription".
FUNCTION LineNarrowcastStatus$ (OPTIONAL requestId AS STRING = "")
    DIM r AS STRING
    r = requestId
    IF r = "" THEN r = lngNarrowId
    IF r = "" THEN lnFail "no narrowcast to ask about": EXIT FUNCTION
    LineNarrowcastStatus$ = lnAsk$("/v2/bot/message/progress/narrowcast?requestId=" + UrlEncode(r), "phase")
END FUNCTION

'-------------------------------------------------------------------------------
' Friends, members and numbers
'-------------------------------------------------------------------------------

' The ids of the members of a group or room, with commas between (verified
' and premium accounts only).
FUNCTION LineMembers$ (groupId AS STRING)
    IF groupId = "" THEN lnFail "no group": EXIT FUNCTION
    LineMembers$ = lnAllIds$(lnChat$(groupId) + "/members/ids", "memberIds", 0)
END FUNCTION

' The ids of the friends of the bot, with commas between, as LineMulticast
' takes them; about most& of them when it is given (verified and premium
' accounts only). When a request in between fails, those that came are given
' and LineOk is 0.
FUNCTION LineFollowers$ (OPTIONAL most AS LONG = 0)
    LineFollowers$ = lnAllIds$("/v2/bot/followers/ids?limit=1000", "userIds", most)
END FUNCTION

' How many messages the channel may send this month (-1: no limit, or no
' answer: LineOk) and how many it has sent.
FUNCTION LineQuota&
    DIM v AS STRING
    v = lnAsk$("/v2/bot/message/quota", "value")
    LineQuota& = NumberOf(v, -1, 0, 2147483647)
END FUNCTION

FUNCTION LineQuotaUsed&
    LineQuotaUsed& = NumberOf(lnAsk$("/v2/bot/message/quota/consumption", "totalUsage"), 0, 0, 2147483647)
END FUNCTION

' How many messages of a kind ("reply", "push", "multicast", "broadcast") the
' bot sent on a day, "2026-12-31" (days of Japan, UTC+9). -1 while LINE has
' not counted them (that takes about a day).
FUNCTION LineSentCount& (kind AS STRING, day AS STRING)
    DIM k AS STRING
    k = LCASE$(kind)
    LineSentCount& = -1
    IF INSTR("|reply|push|multicast|broadcast|", "|" + k + "|") = 0 THEN lnFail "no kind " + kind + " (reply, push, multicast, broadcast)": EXIT FUNCTION
    LineSentCount& = lnCounted&("/v2/bot/message/delivery/" + k, day, "success")
END FUNCTION

' How many users had added the bot by a day (also those who blocked it
' later: LineAnswerField("blocks")). -1 while LINE has not counted them.
FUNCTION LineFollowerCount& (day AS STRING)
    LineFollowerCount& = lnCounted&("/v2/bot/insight/followers", day, "followers")
END FUNCTION

'-------------------------------------------------------------------------------
' The webhook address LINE has
'-------------------------------------------------------------------------------

' The Webhook URL of the channel; LineAnswerField("active") is "true" when
' Use webhook is on.
FUNCTION LineWebhookUrl$
    LineWebhookUrl$ = lnAsk$("/v2/bot/channel/webhook/endpoint", "endpoint")
END FUNCTION

' Sets it (https://, up to 500 characters). It can take a minute.
SUB LineSetWebhookUrl (url AS STRING)
    IF LCASE$(LEFT$(url, 8)) <> "https://" OR LEN(url) > 500 THEN lnFail "a webhook URL starts with https:// and has up to 500 characters": EXIT SUB
    lnDo "PUT", "/v2/bot/channel/webhook/endpoint", "{" + JsonField("endpoint", url) + "}"
END SUB

' Lets LINE send a test to the webhook (or to url$) and gives -1 when it was
' answered with 200; LineAnswerField("reason") and "detail" say what
' happened. Ask from another program than the bot: a bot that waits for this
' answer cannot answer the test.
FUNCTION LineTestWebhook% (OPTIONAL url AS STRING = "")
    DIM b AS STRING
    b = "{}"
    IF url <> "" THEN b = "{" + JsonField("endpoint", url) + "}"
    lnDo "POST", "/v2/bot/channel/webhook/test", b
    LineTestWebhook% = 0
    IF lngOk THEN LineTestWebhook% = (LineAnswerField$("success") = "true")
END FUNCTION

'-------------------------------------------------------------------------------
' The module's own: who gets a narrowcast
'-------------------------------------------------------------------------------

SUB lnTarget (filter AS STRING)
    lngTargetN = lngTargetN + 1
    lnJoin lngTarget, filter
END SUB

' A target that is wrong stops the send: it would go to too many.
SUB lnTargetOneOf (kind AS STRING, words AS STRING, allowed AS STRING)
    DIM i AS LONG, w AS STRING, l AS STRING, ok AS LONG
    lnSplit words
    FOR i = 1 TO lngIdN
        w = LCASE$(lngId(i))
        IF allowed <> "" THEN
            ok = INSTR(allowed, "|" + w + "|")
        ELSE
            ok = LEN(w) = 5 AND INSTR("|jp_|tw_|th_|", "|" + LEFT$(w, 3) + "|") > 0 AND lnOnly(MID$(w, 4), "0123456789", 2)
        END IF
        IF ok = 0 THEN lngTargetBad = "no " + kind + " " + lngId(i) + " to send to": EXIT SUB
        lnJoin l, w
    NEXT
    IF l = "" THEN lngTargetBad = "no " + kind + " to send to": EXIT SUB
    lnTarget "{" + JsonField("type", kind) + "," + JsonPair("oneOf", JsonList(l)) + "}"
END SUB

SUB lnTargetRange (kind AS STRING, prefix AS STRING, a AS LONG, b AS LONG, allowed AS STRING)
    DIM r AS STRING
    IF a > 0 THEN r = "," + JsonField("gte", prefix + lnInt$(a))
    IF b > 0 THEN r = r + "," + JsonField("lt", prefix + lnInt$(b))
    IF r = "" OR (a > 0 AND b > 0 AND a >= b) THEN r = "": lngTargetBad = kind + ": from a number to a larger one"
    IF a <> 0 AND INSTR(allowed, "|" + lnInt$(a) + "|") = 0 THEN r = "": lngTargetBad = kind + ": LINE has no limit" + STR$(a)
    IF b <> 0 AND INSTR(allowed, "|" + lnInt$(b) + "|") = 0 THEN r = "": lngTargetBad = kind + ": LINE has no limit" + STR$(b)
    IF r <> "" THEN lnTarget "{" + JsonField("type", kind) + r + "}"
END SUB

' An audience to send to (list 1) or not to (list 2).
SUB lnAudience (audienceId AS STRING, list AS LONG)
    DIM a AS STRING
    a = Str_Trim(audienceId)
    IF NOT lnOnly(a, "0123456789", 18) THEN lngTargetBad = "an audience is a number, not " + audienceId: EXIT SUB
    lngAudN(list) = lngAudN(list) + 1
    lnJoin lngAud(list), "{" + JsonField("type", "audience") + "," + JsonPair("audienceGroupId", a) + "}"
END SUB

' The filters or audiences of list as one: the only one, or all of them
' joined with "and" or "or".
FUNCTION lnAll$ (list AS STRING, n AS LONG, op AS STRING)
    IF n = 1 THEN lnAll$ = list ELSE lnAll$ = "{" + JsonField("type", "operator") + "," + JsonPair(op, "[" + list + "]") + "}"
END FUNCTION

'-------------------------------------------------------------------------------
' The module's own: rich menus
'-------------------------------------------------------------------------------

FUNCTION lnRichReady%
    lnRichReady% = 0
    IF lngRichBad <> "" THEN lnFail lngRichBad: EXIT FUNCTION
    IF lngRichHead = "" THEN lnFail "no rich menu made (LineRichMenu)": EXIT FUNCTION
    lnRichReady% = -1
END FUNCTION

FUNCTION lnRichJson$
    lnRichJson$ = "{" + lngRichHead + "," + JsonPair("areas", "[" + lngRichAreas + "]") + "}"
END FUNCTION

' The bytes of a picture LINE takes for a rich menu, and its Content-Type;
' "" (and why) when it is none.
FUNCTION lnPicture$ (file AS STRING, kind AS STRING)
    DIM b AS STRING, f AS LONG, size AS _INTEGER64, e AS LONG
    IF NOT _FILEEXISTS(file) THEN lnFail "no picture " + file: EXIT FUNCTION
    TRY
        f = FREEFILE
        OPEN file FOR BINARY ACCESS READ AS #f
        size = LOF(f)
        IF size <= 1048576 THEN b = SPACE$(size): GET #f, , b
        CLOSE #f
    CATCH e
        CLOSE #f
        b = ""
    END TRY
    IF size > 1048576 THEN lnFail "the picture is larger than 1 MB: " + file: EXIT FUNCTION
    kind = ""
    IF LEFT$(b, 8) = CHR$(137) + "PNG" + CHR$(13) + CHR$(10) + CHR$(26) + CHR$(10) THEN kind = "image/png"
    IF LEFT$(b, 3) = CHR$(255) + CHR$(216) + CHR$(255) THEN kind = "image/jpeg"
    IF kind = "" THEN lnFail "not a JPEG or PNG picture: " + file: EXIT FUNCTION
    lnPicture$ = b
END FUNCTION

SUB lnUpload (menuId AS STRING, bytes AS STRING, kind AS STRING)
    IF menuId = "" THEN lnFail "no rich menu": EXIT SUB
    lngBodyType = kind: lngSlow = -1
    lnSend "POST", lngDataBase + "/v2/bot/richmenu/" + UrlEncode(menuId) + "/content", bytes
END SUB

SUB lnRichUsers (what AS STRING, menuId AS STRING, userIds AS STRING)
    DIM b AS STRING, first AS LONG, last AS LONG
    lnSplit userIds
    IF lngIdN = 0 THEN lnFail "no user": EXIT SUB
    IF lngIdN = 1 THEN
        b = "/v2/bot/user/" + UrlEncode(lngId(1)) + "/richmenu"
        IF what = "link" THEN lnDo "POST", b + "/" + UrlEncode(menuId), "" ELSE lnDo "DELETE", b, ""
        EXIT SUB
    END IF
    FOR first = 1 TO lngIdN STEP lngMaxIds
        last = first + lngMaxIds - 1
        IF last > lngIdN THEN last = lngIdN
        b = JsonPair("userIds", lnIdList$(first, last))
        IF what = "link" THEN b = JsonField("richMenuId", menuId) + "," + b
        lnDo "POST", "/v2/bot/richmenu/bulk/" + what, "{" + b + "}"
        IF NOT lngOk THEN lngError = "users" + STR$(first) + " to" + STR$(last) + ": " + lngError: EXIT SUB
    NEXT
END SUB

'-------------------------------------------------------------------------------
' The module's own: lists and numbers
'-------------------------------------------------------------------------------

' The ids of a list that comes in pages; most 0 is all of them.
FUNCTION lnAllIds$ (route AS STRING, field AS STRING, most AS LONG)
    DIM all AS STRING, u AS STRING, token AS STRING, nextToken AS STRING, page AS STRING, got AS LONG
    DO
        u = route
        IF token <> "" THEN u = u + MID$("?&", 1 - (INSTR(route, "?") > 0), 1) + "start=" + UrlEncode(token)
        page = lnApi("GET", u, "")
        IF NOT lngOk THEN EXIT DO
        IF NOT lnParsed THEN EXIT DO
        page = lnIds$(lngAnswerH, field, "")
        IF page <> "" THEN lnJoin all, page
        got = got + Json_Count(lngAnswerH, field)
        nextToken = LineAnswerField$("next")
        IF nextToken = "" OR nextToken = token OR (most > 0 AND got >= most) THEN EXIT DO
        token = nextToken
    LOOP
    lnAllIds$ = all
END FUNCTION

' A number LINE counts for a day; -1 when it is not there (yet).
FUNCTION lnCounted& (route AS STRING, day AS STRING, field AS STRING)
    DIM d AS STRING, v AS STRING, i AS LONG
    lnCounted& = -1
    FOR i = 1 TO LEN(day)
        IF MID$(day, i, 1) <> "-" THEN d = d + MID$(day, i, 1)
    NEXT
    IF LEN(d) <> 8 OR NOT lnOnly(d, "0123456789", 8) THEN lnFail "a day is written 2026-12-31, not " + day: EXIT FUNCTION
    v = lnAsk$(route + "?date=" + d, field)
    lnCounted& = NumberOf(v, -1, 0, 2147483647)
END FUNCTION
