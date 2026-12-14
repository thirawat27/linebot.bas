' Sends a message to one user, or to every friend of the bot, from the
' command line: no webhook is needed to push.
'   set LINE_TOKEN=...
'   qb run examples/notify.bas -- U1234567890abcdef "The backup is done."
'   qb run examples/notify.bas -- all "We are open today."
'$IMPORT:'linebot'
'$IMPORT:'sys'
$CONSOLE:ONLY

LineToken Sys_Env("LINE_TOKEN")
IF Sys_Env("LINE_TOKEN") = "" OR Sys_ArgCount < 2 THEN PRINT "notify <userId or all> <text>  (and LINE_TOKEN set)": SYSTEM 1
IF Sys_Arg(1) = "all" THEN
    LineBroadcast Sys_Arg(2)
ELSE
    LinePush Sys_Arg(1), Sys_Arg(2)
END IF
IF LineOk THEN PRINT "Sent." ELSE PRINT "Not sent: "; LineError
