' HMAC-SHA256 against the test vectors of RFC 4231 (cases 1, 2, 3, 4, 6, 7;
' case 5 is truncated output), and X-Line-Signature values computed apart.
'$IMPORT:'linebot'
$CONSOLE:ONLY
FOR c = 1 TO 6
    READ k$, m$, want$
    k$ = Bytes(k$): m$ = Bytes(m$)
    got$ = LineHmacSha256(k$, m$)
    PRINT "case"; c; LEN(k$); LEN(m$); " "; got$; " "; Verdict(got$ = want$)
NEXT
' RFC 4231 4.2: key 0x0b * 20, "Hi There"
DATA "x0b*20","Hi There","b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"
' 4.3: "Jefe", "what do ya want for nothing?"
DATA "Jefe","what do ya want for nothing?","5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
' 4.4: key 0xaa * 20, data 0xdd * 50
DATA "xaa*20","xdd*50","773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe"
' 4.5: key 0x01 .. 0x19, data 0xcd * 50
DATA "x01-19","xcd*50","82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b"
' 4.7: key 0xaa * 131 (longer than a block), short data
DATA "xaa*131","Test Using Larger Than Block-Size Key - Hash Key First","60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54"
' 4.8: key 0xaa * 131, data longer than a block
DATA "xaa*131","This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm.","9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2"

' signatures as LINE makes them: base64(HMAC-SHA256(channel secret, body))
q$ = CHR$(34)
body$ = "{" + q$ + "destination" + q$ + ":" + q$ + "Uxxx" + q$ + "," + q$ + "events" + q$ + ":[]}"
LineSecret "abcdef0123456789abcdef0123456789"
PRINT LineSignature(body$); " "; Verdict(LineSignature(body$) = "0UwqaCR28MKYvEI2pnRkCG+moxx+gcJ+sA+XAIvg2z4=")
PRINT LineSignatureValid(body$, LineSignature(body$)); LineSignatureValid(body$ + " ", LineSignature(body$)); LineSignatureValid(body$, ""); LineSignatureValid(body$, "x")
LineSecret "ไทย secret"
PRINT LineSignature("สวัสดี"); " "; Verdict(LineSignature("สวัสดี") = "xwHQrTL4A2yqEAYkSZ1DhppWhsKkhnRCmrbVFZ+Biy4=")
LineSecret ""
PRINT "no secret:"; LineSignatureValid(body$, "anything")
SYSTEM

FUNCTION Verdict$ (ok AS LONG)
    IF ok THEN Verdict$ = "ok" ELSE Verdict$ = "WRONG"
END FUNCTION

' "x0b*20" is 20 bytes of 0x0b, "x01-19" the bytes 0x01 to 0x19; other text
' is itself.
FUNCTION Bytes$ (spec AS STRING)
    DIM p AS LONG, r AS STRING, i AS LONG
    IF LEFT$(spec, 1) <> "x" THEN Bytes$ = spec: EXIT FUNCTION
    p = INSTR(spec, "*")
    IF p THEN Bytes$ = STRING$(VAL(MID$(spec, p + 1)), VAL("&H" + MID$(spec, 2, 2))): EXIT FUNCTION
    FOR i = VAL("&H" + MID$(spec, 2, 2)) TO VAL("&H" + MID$(spec, 5, 2))
        r = r + CHR$(i)
    NEXT
    Bytes$ = r
END FUNCTION
