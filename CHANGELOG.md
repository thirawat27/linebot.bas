# Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the package follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0]

### Added

- Messages: `LineAddVideo`, `LineAddAudio`, `LineAddLocation`; buttons and carousels (`LineAddButtons`, `LineAddConfirm`, `LineAddCarousel`, `LineAddPictures` with `LineColumn`, `LineButton`, `LineTap`, `LinePicture`); pictures with parts to tap (`LineAddImagemap`, `LineMap...`).
- Flex messages line by line: `LineFlex` and the `LineFlex...` statements, and the ready layouts `LineReceipt`, `LineCard` and `LineMenu`.
- Actions for all kinds of buttons: `LineActionMessage`, `LineActionPostback`, `LineActionLink`, `LineActionDate`, `LineActionCopy`, `LineActionCamera`, `LineActionPhotos`, `LineActionLocation`, `LineActionRichMenu`, and `LineQuickAction` for quick replies.
- For the next message or send only: `LineQuote`, `LineMention`, `LineEmoji`, `LineSender`, `LineSilent`. `LineMessagesValid` asks LINE whether the messages made are right.
- Safe repeats: `LineRetry`, `LineRetryKey`, `LineNewRetryKey`.
- More of the event: `LineMemberIds`, `LineMentioned`, `LinePostbackDate`, `LineUnsentId`, `LineTrackingId`, `LineLatitude`, `LineLongitude`, `LineFileName`, `LineEventId`.
- Talks in steps: `LineStep`, `LineSetStep`, `LineRemember`, `LineRecall`, `LineForget`.
- People and groups: `LineProfile`, `LineGroupName`, `LineMemberCount`, `LineLeave`, `LineBotInfo`, `LineLoading`, `LineMarkRead`; `LineDisplayName` takes a group.
- Files from users: `LineSaveContent`, `LineContentReady`, `LineContentType`.
- `LineAnswer`, `LineAnswerField`, `LineRequestId` and `LineMulticastSent` tell more of the last request.
- Module `linebot_admin`: rich menus, messages to a part of the friends (`LineNarrowcast`), numbers (`LineQuota`, `LineSentCount`, `LineFollowerCount`), lists of members and friends, and the webhook address LINE has.
- Record mode: `LineFakeText`, `LineFakePostback`, and `LinePretend`, a small LINE that remembers and gives LINE's errors.
- Examples `shop` and `remind`.

### Changed

- `LineMulticast` sends to more than 500 users in parts of 500. It made one request, which LINE refused.
- The events of a webhook are read once, not twice. Tests of the text (`LineCommand`, `LineText`) read the event once in a turn.
- A bot that nobody writes to sleeps longer: after 10 quiet seconds the next webhook can wait up to 0.01 s.

### Fixed

- JSON handles are `LONG`, for the versions of QBNex after 2.7.0, which have room for 16,777,215 values: with more than 32,767 of them an `INTEGER` named the wrong one.
- `LineContent` gave the answer of LINE as if it were the file while a long video or sound was not ready yet. Now `LineOk` is 0 and `LineError` says so.
- Ids given to `LineDisplayName` and `LineContent` are encoded for the URL.
- After `Json_FreeAll` in the loop, the next turn could free a JSON value of the program.

### Upgrading

- Programs written for 0.1 need no change, unless they have a SUB, FUNCTION or variable with one of the new names above, or with a new name of webnest 1.0 (see its changelog), which linebot brings with it. Rename yours then.

## [0.1.1] - 2026-12-23

### Added

- JSON given to `LineAddFlex`, `LineAddJson`, `LineCall`, `LineFakeEvent` and `LineFakeReply` may be written with `'` for `"`.

### Changed

- `LineError` says when messages or quick reply buttons were dropped, when there is no token, and when `LineReply` has no event to answer.

### Fixed

- The queue of events is no longer limited: a webhook with many events lost some of them.
- A fake event that is not JSON is passed over. It ended the loop, with other events still waiting.
- `LineWebhook` or `LineFakeEvent` after `LineStop` starts the loop again.

## [0.1.0] - 2026-12-14

First release: a signed webhook on webnest, events in a loop, replies, push, multicast and broadcast of texts, stickers, pictures and Flex messages, quick replies, and record mode.
