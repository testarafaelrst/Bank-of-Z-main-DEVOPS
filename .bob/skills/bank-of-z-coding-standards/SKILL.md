---
name: bank-of-z-coding-standards
description: 'Enforces Bank of Z coding standards for COBOL (CICS, IMS, Batch), PL/I, and JCL. Discovered by automated codebase analysis of 19 representative files. Use when: "review code", "check standards", "generate code", "refactor code", "new COBOL program", "new JCL", "new PL/I", "does this follow our standards", "create a program", "write a program".'
metadata:
  author: Discovered by Bob Z Coding Standards Builder
  version: 1.1.0
  enforcement-level: advisory
  target-languages: COBOL, JCL, PL/I, HLASM
  discovery-date: 2026-12-03
  files-analyzed: 19
  confidence-threshold: 80%
---

# Bank of Z — Coding Standards (Advisory)

These standards were extracted from the actual Bank of Z codebase. They provide advisory guidelines and recommended patterns whenever generating, reviewing, or modifying COBOL, PL/I, JCL, or HLASM code in this repository.

---

## COBOL Standards

### Program Header (Recommended — 100% adoption)

Every COBOL program begins with a copyright block of asterisks **before** the IDENTIFICATION DIVISION:

```cobol
      ******************************************************************
      *                                                                *
      *  Copyright IBM Corp. 2023                                      *
      *                                                                *
      ******************************************************************
      ******************************************************************
      * <One-paragraph description of the program purpose>
      ******************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. PROGNAME.
       AUTHOR. IBM Bank-of-Z.
```

- Description block: one block of `*` lines with free-text explaining the purpose.
- `SOURCE-COMPUTER. IBM-Z.` and `OBJECT-COMPUTER. IBM-Z.` in CONFIGURATION SECTION (use `IBM-Z`, not legacy `IBM-370`).
- `AUTHOR.` clause: use `IBM Bank-of-Z.`.

### CICS Program Compiler Directives

New CICS programs use only `CBL CICS(...)` on line 1 — avoid legacy `PROCESS CICS,NODYNAM,...` unless maintaining existing source:

```cobol
       CBL CICS('SP,EDF')
```

If the program also uses DB2:
```cobol
       CBL CICS('SP,EDF')
       CBL SQL
```

If the program uses both CICS and IMS DL/I:
```cobol
       CBL CICS('SP,EDF,DLI')
```

IMS-only batch programs use:
```cobol
       CBL LIST,MAP,XREF,FLAG(I)
```

Batch COBOL programs (no subsystem) have **no** CBL directive on line 1.

### WORKING-STORAGE vs LOCAL-STORAGE

For CICS programs with re-entrant requirements:

- **WORKING-STORAGE**: shared/static data only — `WS-CICS-WORK-AREA`, `WS-ABEND-PGM`, `ABNDINFO-REC`, copybooks for DB2 host variable structures, `SORTCODE` copybook.
- **LOCAL-STORAGE**: all instance-level variables (keys, flags, work areas, counters) for re-entrant safety.

For IMS and batch COBOL: use WORKING-STORAGE.

### Naming Conventions

| Prefix | Usage | Example |
|--------|-------|---------|
| `WS-` | General working storage variables | `WS-CICS-RESP`, `WS-EOF-SW` |
| `HV-` | DB2 host variables (COBOL) | `HV-CUSTOMER-NUMBER`, `HV-ACCOUNT-SORTCODE` |
| `NI-` | DB2 null indicators | `NI-TITLE`, `NI-DOB` |
| `COMM-` | CICS communication area fields | `COMM-CUSTNO`, `COMM-ACCTYPE` |
| `NCS-` | Named Counter Service structures | `NCS-ACC-NO-NAME`, `NCS-ACC-NO-VALUE` |
| `ABND-` | Abend info record fields | `ABND-RESPCODE`, `ABND-PROGRAM` |
| `HV_` | DB2 host variables (PL/I) | `HV_CUST_NUMBER`, `HV_ACCT_SORTCODE` |
| No prefix | IMS segment areas, SSAs, PCB structures | `CUSTOMER-SEG`, `CUSTOMER-SSA1` |

- Paragraph/section names: `VERB-NOUN` format or hierarchical prefix (`A010`, `PMM010`), all uppercase, hyphenated.
- 88-level condition names: all uppercase, hyphenated, named for the true state (`SEC-OK`, `VALID-DATA`, `WS-EOF`).

### 88-Level Boolean Pattern

Use 88-levels for boolean flags and switches. Group under named 01-level:

```cobol
       01 SWITCHES.
           03 VALID-DATA-SW        PIC X VALUE 'Y'.
              88 VALID-DATA             VALUE 'Y'.

       01 FLAGS.
           03 SEND-FLAG            PIC X.
              88 SEND-ERASE             VALUE '1'.
              88 SEND-DATAONLY          VALUE '2'.
              88 SEND-DATAONLY-ALARM    VALUE '3'.
```

### CICS RESP Handling

Always declare in WORKING-STORAGE (CICS programs):
```cobol
       01 WS-CICS-WORK-AREA.
           03 WS-CICS-RESP         PIC S9(8) COMP VALUE 0.
           03 WS-CICS-RESP2        PIC S9(8) COMP VALUE 0.
```

Every EXEC CICS command that can fail must specify `RESP` and `RESP2`, checked immediately after:
```cobol
           EXEC CICS LINK PROGRAM('BNKSECCK')
                COMMAREA(BNKSEC-COMMAREA)
                LENGTH(LENGTH OF BNKSEC-COMMAREA)
                RESP(WS-CICS-RESP)
                RESP2(WS-CICS-RESP2)
           END-EXEC.

           IF WS-CICS-RESP NOT = DFHRESP(NORMAL)
              ...error handling...
           END-IF.
```

When handling a CICS error that leads to ABEND, populate `ABNDINFO-REC` fully before linking to `ABNDPROC`:
```cobol
               INITIALIZE ABNDINFO-REC
               MOVE EIBRESP    TO ABND-RESPCODE
               MOVE EIBRESP2   TO ABND-RESP2CODE
               EXEC CICS ASSIGN APPLID(ABND-APPLID) END-EXEC
               MOVE EIBTASKN   TO ABND-TASKNO-KEY
               MOVE EIBTRNID   TO ABND-TRANID
               PERFORM POPULATE-TIME-DATE
               MOVE WS-ORIG-DATE TO ABND-DATE
               EXEC CICS LINK PROGRAM(WS-ABEND-PGM)
                      COMMAREA(ABNDINFO-REC)
               END-EXEC
               EXEC CICS ABEND ABCODE('HBNK') NODUMP END-EXEC
```

### CICS Security Check Pattern

```cobol
       01 BNKSEC-COMMAREA.
           COPY BNKSEC.
       01 WS-SEC-SW                PIC X VALUE 'N'.
           88 SEC-OK                   VALUE 'Y'.
           88 SEC-NOT-OK               VALUE 'N'.
```

In PREMIERE section, verify security before proceeding:
```cobol
           PERFORM SECURITY-CHECK.
           IF SEC-NOT-OK
              PERFORM GET-ME-OUT-OF-HERE
           END-IF.
```

### CICS Exit Pattern

All CICS programs exit via a dedicated section:
```cobol
       GET-ME-OUT-OF-HERE SECTION.
       GMOFH010.
           EXEC CICS RETURN
           END-EXEC.

       GMOFH999.
           EXIT.
```

The last paragraph of every section is always `XYZ999.` with `EXIT.` — no code after EXIT.

### DB2 Host Variable Naming

Host variables grouped under a named 01-level, prefixed with the table abbreviation:
```cobol
       01 HOST-CUSTOMER-ROW.
           03 HV-CUSTOMER-EYECATCHER    PIC X(4).
           03 HV-CUSTOMER-SORTCODE      PIC X(6).
           03 HV-CUSTOMER-NUMBER        PIC X(10).
```

Every table row structure has an `EYE-CATCHER` field as first element (`PIC X(4)`) — used for memory verification.

### IMS COBOL Conventions

1. DL/I function codes declared as 77-level constants (`GU`, `GHU`, `GN`, `ISRT`, `REPL`, `GE`, `GB`).
2. Error status area declared with `BAD-STATUS`.
3. PCBs declared in LINKAGE SECTION as POINTER, then mapped via ENTRY or SET ADDRESS.
4. Check `TPSTAT = '  '` / `DBSTAT = '  '` for success, `GE`/`GB` for end-of-data.

### Batch COBOL — Return Codes

Document all return codes in the header comment block:
```cobol
*  Return codes:
*    0  = Successful execution
*    4  = Warning / Empty dataset
*    8  = I/O error
*   12  = DB2 error (negative SQLCODE)
```

---

## JCL Standards

### Job Card

```jcl
//JOBNAME  JOB 'Description',NOTIFY=&SYSUID,CLASS=A,
//          MSGCLASS=H,MSGLEVEL=(1,1),REGION=4M
```

### HLQ Parametrization

Parametrize the HLQ on the first non-comment line after the job card:
```jcl
//    SET HLQ='RAFAELT'                       *TSO USER ID
```

Never hardcode HLQs directly in DD statements — use `&HLQ..DATASET`.

### JCL Header Comment Block

```jcl
//*=============================================================
//* JOB:  PROGNAME
//* DESC: Brief description
//* PROG: PROGNAME
//* SAIDA: HLQ.OUTPUT.DATASET
//*        RECFM=FB  LRECL=nnn
//*
//* CODIGOS DE RETORNO:
//*   RC= 0  Success
//*   RC= 4  Warning
//*   RC=12  Error
//*=============================================================
```

---

## PL/I Standards

### Program Header & Naming

```pli
  /*------------------------------------------------------------*
   * Licensed Materials - Property of IBM
   *
   * (c) Copyright IBM Corp. 2026.
   *------------------------------------------------------------*/

  PROGNAME: PROCEDURE OPTIONS(MAIN);
```

- Host variables: `HV_` prefix with underscore in `DCL 1 HV_<TABLE>` structures.
- Null indicators: `HV_<TABLE>_NULL_IND` group with `FIXED BIN(15)` members.
- Use `ON ENDFILE(<file>)` and `ON ERROR` conditions for structured error management.

---

## HLASM Standards (IMS DBD / PSB)

### DBD Definitions
- Use continuation character `C` in column 72.
- Define `SEGM` hierarchy followed by `FIELD NAME=(name,SEQ,U)` with sequence and `DATATYPE`.

### PSB Definitions
- Define `PCB TYPE=DB` with `PROCOPT`, `KEYLEN`, and `SENSEG` statements.
- End with `PSBGEN PSBNAME=...,LANG=COBOL` followed by `END`.
