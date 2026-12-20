       IDENTIFICATION DIVISION.
       PROGRAM-ID. ACCTINQ.
       AUTHOR. LEGACY-TEAM.
      *================================================================*
      * ACCTINQ - LOAN ACCOUNT INQUIRY (CICS ONLINE)                   *
      * TRANID  : ACIQ     MAPSET : ACIQSET     MAP : ACIQMAP          *
      * FILE    : ACCTMAST (SAME VSAM KSDS UPDATED BY BATCH PENCALC)   *
      * STYLE   : PSEUDO-CONVERSATIONAL                                *
      *----------------------------------------------------------------*
      * 2010-05  INITIAL VERSION                                       *
      * 2016-02  MASK AMOUNTS FOR FROZEN ACCOUNTS (AUDIT REQUEST)      *
      * 2018-09  END SESSION AFTER 3 CONSECUTIVE NOT-FOUND INQUIRIES   *
      *================================================================*
       ENVIRONMENT DIVISION.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-RESP                     PIC S9(08) COMP.
       01  WS-MSG                      PIC X(60) VALUE SPACES.
       01  WS-MAX-NOTFND               PIC 9(01) VALUE 3.
       01  WS-TOTAL-DUE                PIC S9(9)V99 COMP-3.
       01  WS-AMT-ED                   PIC ZZZ,ZZZ,ZZ9.99-.

       01  WS-DATE-IN                  PIC X(08).
       01  WS-DATE-IN-R REDEFINES WS-DATE-IN.
           05  WS-DI-YYYY              PIC X(04).
           05  WS-DI-MM                PIC X(02).
           05  WS-DI-DD                PIC X(02).
       01  WS-DATE-OUT.
           05  WS-DO-YYYY              PIC X(04).
           05  FILLER                  PIC X(01) VALUE '-'.
           05  WS-DO-MM                PIC X(02).
           05  FILLER                  PIC X(01) VALUE '-'.
           05  WS-DO-DD                PIC X(02).

       01  WS-BYE-MSG                  PIC X(30)
                                       VALUE 'ACIQ SESSION ENDED'.
       01  WS-LOCK-MSG                 PIC X(50)
               VALUE 'TOO MANY FAILED INQUIRIES - SESSION ENDED'.

       01  WS-AUDIT-REC.
           05  AU-EVENT                PIC X(12) VALUE 'NOTFND-LIMIT'.
           05  AU-TERM                 PIC X(04).
           05  AU-ACCT-NO              PIC X(10).

       01  WS-COMMAREA.
           05  CA-LAST-ACCT-NO         PIC X(10).
           05  CA-NOTFND-CNT           PIC 9(01).
           05  FILLER                  PIC X(09).

           COPY ACCTREC.
           COPY ACIQSET.
           COPY DFHAID.
           COPY DFHBMSCA.

       LINKAGE SECTION.
       01  DFHCOMMAREA                 PIC X(20).

       PROCEDURE DIVISION.
       0000-MAIN.
           IF EIBCALEN > 0
              MOVE DFHCOMMAREA TO WS-COMMAREA
           END-IF

           EVALUATE TRUE
              WHEN EIBCALEN = 0
                 PERFORM 1000-FIRST-TIME
              WHEN EIBAID = DFHPF3
                 PERFORM 9000-EXIT
              WHEN EIBAID = DFHPF5
                 PERFORM 2500-REFRESH
              WHEN EIBAID = DFHENTER
                 PERFORM 2000-INQUIRE
              WHEN OTHER
                 MOVE 'INVALID KEY - USE ENTER, PF3 OR PF5' TO WS-MSG
                 PERFORM 8100-SEND-DATAONLY
           END-EVALUATE

           EXEC CICS RETURN
                TRANSID('ACIQ')
                COMMAREA(WS-COMMAREA)
                LENGTH(LENGTH OF WS-COMMAREA)
           END-EXEC.

       1000-FIRST-TIME.
           INITIALIZE WS-COMMAREA
           MOVE LOW-VALUES TO ACIQMAPO
           MOVE 'ENTER ACCOUNT NO AND PRESS ENTER' TO WS-MSG
           PERFORM 8000-SEND-MAP.

       2000-INQUIRE.
           EXEC CICS RECEIVE MAP('ACIQMAP') MAPSET('ACIQSET')
                INTO(ACIQMAPI)
                RESP(WS-RESP)
           END-EXEC
           EVALUATE TRUE
              WHEN WS-RESP = DFHRESP(MAPFAIL)
                 MOVE 'PLEASE ENTER ACCOUNT NO' TO WS-MSG
                 PERFORM 8100-SEND-DATAONLY
              WHEN ACCTNOI NOT NUMERIC
                 MOVE 'ACCOUNT NO MUST BE NUMERIC' TO WS-MSG
                 PERFORM 8100-SEND-DATAONLY
              WHEN OTHER
                 MOVE ACCTNOI TO ACCT-NO
                 PERFORM 3000-READ-ACCOUNT
           END-EVALUATE.

       2500-REFRESH.
           IF CA-LAST-ACCT-NO = SPACES
              MOVE 'NO PREVIOUS INQUIRY TO REFRESH' TO WS-MSG
              PERFORM 8100-SEND-DATAONLY
           ELSE
              MOVE CA-LAST-ACCT-NO TO ACCT-NO
              PERFORM 3000-READ-ACCOUNT
           END-IF.

       3000-READ-ACCOUNT.
           EXEC CICS READ FILE('ACCTMAST')
                INTO(ACCT-REC)
                RIDFLD(ACCT-NO)
                RESP(WS-RESP)
           END-EXEC
           EVALUATE WS-RESP
              WHEN DFHRESP(NORMAL)
                 MOVE ZERO    TO CA-NOTFND-CNT
                 MOVE ACCT-NO TO CA-LAST-ACCT-NO
                 PERFORM 4000-FORMAT-SCREEN
                 PERFORM 8000-SEND-MAP
              WHEN DFHRESP(NOTFND)
                 ADD 1 TO CA-NOTFND-CNT
                 IF CA-NOTFND-CNT >= WS-MAX-NOTFND
                    PERFORM 9100-FORCE-EXIT
                 ELSE
                    MOVE 'ACCOUNT NOT FOUND' TO WS-MSG
                    PERFORM 8100-SEND-DATAONLY
                 END-IF
              WHEN DFHRESP(NOTOPEN)
              WHEN DFHRESP(DISABLED)
                 MOVE 'SYSTEM UNAVAILABLE - BATCH IN PROGRESS'
                   TO WS-MSG
                 PERFORM 8100-SEND-DATAONLY
              WHEN OTHER
                 EXEC CICS ABEND ABCODE('AIQ1') END-EXEC
           END-EVALUATE.

       4000-FORMAT-SCREEN.
           MOVE LOW-VALUES TO ACIQMAPO
           MOVE ACCT-NO    TO ACCTNOO
           EVALUATE TRUE
              WHEN ACCT-ACTIVE   MOVE 'ACTIVE'   TO STATUSO
              WHEN ACCT-CLOSED   MOVE 'CLOSED'   TO STATUSO
              WHEN ACCT-FROZEN   MOVE 'FROZEN'   TO STATUSO
              WHEN OTHER         MOVE 'UNKNOWN'  TO STATUSO
           END-EVALUATE
           EVALUATE TRUE
              WHEN ACCT-PERSONAL MOVE 'PERSONAL' TO ACTYPEO
              WHEN ACCT-BUSINESS MOVE 'BUSINESS' TO ACTYPEO
              WHEN OTHER         MOVE ACCT-TYPE  TO ACTYPEO
           END-EVALUATE

           MOVE ACCT-DUE-DATE TO WS-DATE-IN
           PERFORM 4100-FORMAT-DATE
           MOVE WS-DATE-OUT   TO DUEDTO
           MOVE ACCT-LAST-CALC-DATE TO WS-DATE-IN
           PERFORM 4100-FORMAT-DATE
           MOVE WS-DATE-OUT   TO PENDTO

           IF ACCT-FROZEN
              MOVE ALL '*' TO PRINCO PENAMTO TOTDUEO
              MOVE 'ACCOUNT FROZEN - CONTACT BRANCH' TO WS-MSG
           ELSE
              COMPUTE WS-TOTAL-DUE =
                      ACCT-PRINCIPAL + ACCT-PENALTY-AMT
              MOVE ACCT-PRINCIPAL   TO WS-AMT-ED
              MOVE WS-AMT-ED        TO PRINCO
              MOVE ACCT-PENALTY-AMT TO WS-AMT-ED
              MOVE WS-AMT-ED        TO PENAMTO
              MOVE WS-TOTAL-DUE     TO WS-AMT-ED
              MOVE WS-AMT-ED        TO TOTDUEO
              MOVE SPACES           TO WS-MSG
           END-IF.

       4100-FORMAT-DATE.
           MOVE WS-DI-YYYY TO WS-DO-YYYY
           MOVE WS-DI-MM   TO WS-DO-MM
           MOVE WS-DI-DD   TO WS-DO-DD.

       8000-SEND-MAP.
           MOVE WS-MSG TO MSGO
           MOVE -1     TO ACCTNOL
           EXEC CICS SEND MAP('ACIQMAP') MAPSET('ACIQSET')
                FROM(ACIQMAPO)
                ERASE CURSOR
           END-EXEC.

       8100-SEND-DATAONLY.
           MOVE LOW-VALUES TO ACIQMAPO
           MOVE WS-MSG     TO MSGO
           MOVE -1         TO ACCTNOL
           EXEC CICS SEND MAP('ACIQMAP') MAPSET('ACIQSET')
                FROM(ACIQMAPO)
                DATAONLY CURSOR
           END-EXEC.

       9000-EXIT.
           EXEC CICS SEND TEXT FROM(WS-BYE-MSG)
                ERASE FREEKB
           END-EXEC
           EXEC CICS RETURN END-EXEC.

       9100-FORCE-EXIT.
           MOVE EIBTRMID TO AU-TERM
           MOVE ACCT-NO  TO AU-ACCT-NO
           EXEC CICS WRITEQ TD QUEUE('AUDT')
                FROM(WS-AUDIT-REC)
                LENGTH(LENGTH OF WS-AUDIT-REC)
           END-EXEC
           EXEC CICS SEND TEXT FROM(WS-LOCK-MSG)
                ERASE FREEKB
           END-EXEC
           EXEC CICS RETURN END-EXEC.
