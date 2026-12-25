# Reference

Every statement and function of linebot. `[...]` may be left out. Ids (users `U...`, groups
`C...`, rooms `R...`, messages) are text. linebot imports webnest (the server, JSON text, signatures,
URL encoding), so the names of webnest
(`Web`, `WebPoll`, `Route`, `Reply`, ...) are in the program too. Names that start with `ln` are
the module's own and may change.

Rich menus, narrowcasts, numbers and the webhook address are in the module
[linebot_admin](#module-linebot_admin).

## The channel and the webhook

| | |
|---|---|
| `LineToken token$` | the channel access token; sent as `Authorization: Bearer <token>` |
| `LineSecret secret$` | the channel secret; webhook requests are checked with it |
| `LineApiBase url$` | where the Messaging API is; default `https://api.line.me` |
| `LineDataBase url$` | where the content of messages is; default `https://api-data.line.me` |
| `LineWebhook port[, path$]` | starts a webnest server on port for `POST path$` (default `/callback`); it calls `WebQuiet` (`WebQuiet 0` after it shows each request) |
| `LinePoll` | waits for the next event and gives -1; 0 after `LineStop`. Without a webhook: 0 when no `LineFakeEvent` is left |
| `LineCheck` | -1 when an event is there now, else 0 at once |
| `LineStop` | `LinePoll` gives 0 after this turn, and the server closes. `LineWebhook` or `LineFakeEvent` after that starts again, with the events that were still waiting |
| `LineRefused` | how many webhook requests had a signature that was not right |

A `POST` to the webhook path is read only when its `X-Line-Signature` header is the Base64 of the
HMAC-SHA256 of the body with the channel secret; it is answered `200 {}` and its events come one
per turn, in order. A wrong or missing signature is answered `401`, a body that is not JSON `400`,
and every webhook request while there is no channel secret `500`. Other paths and methods are answered
`404`. LINE wants an `https://` webhook URL: put the port behind a reverse proxy or a tunnel with a
certificate.

The server can answer other requests too, such as the pictures that LINE fetches from the bot:
`WebFiles "/qr", "qr"` (webnest) gives the files of a folder, and in a loop with `LineCheck` the
`Route` lines of webnest work beside the events:

```basic
'$IMPORT:'linebot'
'$IMPORT:'codemark'
LineToken token$: LineSecret secret$
LineWebhook 8080
DO
    IF LineCheck THEN
        IF LineCommand("code") THEN LineAddImage "https://example.com/code/42": LineReply
    ELSEIF Route("GET", "/code/:id") THEN
        Reply QrPng("order " + Param("id")), "image/png"
    END IF
    _DELAY 0.01
LOOP
```

## The event of this turn

| | |
|---|---|
| `LineEvent` | `"message"`, `"postback"`, `"follow"`, `"unfollow"`, `"join"`, `"leave"`, `"memberJoined"`, `"memberLeft"`, `"unsend"`, `"videoPlayComplete"`, `"messageEdited"`, `"beacon"`, ... |
| `LineMessageType` | `"text"`, `"sticker"`, `"image"`, `"video"`, `"audio"`, `"file"`, `"location"`; `""` when not a message |
| `LineText` | the text of a text message |
| `LineMessageId` | the id of the message (for `LineContent`) |
| `LinePackageId`, `LineStickerId` | the sticker of a sticker message |
| `LineUser` | `source.userId` |
| `LineGroup` | the group or room id; `""` in a one-to-one chat |
| `LineTo` | where to push an answer: the group or room, else the user |
| `LineReplyToken` | the reply token (`LineReply` uses it) |
| `LinePostback(data$)` | -1 when the event is a postback with that data; `""` takes any |
| `LinePostbackData` | the data of a postback |
| `LineCommand(name$)` | -1 when the text is `/name`, alone or followed by words; letters in any case |
| `LineCommandName`, `LineArgs` | the command in lower case without `/`, and the words after it |
| `LineMemberIds` | who joined or left a group (`memberJoined`, `memberLeft`): ids with commas between |
| `LinePostbackDate` | what a user picked with a `LineActionDate` button: `2026-12-31`, `18:30` or `2026-12-31T18:30` |
| `LineMentioned` | -1 when the text mentions the bot |
| `LineUnsentId` | the id of the message a user took back (`unsend`) |
| `LineTrackingId` | the id of the video a user watched to the end (`videoPlayComplete`) |
| `LineLatitude`, `LineLongitude` | the place of a location message (`LineField("message.address")` is its address) |
| `LineFileName` | the name of a file message |
| `LineEventId` | `webhookEventId`: the same when LINE sends the event again |
| `LineIsRedelivery` | -1 when LINE sends the event again (`deliveryContext.isRedelivery`) |
| `LineField(path$)` | any field of the event: `LineField("message.latitude")` |
| `LineEventJson` | the whole event, JSON text |

## Messages

Up to 5 messages go out together with the next `LineReply`, `LinePush`, `LineMulticast`,
`LineNarrowcast` (module `linebot_admin`) or `LineBroadcast`, and are gone after it; more are dropped, and `LineError` says so (also after the
send, with `LineOk` -1).

| | |
|---|---|
| `LineAddText text$` | `{"type":"text","text":...}` |
| `LineAddSticker packageId$, stickerId$` | `{"type":"sticker",...}` |
| `LineAddImage url$[, previewUrl$]` | `{"type":"image","originalContentUrl":...,"previewImageUrl":...}`; https, JPEG or PNG |
| `LineAddVideo url$, previewUrl$[, trackingId$]` | a video (https, MP4) and its picture; with a tracking id the event `videoPlayComplete` comes |
| `LineAddAudio url$, milliseconds` | a sound and how long it is |
| `LineAddLocation title$, address$, latitude, longitude` | a place on the map |
| `LineAddFlex altText$, contents$` | `{"type":"flex","altText":...,"contents":contents$}`: a bubble or carousel as JSON text |
| `LineAddJson message$` | any message object as JSON text; an empty one is ignored |
| `LineQuickReply label$[, text$]` | a quick reply button that sends `text$` (or `label$`) |
| `LineQuickPostback label$, data$[, displayText$]` | a quick reply button that sends a postback |
| `LineQuickAction action$[, iconUrl$]` | a quick reply button with any action, and a small picture (https, PNG) |
| `LineMessagesValid([kind$])` | asks LINE whether the messages made are right for `"push"` (the default), `"reply"`, `"multicast"`, `"narrowcast"` or `"broadcast"`; they stay for the next send |

Quick reply buttons (up to 13; `LineError` says when there were more) go on the last message. When
there is no message, nothing is sent, the buttons are gone, `LineOk` is 0 and `LineError` says why.

JSON given to `LineAddFlex`, `LineAddJson`, `LineCall`, `LineFakeEvent` and `LineFakeReply` may be written with `'` for `"` when it starts with `{'`
or `[{'` (spaces may stand between): `LineAddJson "{'type':'text','text':'It\'s open'}"`. Write `\'` for a `'` inside a value; a `"`
inside one is escaped for you. Text a user typed does not belong in it as it is: a `'` ends the
value. All other text goes out byte for byte.

### For the next message or send

These count for the next send only.

| | |
|---|---|
| `LineQuote [quoteToken$]` | the next text or sticker quotes the message of this turn (or the one of the token) |
| `LineMention name$, userId$` | `{name}` in the next text mentions a user; `"all"` as the id is everybody. In groups and rooms, with `LineReply` and `LinePush` |
| `LineEmoji name$, productId$, emojiId$` | `{name}` in the next text is a LINE emoji |
| `LineSender name$[, iconUrl$]` | the name (up to 20 characters) and picture the messages show for the bot |
| `LineSilent` | the phones make no sound (`notificationDisabled`) |

```basic
LineMention "who", LineUser
LineReply "Welcome, {who}!"
```

### Actions

What a tap on a button does. They give JSON text for `LineButton`, `LineQuickAction`,
`LineFlexButton`, `LineRichButton` and the others that take an `action$`.

| | |
|---|---|
| `LineActionMessage(label$[, text$])` | the user says `text$` (or `label$`) |
| `LineActionPostback(label$, data$[, displayText$, inputOption$, fillInText$])` | a postback event; `inputOption$` is `closeRichMenu`, `openRichMenu`, `openKeyboard` (with `fillInText$` in it) or `openVoice` |
| `LineActionLink(label$, url$[, desktopUrl$])` | opens `https://`, `tel:`, `line://` ... |
| `LineActionDate(label$, data$[, mode$, initial$, earliest$, latest$])` | picks a `"date"` (the default), `"time"` or `"datetime"`: a postback with `LinePostbackDate` |
| `LineActionCopy(label$, text$)` | copies a text |
| `LineActionCamera(label$)`, `LineActionPhotos(label$)`, `LineActionLocation(label$)` | the camera, the photos, a place: quick replies only |
| `LineActionRichMenu(label$, aliasId$, data$)` | changes to another rich menu: rich menus only |

### Buttons, carousels, picture maps

| | |
|---|---|
| `LineAddButtons altText$, text$[, title$, imageUrl$, shape$, fit$]` | a text with up to 4 `LineButton`; `shape$` is `rectangle` or `square`, `fit$` `cover` or `contain`; `altText$` `""` is the text |
| `LineAddConfirm altText$, text$, action1$, action2$` | a question with two buttons |
| `LineAddCarousel altText$[, shape$, fit$]` | up to 10 `LineColumn` side by side |
| `LineColumn text$[, title$, imageUrl$]` | a column, with up to 3 `LineButton` (the same number in every one) |
| `LineButton action$` | a button of the buttons message or column |
| `LineTap action$` | what a tap beside the buttons does |
| `LineAddPictures altText$` | up to 10 `LinePicture imageUrl$, action$` side by side |
| `LineAddImagemap altText$, baseUrl$[, height]` | a picture 1040 wide with up to 50 parts to tap. LINE asks for `baseUrl$/1040`, `/700`, `/460`, `/300`, `/240` |
| `LineMapLink x, y, w, h, url$[, label$]`, `LineMapMessage x, y, w, h, text$[, label$]`, `LineMapCopy x, y, w, h, text$[, label$]` | a part of it that opens a link, says or copies a text |
| `LineMapVideo x, y, w, h, url$, previewUrl$[, linkUrl$, linkLabel$]` | a video that plays in it |

### Flex messages

| | |
|---|---|
| `LineFlex altText$[, size$]` | a Flex message with one bubble; `size$` is `nano`, `micro`, `deca`, `hecto`, `kilo`, `mega` or `giga` |
| `LineFlexBubble` | another bubble beside it (up to 12) |
| `LineFlexHeader [style$]`, `LineFlexBody [style$]`, `LineFlexFooter [style$]` | what follows goes there; the body when none is named |
| `LineFlexHero url$[, style$, action$]` | the large picture of the bubble |
| `LineFlexVideo url$, previewUrl$[, shape$]` | a video in its place: one bubble only, size `kilo`, `mega` or `giga` |
| `LineFlexText text$[, style$, action$]` | a text |
| `LineFlexRow left$, right$[, leftStyle$, rightStyle$]` | two texts in a line |
| `LineFlexImage url$[, style$, action$]`, `LineFlexIcon url$[, style$]` | a picture; a small one in a `"baseline"` box |
| `LineFlexButton action$[, style$]` | a button |
| `LineFlexLine [style$]` | a line between |
| `LineFlexBox layout$[, style$, action$]` ... `LineFlexBoxEnd` | a box: `"horizontal"`, `"vertical"` or `"baseline"`; boxes go into each other |
| `LineFlexJson component$` | any component as JSON text |

`style$` is words with spaces between: a colour (`#06C755`; the background of a box or picture), a
size (`xxs` to `5xl`, `full` for a picture, `sm` or `md` for a button), `bold`, `italic`, `underline`,
`line-through`, `nowrap`, `start`, `center`, `end`, `top`, `bottom`, `primary`, `secondary`, `link`,
`cover`, `fit`, a shape (`20:13`), and any property of the part as `name=value` (`margin=md`,
`flex=2`, `cornerRadius=8px`). The last word of a kind counts. A word the part does not have is left
out, and `LineError` says so.

```basic
LineFlex "Table 4 is free"
LineFlexText "Table 4", "bold xl"
LineFlexRow "Guests", "2"
LineFlexFooter
LineFlexButton LineActionPostback("Book", "table=4"), "primary #06C755"
LineReply
```

Ready layouts; the Flex statements above may add more to them:

| | |
|---|---|
| `LineReceipt title$, shop$[, note$, altText$]`, `LineReceiptItem item$, amount$`, `LineReceiptTotal amount$[, label$]` | a receipt; amounts are text, as they are to be read |
| `LineCard title$, text$[, imageUrl$, altText$]`, `LineCardButton action$[, style$]`, `LineNextCard title$, text$[, imageUrl$]` | a card with buttons, and more beside it |
| `LineMenu title$[, imageUrl$, altText$]`, `LineMenuItem item$, price$[, action$]` | a menu; a tap on an item does its action |

## Sending

| | |
|---|---|
| `LineReply [text$]` | `POST /v2/bot/message/reply` with the reply token of this turn; `text$` is one more text message. Free; a token works once, within a minute |
| `LinePush to$[, text$]` | `POST /v2/bot/message/push` to a user, group or room |
| `LineMulticast userIds$[, text$]` | `POST /v2/bot/message/multicast`; ids with commas, spaces or line breaks between. More than 500 go in parts of 500, until one fails; `LineMulticastSent` is how many users the message went to |
| `LineBroadcast [text$]` | `POST /v2/bot/message/broadcast` to every friend |
| `LineDisplayName(userId$[, groupId$])` | `displayName` of `GET /v2/bot/profile/{userId}`; with a group or room, that of a member, friend or not |
| `LineContent(messageId$)` | the bytes of `GET {data base}/v2/bot/message/{id}/content`; `LineOk` is 0 while LINE still prepares them (status 202) |
| `LineCall(verb$, route$, json$)` | any route: `LineCall("GET", "/v2/bot/info", "")` |
| `LineOk`, `LineError`, `LineStatus` | -1 when the last request worked; LINE's `message` (and the first of its `details`) when not; the HTTP status (-1: no answer) |
| `LineAnswer`, `LineAnswerField(path$)` | the last answer, and a field of it: `LineAnswerField("sentMessages[0].id")` |
| `LineRequestId` | the id LINE gave the last request |

Without a token (`LineToken`) nothing is asked and `LineError` says so; `LinePoll` with a webhook
prints it once and goes on taking events (not in record mode). `LineReply` outside the turn of an
event has no reply token: `LineError` is never `""` after it.

Push, multicast, narrowcast and broadcast count toward the monthly message limit of the channel.
Nothing is sent again by itself after an error, but with `LineRetry`:

| | |
|---|---|
| `LineRetry times[, waitSeconds]` | makes a request again, up to `times` more (0: never, the default), after `waitSeconds` (1), then twice as long each time, up to a minute. Only when it is safe: LINE was busy (429, but not a used up monthly limit); or it did not answer or failed (5xx) and the request was a question or has a retry key. All sends but `LineReply` get a key for this |
| `LineRetryKey key$` | the retry key of the next send (not `LineReply`): sending again with the same key within 24 hours, even from another run of the program, does not reach anybody twice. LINE answers 409 then, and `LineOk` is -1 |
| `LineNewRetryKey` | a new key (a UUID) |

## People and groups

| | |
|---|---|
| `LineProfile(userId$[, groupId$])` | -1 when the profile came: `LineAnswerField("displayName")`, `"pictureUrl"`, `"statusMessage"`, `"language"` |
| `LineGroupName(groupId$)`, `LineMemberCount(groupId$)` | of a group; the count of a room too |
| `LineLeave groupId$` | the bot leaves the group or room |
| `LineBotInfo` | -1 when it came: `LineAnswerField("basicId")`, `"displayName"`, `"chatMode"` |
| `LineLoading [seconds][, userId$]` | shows moving dots in a one-to-one chat until the next message, or for 5 to 60 seconds (20) |
| `LineMarkRead [readToken$]` | marks the message of this turn as read |

## Files from users

| | |
|---|---|
| `LineSaveContent file$[, messageId$, preview]` | saves the picture, video, sound or file of this turn; `preview` -1 is the small picture |
| `LineContentReady([messageId$])` | -1 when a long video or sound can be fetched |
| `LineContentType` | the `Content-Type` of the last answer |

## A talk in steps

Every user has a memory of their own, and another one in every group. It lasts as long as the
program runs, for the 10000 talks used last.

| | |
|---|---|
| `LineStep`, `LineSetStep step$` | where the talk with the user of this turn is (`""` at the start) |
| `LineRemember name$, value$`, `LineRecall(name$)` | keeps a value, and gives it |
| `LineForget` | forgets all of it, the step too |

```basic
IF LineStep = "name" THEN
    LineSetStep "": LineReply "Hello, " + LineText + "!"
ELSEIF LineCommand("start") THEN
    LineSetStep "name": LineReply "What is your name?"
END IF
```

## Signatures

| | |
|---|---|
| `LineSignature(body$)` | Base64 of HMAC-SHA256 of `body$` with the channel secret |
| `LineSignatureValid(body$, signature$)` | -1 when it matches (0 when there is no secret) |
| `LineHmacSha256(key$, message$)` | HMAC-SHA256 (RFC 2104) as lower-case hex: webnest's `HmacSha256`; checked against RFC 4231 |

## Record mode

| | |
|---|---|
| `LineRecord` | no request goes to the API from now on; each one is kept and answered. The webhook still works |
| `LineRecorded` | how many requests were kept (the first 512 are kept whole) |
| `LineRecordedMethod(n)`, `LineRecordedUrl(n)`, `LineRecordedHeaders(n)`, `LineRecordedBody(n)` | request n; header lines with `CHR$(10)` between |
| `LineRecordClear` | forgets them |
| `LineFakeReply json$[, status]` | the answer of the next request; status 0 is 200; -1 is no answer |
| `LineFakeText text$[, userId$, groupId$]` | a text message for the loop from a user (`U1`), in a group when one is given |
| `LineFakePostback data$[, picked$, userId$, groupId$]` | a tap on a button; `picked$` is the date or time of a `LineActionDate` |
| `LinePretend` | record mode with a small LINE that remembers rich menus, aliases, reply tokens, retry keys, the webhook URL and a limit of 1000 messages, and gives LINE's errors; it has the users `U1`, `U2` and `U3` |
| `LineFakeEvent json$` | an event for the loop, as in the `events` array of a webhook; one that is not JSON is passed over |

Without a `LineFakeReply` and `LinePretend`, a profile answers `displayName` `Tester`, content answers
`content bytes`, and the rest `{}`.

## Module linebot_admin

What most bots do once or never, often in a program of its own. `'$IMPORT:'linebot_admin'` in place of
`'$IMPORT:'linebot'` brings it, and all of linebot with it.

### Rich menus

```basic
LineRichMenu "main", "Menu", 2500, 843
LineRichGrid 3, 1
LineRichButton LineActionMessage("Order")
LineRichButton LineActionLink("Map", "https://example.com/map")
LineRichButton LineActionMessage("Help")
id$ = LineRichMenuCreate("menu.png")
IF LineOk THEN LineRichMenuDefault id$
```

| | |
|---|---|
| `LineRichMenu name$, barText$[, width, height, open]` | starts one: 800 to 2500 wide (2500), 250 or more high (1686), at least 1.45 times as wide as high; `open` -1 shows it at the start |
| `LineRichGrid columns, rows`, `LineRichButton action$` | parts the picture evenly; the action of the next part (`""` for none) |
| `LineRichArea x, y, w, h, action$` | a part anywhere; up to 20 together |
| `LineRichMenuValid` | -1 when LINE finds it right, without creating it |
| `LineRichMenuCreate([pictureFile$])` | creates it, with a JPEG or PNG picture up to 1 MB, and gives its id. The id with `LineOk` 0: only the picture failed |
| `LineRichMenuPicture id$, file$` | its picture, once |
| `LineRichMenuDefault [id$]`, `LineRichMenuDefaultId` | the one everybody sees; no id is none |
| `LineRichMenuLink id$, userIds$`, `LineRichMenuUnlink userIds$`, `LineRichMenuOf(userId$)` | that of a user or of many |
| `LineRichMenuAlias aliasId$, id$`, `LineRichMenuAliasDelete aliasId$` | a name for `LineActionRichMenu`; an alias that exists moves |
| `LineRichMenuList`, `LineRichMenuDelete id$` | the ids of all, with commas between |

### Narrowcast

| | |
|---|---|
| `LineNarrowcast [text$][, most]` | `POST /v2/bot/message/narrowcast` to the friends the `LineTarget...` lines describe |
| `LineTargetGender gender$` | `"male"`, `"female"` |
| `LineTargetAge from[, below]` | 15, 20, 25 ... 70; 0 is no limit |
| `LineTargetFriendDays from[, below]` | friends for that many days: 7, 30, 90, 180, 365 |
| `LineTargetArea areas$` | area codes with commas between: `"th_01, th_03"` (`th_01` is Bangkok) |
| `LineTargetPhone phones$` | `"ios"`, `"android"` |
| `LineTargetJson filter$` | a demographic filter object as JSON text |
| `LineTargetAudience id$`, `LineTargetExcept id$` | in one of these audiences; not in those |
| `LineNarrowcastStatus([requestId$])` | how the last one goes: `"waiting"`, `"sending"`, `"succeeded"`, `"failed"`; `LineAnswerField("successCount")` |

The `LineTarget...` lines count for the next `LineNarrowcast` only, all together. With a target that is not right, or
with neither a target nor `most`, nothing is sent. LINE needs 50 or
more users to be left: with fewer, `LineOk` is still -1 and `LineNarrowcastStatus` becomes `"failed"`.

### Friends, members and numbers

| | |
|---|---|
| `LineMembers(groupId$)`, `LineFollowers([most])` | ids with commas between, all pages; verified and premium accounts only |
| `LineQuota`, `LineQuotaUsed` | messages the channel may send this month (-1: no limit), and has sent |
| `LineSentCount(kind$, day$)` | how many `"reply"`, `"push"`, `"multicast"` or `"broadcast"` messages went out on a day, `"2026-12-31"` (UTC+9); -1 when not counted yet |
| `LineFollowerCount(day$)` | how many had added the bot by that day; -1 when not counted yet |

### The webhook address

| | |
|---|---|
| `LineWebhookUrl` | the Webhook URL of the channel; `LineAnswerField("active")` |
| `LineSetWebhookUrl url$` | sets it |
| `LineTestWebhook([url$])` | -1 when LINE could send it a test; `LineAnswerField("reason")`. Ask from another program than the bot, which cannot answer the test while it waits |
