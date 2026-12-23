# Reference

Every statement and function of linebot. `[...]` may be left out. Ids (users `U...`, groups
`C...`, rooms `R...`, messages) are text. linebot imports webnest, so the names of webnest
(`Web`, `WebPoll`, `Route`, `Reply`, ...) are in the program too. Names that start with `ln` are
the module's own and may change.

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

## The event of this turn

| | |
|---|---|
| `LineEvent` | `"message"`, `"postback"`, `"follow"`, `"unfollow"`, `"join"`, `"leave"`, `"memberJoined"`, `"memberLeft"`, `"beacon"`, ... |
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
| `LineIsRedelivery` | -1 when LINE sends the event again (`deliveryContext.isRedelivery`) |
| `LineField(path$)` | any field of the event: `LineField("message.latitude")` |
| `LineEventJson` | the whole event, JSON text |

## Messages

Up to 5 messages go out together with the next `LineReply`, `LinePush`, `LineMulticast` or
`LineBroadcast`, and are gone after it; more are dropped, and `LineError` says so (also after the
send, with `LineOk` -1).

| | |
|---|---|
| `LineAddText text$` | `{"type":"text","text":...}` |
| `LineAddSticker packageId$, stickerId$` | `{"type":"sticker",...}` |
| `LineAddImage url$[, previewUrl$]` | `{"type":"image","originalContentUrl":...,"previewImageUrl":...}`; https, JPEG or PNG |
| `LineAddFlex altText$, contents$` | `{"type":"flex","altText":...,"contents":contents$}`: a bubble or carousel as JSON text |
| `LineAddJson message$` | any message object as JSON text; an empty one is ignored |
| `LineQuickReply label$[, text$]` | a quick reply button that sends `text$` (or `label$`) |
| `LineQuickPostback label$, data$[, displayText$]` | a quick reply button that sends a postback |

Quick reply buttons (up to 13; `LineError` says when there were more) go on the last message. When
there is no message, nothing is sent, the buttons are gone, `LineOk` is 0 and `LineError` says why.

JSON given to `LineAddFlex`, `LineAddJson`, `LineCall`, `LineFakeEvent` and `LineFakeReply` may be written with `'` for `"` when it starts with `{'`
or `[{'` (spaces may stand between): `LineAddJson "{'type':'text','text':'It\'s open'}"`. Write `\'` for a `'` inside a value; a `"`
inside one is escaped for you. Text a user typed does not belong in it as it is: a `'` ends the
value. All other text goes out byte for byte.

## Sending

| | |
|---|---|
| `LineReply [text$]` | `POST /v2/bot/message/reply` with the reply token of this turn; `text$` is one more text message. Free; a token works once, within a minute |
| `LinePush to$[, text$]` | `POST /v2/bot/message/push` to a user, group or room |
| `LineMulticast userIds$[, text$]` | `POST /v2/bot/message/multicast`; ids with commas, spaces or line breaks between (up to 500) |
| `LineBroadcast [text$]` | `POST /v2/bot/message/broadcast` to every friend |
| `LineDisplayName(userId$)` | `displayName` of `GET /v2/bot/profile/{userId}` |
| `LineContent(messageId$)` | the bytes of `GET {data base}/v2/bot/message/{id}/content` |
| `LineCall(verb$, route$, json$)` | any route: `LineCall("GET", "/v2/bot/info", "")` |
| `LineOk`, `LineError`, `LineStatus` | -1 when the last request worked; LINE's `message` (and the first of its `details`) when not; the HTTP status (-1: no answer) |

Without a token (`LineToken`) nothing is asked and `LineError` says so; `LinePoll` with a webhook
prints it once and goes on taking events (not in record mode). `LineReply` outside the turn of an
event has no reply token: `LineError` is never `""` after it.

Push, multicast and broadcast count toward the monthly message limit of the channel. Nothing is
sent again by itself after an error.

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
| `LineFakeEvent json$` | an event for the loop, as in the `events` array of a webhook; one that is not JSON is passed over |

Without a `LineFakeReply`, a profile answers `displayName` `Tester`, content answers
`content bytes`, and the rest `{}`.
