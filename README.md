# linebot

LINE bots for [QBNex](https://github.com/thirawat27/QBNex), as plain BASIC statements: a webhook
that checks every request's signature, events in a loop, and replies, pushes, multicasts and
broadcasts of text, stickers, images, Flex messages and quick replies. Written entirely in QBNex
BASIC on the LINE Messaging API and [webnest](https://github.com/thirawat27/webnest): no native
library, the same on Windows, Linux and macOS.

[ภาษาไทย](README.th.md)

```basic
'$IMPORT:'linebot'
'$IMPORT:'sys'
$CONSOLE:ONLY

LineToken Sys_Env("LINE_TOKEN")             ' channel access token
LineSecret Sys_Env("LINE_SECRET")           ' channel secret
LineWebhook 8080                            ' POST /callback

DO WHILE LinePoll
    IF LineEvent = "follow" THEN LineReply "Thanks for adding me!"
    IF LineCommand("menu") THEN
        LineQuickReply "Coffee": LineQuickReply "Tea"
        LineReply "What would you like?"
    ELSEIF LineText <> "" THEN
        LineReply LineText
    END IF
LOOP
```

LINE sends every event of the bot (a message, a sticker, a tap on a button, a new friend) to its
webhook. `LineWebhook` starts a webnest server for it, `LinePoll` waits for the next event and the
loop runs once for every event. There are no callbacks, no threads and nothing else to set up.

Every request to the webhook is checked before it is read: its `X-Line-Signature` must be the
HMAC-SHA256 of the body with the channel secret, so nobody else can make the bot believe a
message came. A request that fails is answered `401` and counted by `LineRefused`.

## Install

```sh
qbit install linebot            # from the registry, with webnest
qbit install ./linebot          # or from a copy of this repository (install webnest first)
```

## A channel

In the [LINE Developers console](https://developers.line.biz/console/), make a Messaging API
channel. Copy the channel secret (Basic settings) and issue a channel access token (Messaging
API); keep both in environment variables, never in the source. LINE only calls `https://`
addresses: run the bot behind a reverse proxy with a certificate, or a tunnel, and set the Webhook
URL to `https://your-host/callback`, turn Use webhook on, and press Verify (an empty list of
events with a right signature: the bot answers 200). Turn off the auto-reply messages of the
official account if the bot answers instead.

## Showcase

What [`offline`](examples/offline.bas) prints. It needs no token: record mode makes up the messages and shows
what the bot would send.

```text
> /menu
> I'd like tea

What the bot sent:
POST reply {"replyToken":"r1","messages":[{"type":"text","text":"What would you like?","quickReply":{"items":[{"type":"action","action":{"type":"message","label":"Coffee","text":"I'd like coffee"}},{"type":"action","action":{"type":"message","label":"Tea","text":"I'd like tea"}}]}}]}
POST reply {"replyToken":"r2","messages":[{"type":"text","text":"You said: I'd like tea"}]}
```

## Examples

| | |
|---|---|
| [echo](examples/echo.bas) | says back text, answers a sticker with a sticker, `/menu` with a Flex card and quick replies |
| [notify](examples/notify.bas) | pushes a message to one user, or broadcasts it, from the command line (no webhook) |
| [offline](examples/offline.bas) | a bot without a token: record mode shows what it would send |

## The loop

| | |
|---|---|
| `DO WHILE LinePoll` ... `LOOP` | one turn for every event; ends after `LineStop` |
| `LineCheck` | -1 when an event is there now, else 0 at once: for a loop that does other things too |
| `LineStop` | ends the loop and closes the server |

## The event

`LineEvent`, `LineMessageType`, `LineText`, `LineMessageId`, `LinePackageId`, `LineStickerId`,
`LineUser`, `LineGroup`, `LineTo` (the group, else the user: where to push an answer),
`LineReplyToken`, `LinePostback(data$)`, `LinePostbackData`, `LineCommand(name$)`
(`/menu`), `LineCommandName`, `LineArgs`, `LineIsRedelivery`, and `LineField(path$)` for any
other field (`LineField("message.address")`).

## Sending

Messages are made first, up to 5, and go out together:

```basic
LineAddSticker "446", "1988"
LineAddImage "https://example.com/photo.jpg"
LineAddFlex "Your order", bubbleJson$          ' a bubble or carousel from the Flex Message Simulator
LineQuickReply "Yes"                           ' quick reply buttons, on the last message
LineQuickPostback "Cancel", "action=cancel", "No thanks"
LineReply "Here you are"                       ' text$ is one more text message
```

| | |
|---|---|
| `LineReply [text$]` | answers the event of this turn (free; the token works once, within a minute) |
| `LinePush to$[, text$]` | to a user, group or room at any time |
| `LineMulticast "U1,U2,U3"[, text$]` | to many users |
| `LineBroadcast [text$]` | to every friend of the bot |
| `LineDisplayName(userId$)`, `LineContent(messageId$)` | a user's name; the bytes of a photo or file they sent |

Push, multicast and broadcast count toward the monthly message limit of the channel.
`LineCall(verb$, route$, json$)` calls any other route; `LineOk`, `LineError` and `LineStatus`
tell how the last request went.

## Tests and demos: record mode

```basic
LineRecord                                      ' no request goes to the API
LineFakeEvent eventJson$                        ' an event for the loop, without LINE
DO WHILE LinePoll
    IF LineText = "hi" THEN LineReply "Hello!"
LOOP
PRINT LineRecordedUrl(1); " "; LineRecordedBody(1)
' https://api.line.me/v2/bot/message/reply {"replyToken":"...","messages":[{"type":"text","text":"Hello!"}]}
```

The webhook still works in record mode: this package's tests send signed (and badly signed)
requests to it over TCP in the same program, and also run the bot over real HTTP against a fake
Messaging API on `127.0.0.1` (`LineApiBase`). `LineHmacSha256` is checked against the test
vectors of RFC 4231.

[docs/reference.md](docs/reference.md) has every statement and function.

## License

MIT
