      *================================================================*
      * COPYBOOK : ACCTREC                                             *
      * PURPOSE  : LOAN ACCOUNT MASTER RECORD (VSAM KSDS, LRECL=60)    *
      *================================================================*
       01  ACCT-REC.
           05  ACCT-NO                 PIC X(10).
           05  ACCT-STATUS             PIC X(01).
               88  ACCT-ACTIVE                     VALUE 'A'.
               88  ACCT-CLOSED                     VALUE 'C'.
               88  ACCT-FROZEN                     VALUE 'F'.
           05  ACCT-TYPE               PIC X(02).
               88  ACCT-PERSONAL                   VALUE 'PL'.
               88  ACCT-BUSINESS                   VALUE 'BL'.
           05  ACCT-PRINCIPAL          PIC S9(9)V99 COMP-3.
           05  ACCT-DUE-DATE           PIC 9(08).
           05  ACCT-PENALTY-AMT        PIC S9(7)V99 COMP-3.
           05  ACCT-LAST-CALC-DATE     PIC 9(08).
           05  FILLER                  PIC X(20).
