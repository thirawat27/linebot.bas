' A bot that also sends by itself, with the jobs of clockwork: a good morning
' on working days, and reminders the users ask for ("/remind 20 Tea is
' ready"). It runs without a token, on a clock of its own. For a real bot,
' put LineToken, LineSecret and LineWebhook in the place of LinePretend,
' ClockSetTime, ClockAdvance and the LineFake... lines, and _DELAY 0.01 at the
' end of the loop.
'   qbit install clockwork
'   qb run examples/remind.bas
'$IMPORT:'linebot'
'$IMPORT:'clockwork'
$CONSOLE:ONLY

LinePretend
ClockSetTime "2026-12-31 08:00"
LineFakeText "/remind 20 Tea is ready"
LineFakeText "/remind soon", "U2"
LineRetry 3 ' a push nobody waits for is worth a second try

Job "morning", "mon-fri 08:30"
FOR minute = 1 TO 45
    IF LineCheck THEN
        IF LineCommand("remind") THEN
            p = INSTR(LineArgs + " ", " ")
            mins = NumberOf(LEFT$(LineArgs, p - 1), 0, 1, 1440) ' 0 when it is no such number
            what$ = LTRIM$(MID$(LineArgs, p))
            ' a user may have 10 reminders: "U1 1" to "U1 10"
            FOR n = 1 TO 10
                j$ = LineUser + STR$(n)
                IF NOT JobExists(j$) THEN EXIT FOR
            NEXT
            IF mins = 0 OR what$ = "" THEN
                LineReply "Write it like this: /remind 20 Tea is ready"
            ELSEIF n > 10 THEN
                LineReply "You have 10 reminders already."
            ELSEIF JobAdd(j$, "in" + STR$(INT(mins)) + "m", what$) THEN
                JobTag j$, LineTo ' where to send it: the user or the group
                LineReply "I will."
            ELSE
                LineReply "I cannot: " + JobRuleError
            END IF
            PRINT ClockText(ClockNow, "time"); " reply "; LineRecordedBody(LineRecorded)
        END IF
    END IF
    IF ClockPoll THEN
        IF Due("morning") THEN
            LineBroadcast "Good morning! It is " + ClockText(ClockNow, "long") + "."
        ELSE
            LinePush JobTags(DueJob), JobText(DueJob)
            JobRemove DueJob
        END IF
        PRINT ClockText(ClockNow, "time"); " send "; LineOk; LineRecordedBody(LineRecorded)
    END IF
    ClockAdvance 60
NEXT
SYSTEM
