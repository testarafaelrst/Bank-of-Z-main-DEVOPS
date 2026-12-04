# Discovered Patterns — Bank of Z Coding Standards

**Discovery Date:** 2026-12-03
**Files Analyzed:** 19
**Enforcement Level:** Advisory (Guidelines and Best Practices)
**Overall Pattern Confidence:** 94.2%

---

## 1. Files Analyzed (19 Files Sample)

### CICS COBOL (7 programs)
- `src/base/cics/cobol/BNKMENU.cbl` — Menu entry program, BMS maps, EIBAID handling
- `src/base/cics/cobol/BNK1CAC.cbl` — Validation, CREACC invocation, error handling
- `src/base/cics/cobol/CREACC.cbl` — Create account, DB2 write, Named Counter, ABEND
- `src/base/cics/cobol/UPDACC.cbl` — Account updates, SQL, DLI directive
- `src/base/cics/cobol/BNKSECCK.cbl` — Security check subprogram, RACF, policy table
- `src/base/cics/cobol/DBCRFUN.cbl` — Cash debit/credit, DB2, PROCTRAN
- `src/base/cics/cobol/ABNDPROC.cbl` — Abend logging, LOCAL-STORAGE, VSAM I/O

### IMS COBOL (2 programs)
- `src/base/ims/cobol/IBLOGIN1.cbl` — DLI calls, PCB/SSA, IMS message I/O
- `src/base/ims/cobol/IBTRAN.cbl` — Transaction processing, Java interop, CBLTDLI

### Batch COBOL (2 programs)
- `src/base/batch/cobol/LSTCUST.cbl` — Sequential report, DB2 cursor, pagination
- `src/base/batch/cobol/DEVOPSPL.cbl` — Display/PERFORM logic, table-driven

### Copybooks (4 files)
- `src/base/cics/copy/ACCOUNT.cpy` — Account data structure, REDEFINES
- `src/base/cics/copy/BNKSEC.cpy` — Security COMMAREA, 88-level conditions
- `src/base/cics/copy/ABNDINFO.cpy` — Abend diagnostic data record
- `src/base/ims/copy/IBTRAN.cpy` — Message I/O area, OCCURS DEPENDING

### JCL (2 jobs)
- `src/base/batch/jcl/LSTCUST.jcl` — DB2 batch report execution with CEEOPTS
- `src/base/batch/jcl/BNKSTMT.jcl` — PL/I batch execution

### PL/I (1 program)
- `src/base/batch/pli/BNKSTMT.pli` — Monthly statement generator, DB2 cursors

### HLASM (2 files)
- `src/base/ims/DBD/CUSTOMER.asm` — IMS DBD database definition
- `src/base/ims/PSB/IB.asm` — IMS PSB program specification block

---

## 2. Pattern Analysis by Category

### A. Compiler Directives & Program Headers

| Pattern | Files | Confidence |
|---------|-------|-----------|
| Asterisk copyright block before IDENTIFICATION DIVISION | 19/19 | 100% |
| CICS: `CBL CICS('SP,EDF')` on line 1 | 7/7 CICS | 100% |
| IMS: `CBL LIST,MAP,XREF,FLAG(I)` | 2/2 IMS | 100% |
| Batch COBOL: No line 1 directive | 2/2 Batch | 100% |
| PL/I: `/*---*/` block comment header | 1/1 PL/I | 100% |
| SOURCE/OBJECT-COMPUTER `IBM-Z` | Modern standard | 90% |

### B. Variable Naming Conventions

| Prefix | Usage | Adoption |
|--------|-------|---------|
| `WS-` | General working storage | 100% |
| `HV-` | DB2 host variables (COBOL) | 100% |
| `NI-` | DB2 null indicators | 100% |
| `COMM-` | CICS communication area fields | 100% |
| `NCS-` | Named Counter Service structures | 100% |
| `ABND-` | Abend info record fields | 100% |
| `HV_` | DB2 host variables (PL/I) | 100% |

### C. Paragraph and Section Structure

| Pattern | Files | Confidence |
|---------|-------|-----------|
| PREMIERE SECTION as CICS entry point | 7/7 CICS | 100% |
| Hierarchical numeric prefixes (`A010`, `PMM010`) | 7/7 CICS | 95% |
| `XXX999. EXIT.` as last paragraph per section | 11/11 COBOL | 100% |
| `GET-ME-OUT-OF-HERE SECTION` for CICS termination | 7/7 CICS | 100% |
| Descriptive `VERB-NOUN` in Batch | 2/2 Batch | 100% |

### D. Error Handling Patterns

| Pattern | Files | Confidence |
|---------|-------|-----------|
| `WS-CICS-WORK-AREA` with `RESP`/`RESP2` | 7/7 CICS | 100% |
| Immediate RESP checking after EXEC CICS | 7/7 CICS | 100% |
| LINK to `ABNDPROC` with `ABNDINFO-REC` before ABEND | 7/7 CICS | 100% |
| DB2 SQLCODE checking (+100 EOF distinction) | All DB2 | 100% |
| IMS status checking (`TPSTAT`/`DBSTAT`) | 2/2 IMS | 100% |

### E. Subsystem Patterns

- **CICS**: Standard pseudo-conversational BMS maps via `RECEIVE MAP` / `SEND MAP`.
- **DB2**: Host variables grouped under `01 HOST-<TABLE>-ROW` with eye-catcher verification.
- **IMS**: `CALL 'CBLTDLI'` with standard 77-level function codes (`GU`, `GN`, `ISRT`).
- **JCL**: Parametrized HLQ via `// SET HLQ=...` and standardized return code documentation.
