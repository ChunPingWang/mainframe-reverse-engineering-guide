//PENCALCJ JOB (ACCT),'DAILY PENALTY',CLASS=A,MSGCLASS=X,
//         NOTIFY=&SYSUID
//*--------------------------------------------------------------*
//* DAILY OVERDUE PENALTY CALCULATION                            *
//* SCHEDULED: EVERY BUSINESS DAY 23:30 (AFTER EOD POSTING)      *
//*--------------------------------------------------------------*
//* STEP010 : BACKUP ACCOUNT MASTER (RESTART POINT)              *
//*--------------------------------------------------------------*
//STEP010  EXEC PGM=IDCAMS
//SYSPRINT DD SYSOUT=*
//INDD     DD DSN=PROD.ACCT.MASTER,DISP=SHR
//OUTDD    DD DSN=PROD.ACCT.MASTER.BKUP(+1),
//            DISP=(NEW,CATLG,DELETE),
//            SPACE=(CYL,(50,10),RLSE),
//            DCB=(RECFM=FB,LRECL=60,BLKSIZE=0)
//SYSIN    DD *
  REPRO INFILE(INDD) OUTFILE(OUTDD)
/*
//*--------------------------------------------------------------*
//* STEP020 : CALCULATE PENALTY (RUN ONLY IF BACKUP RC=0)        *
//*--------------------------------------------------------------*
//STEP020  EXEC PGM=PENCALC,COND=(0,NE,STEP010)
//STEPLIB  DD DSN=PROD.LOADLIB,DISP=SHR
//ACCTMAST DD DSN=PROD.ACCT.MASTER,DISP=OLD
//PENRPT   DD DSN=&&PENRPT,DISP=(NEW,PASS),
//            SPACE=(TRK,(10,5)),
//            DCB=(RECFM=FB,LRECL=80,BLKSIZE=0)
//SYSOUT   DD SYSOUT=*
//*--------------------------------------------------------------*
//* STEP030 : SORT REPORT - EXCEPTIONS FIRST (SKIP IF RC > 4)    *
//*--------------------------------------------------------------*
//STEP030  EXEC PGM=SORT,COND=(4,LT,STEP020)
//SYSOUT   DD SYSOUT=*
//SORTIN   DD DSN=&&PENRPT,DISP=(OLD,DELETE)
//SORTOUT  DD DSN=PROD.PENALTY.RPT(+1),
//            DISP=(NEW,CATLG,DELETE),
//            SPACE=(TRK,(10,5)),
//            DCB=(RECFM=FB,LRECL=80,BLKSIZE=0)
//SYSIN    DD *
  SORT FIELDS=(35,20,CH,D,1,10,CH,A)
/*
