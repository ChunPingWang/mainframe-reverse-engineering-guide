       IDENTIFICATION DIVISION.
       PROGRAM-ID. PENCALC.
       AUTHOR. LEGACY-TEAM.
      *================================================================*
      * PENCALC - DAILY OVERDUE PENALTY CALCULATION (BATCH)            *
      * READS LOAN ACCOUNT MASTER (VSAM KSDS), COMPUTES PENALTY FOR    *
      * ACTIVE ACCOUNTS OVERDUE MORE THAN GRACE PERIOD, REWRITES THE   *
      * MASTER RECORD AND PRODUCES A PENALTY REPORT.                   *
      *----------------------------------------------------------------*
      * 2009-03  INITIAL VERSION                                       *
      * 2014-07  ADD BUSINESS LOAN RATE                                *
      * 2019-11  ADD 20 PCT CAP                                        *
      *================================================================*
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT ACCT-MASTER ASSIGN TO ACCTMAST
               ORGANIZATION IS INDEXED
               ACCESS MODE  IS SEQUENTIAL
               RECORD KEY   IS ACCT-NO
               FILE STATUS  IS WS-ACCT-FS.
           SELECT PEN-REPORT  ASSIGN TO PENRPT
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS  IS WS-RPT-FS.

       DATA DIVISION.
       FILE SECTION.
       FD  ACCT-MASTER.
           COPY ACCTREC.

       FD  PEN-REPORT
           RECORDING MODE IS F.
       01  RPT-LINE                    PIC X(80).

       WORKING-STORAGE SECTION.
       01  WS-FILE-STATUS.
           05  WS-ACCT-FS              PIC X(02).
               88  ACCT-FS-OK                      VALUE '00'.
               88  ACCT-FS-EOF                     VALUE '10'.
           05  WS-RPT-FS               PIC X(02).

       01  WS-FLAGS.
           05  WS-EOF-SW               PIC X(01) VALUE 'N'.
               88  END-OF-FILE                     VALUE 'Y'.

       01  WS-RUN-DATE                 PIC 9(08).
       01  WS-RUN-DATE-INT             PIC S9(09) COMP.
       01  WS-DUE-DATE-INT             PIC S9(09) COMP.
       01  WS-DAYS-OVERDUE             PIC S9(05) COMP.
       01  WS-GRACE-DAYS               PIC S9(03) COMP VALUE 30.
       01  WS-DAILY-RATE               PIC SV9(06) COMP-3.
       01  WS-PENALTY                  PIC S9(7)V99 COMP-3.
       01  WS-PENALTY-CAP              PIC S9(7)V99 COMP-3.

       01  WS-COUNTERS.
           05  WS-READ-CNT             PIC 9(07) COMP-3 VALUE 0.
           05  WS-CALC-CNT             PIC 9(07) COMP-3 VALUE 0.
           05  WS-ERR-CNT              PIC 9(07) COMP-3 VALUE 0.

       01  WS-RPT-DETAIL.
           05  RD-ACCT-NO              PIC X(10).
           05  FILLER                  PIC X(02) VALUE SPACES.
           05  RD-DAYS                 PIC ZZZZ9.
           05  FILLER                  PIC X(02) VALUE SPACES.
           05  RD-PENALTY              PIC Z,ZZZ,ZZ9.99-.
           05  FILLER                  PIC X(02) VALUE SPACES.
           05  RD-REMARK               PIC X(20).
           05  FILLER                  PIC X(26) VALUE SPACES.

       PROCEDURE DIVISION.
       0000-MAIN.
           PERFORM 1000-INIT
           PERFORM 2000-PROCESS UNTIL END-OF-FILE
           PERFORM 9000-TERM
           STOP RUN.

       1000-INIT.
           ACCEPT WS-RUN-DATE FROM DATE YYYYMMDD
           COMPUTE WS-RUN-DATE-INT =
                   FUNCTION INTEGER-OF-DATE(WS-RUN-DATE)
           OPEN I-O ACCT-MASTER
           IF NOT ACCT-FS-OK
              DISPLAY 'PENCALC: OPEN ACCTMAST FAILED, FS=' WS-ACCT-FS
              MOVE 16 TO RETURN-CODE
              STOP RUN
           END-IF
           OPEN OUTPUT PEN-REPORT
           PERFORM 8000-READ-ACCT.

       2000-PROCESS.
           ADD 1 TO WS-READ-CNT
           IF ACCT-ACTIVE
              PERFORM 3000-CHECK-OVERDUE
           END-IF
           PERFORM 8000-READ-ACCT.

       3000-CHECK-OVERDUE.
           COMPUTE WS-DUE-DATE-INT =
                   FUNCTION INTEGER-OF-DATE(ACCT-DUE-DATE)
           COMPUTE WS-DAYS-OVERDUE =
                   WS-RUN-DATE-INT - WS-DUE-DATE-INT
           IF WS-DAYS-OVERDUE > WS-GRACE-DAYS
              PERFORM 3100-SET-RATE
              PERFORM 3200-CALC-PENALTY THRU 3200-EXIT
           END-IF.

       3100-SET-RATE.
           EVALUATE TRUE
              WHEN ACCT-PERSONAL
                 MOVE .000500 TO WS-DAILY-RATE
              WHEN ACCT-BUSINESS
                 MOVE .000300 TO WS-DAILY-RATE
              WHEN OTHER
                 MOVE .000500 TO WS-DAILY-RATE
           END-EVALUATE.

       3200-CALC-PENALTY.
           COMPUTE WS-PENALTY ROUNDED =
                   ACCT-PRINCIPAL * WS-DAILY-RATE * WS-DAYS-OVERDUE
              ON SIZE ERROR
                 MOVE 'SIZE ERROR' TO RD-REMARK
                 PERFORM 7000-WRITE-ERROR
                 GO TO 3200-EXIT
           END-COMPUTE

           COMPUTE WS-PENALTY-CAP = ACCT-PRINCIPAL * 0.20

           IF WS-PENALTY > WS-PENALTY-CAP
              MOVE WS-PENALTY-CAP TO WS-PENALTY
              MOVE 'CAPPED 20 PCT' TO RD-REMARK
           ELSE
              MOVE SPACES TO RD-REMARK
           END-IF

           MOVE WS-PENALTY  TO ACCT-PENALTY-AMT
           MOVE WS-RUN-DATE TO ACCT-LAST-CALC-DATE
           REWRITE ACCT-REC
           IF NOT ACCT-FS-OK
              MOVE 'REWRITE FAILED' TO RD-REMARK
              PERFORM 7000-WRITE-ERROR
              GO TO 3200-EXIT
           END-IF

           MOVE ACCT-NO         TO RD-ACCT-NO
           MOVE WS-DAYS-OVERDUE TO RD-DAYS
           MOVE WS-PENALTY      TO RD-PENALTY
           WRITE RPT-LINE FROM WS-RPT-DETAIL
           ADD 1 TO WS-CALC-CNT.
       3200-EXIT.
           EXIT.

      * 2019-11 COMPOUND PENALTY - PENDING APPROVAL
       4000-CALC-COMPOUND.
           COMPUTE WS-PENALTY ROUNDED =
                   ACCT-PRINCIPAL *
                   ((1 + WS-DAILY-RATE) ** WS-DAYS-OVERDUE - 1).

       7000-WRITE-ERROR.
           MOVE ACCT-NO         TO RD-ACCT-NO
           MOVE WS-DAYS-OVERDUE TO RD-DAYS
           MOVE ZERO            TO RD-PENALTY
           WRITE RPT-LINE FROM WS-RPT-DETAIL
           ADD 1 TO WS-ERR-CNT.

       8000-READ-ACCT.
           READ ACCT-MASTER NEXT RECORD
              AT END SET END-OF-FILE TO TRUE
           END-READ.

       9000-TERM.
           CLOSE ACCT-MASTER
                 PEN-REPORT
           DISPLAY 'PENCALC READ=' WS-READ-CNT
                   ' CALC='        WS-CALC-CNT
                   ' ERR='         WS-ERR-CNT
           IF WS-ERR-CNT > 0
              MOVE 4 TO RETURN-CODE
           ELSE
              MOVE 0 TO RETURN-CODE
           END-IF.
