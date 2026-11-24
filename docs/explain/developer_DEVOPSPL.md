# DEVOPSPL — Technical Explanation

## 1. Program Overview

**DEVOPSPL** is a standalone batch COBOL program (PROGRAM-ID DEVOPSPL) that simulates a seven-stage IBM Z DevOps pipeline entirely through DISPLAY output. It is a purely illustrative program: no external product, middleware, database, queue, or file is invoked at runtime. All stage results are simulated internally. The program models the pipeline sequence PLAN → CODE → Z CODE SCAN → BUILD → TEST (TAZ) → DEPLOY → MONITOR, each stage associated with a named IBM product and a short description of the activity it represents. The program has no ENVIRONMENT DIVISION file definitions and no DATA DIVISION file section; all data lives exclusively in WORKING-STORAGE.

---

## 2. Program Type and Scope

| Attribute | Value |
|---|---|
| Program type | Batch COBOL (non-CICS, non-IMS, no MQ, no DB2) |
| Entry point | Paragraph `000-MAIN` |
| Termination verb | `GOBACK` |
| Middleware invoked | None |
| External programs called | None |
| Files / queues used | None |

Because DEVOPSPL uses `GOBACK` as its sole termination mechanism, it behaves as `STOP RUN` when it is the main (first) program in a Language Environment enclave — returning control to the operating system and terminating the enclave. If it were ever called as a subprogram, `GOBACK` would return control to the calling program instead of terminating the enclave, making this a safely re-entrant termination idiom.

---

## 3. Data Structures

### 3.1 WS-CONTROLE — Control Group

This group-level item under WORKING-STORAGE holds all scalar control fields used throughout execution:

| Field | Type | Initial value | Purpose |
|---|---|---|---|
| WS-IDX | PIC S9(04) BINARY SYNC | 0 | Loop index used in both the execution loop and the summary loop |
| WS-NUM-ETAPA | PIC 9(01) | 0 | Display-formatted copy of WS-IDX for printing stage progress labels |
| WS-QTD-ETAPAS | PIC S9(04) BINARY SYNC | 7 | Hard-coded upper bound of the pipeline — drives the UNTIL condition |
| WS-QTD-OK | PIC S9(04) BINARY SYNC | 0 | Accumulates the count of successfully completed stages |
| WS-IDX-FALHA | PIC S9(04) BINARY SYNC | 0 | Records the table index of the first failing stage |
| WS-FALHA-SIMULADA | PIC S9(04) BINARY SYNC | 0 | Simulation control — when non-zero, identifies which stage index should be forced to fail |
| WS-TAM | PIC S9(04) BINARY SYNC | 0 | Declared but unused in PROCEDURE DIVISION logic |
| WS-RC-EXIBIR | PIC S9(04) BINARY SYNC | 0 | Receives a copy of RETURN-CODE for display only in the summary |
| WS-FLAG-ABORTA | PIC X(01) | 'N' | Abort flag; condition name ESTEIRA-ABORTADA evaluates TRUE when value is 'S'; ESTEIRA-EM-CURSO evaluates TRUE when value is 'N' |
| WS-STATUS-ETAPA | PIC X(10) | SPACES | Transient status of the current stage ('SUCESSO' or 'FALHA') |
| WS-DATA-HORA | PIC X(21) | SPACES | Receives the 21-character result of FUNCTION CURRENT-DATE |
| WS-RES-NOME | PIC X(16) | SPACES | Formatted display buffer for stage name in the summary output |

#### WS-FLAG-ABORTA Condition Names

- **ESTEIRA-ABORTADA** (88-level, value 'S'): when TRUE, halts the PERFORM VARYING loop early and routes execution to `800-ABORTAR-ESTEIRA`.
- **ESTEIRA-EM-CURSO** (88-level, value 'N'): when TRUE, the pipeline continues normally. This condition name is defined but is never explicitly tested in the PROCEDURE DIVISION; the loop relies on testing ESTEIRA-ABORTADA directly.

### 3.2 WS-TABELA-ETAPAS — Stage Table

A WORKING-STORAGE table of 7 occurrences of group item WS-ETAPA. Each occurrence corresponds to one pipeline stage and carries four fields:

| Sub-field | Type | Content |
|---|---|---|
| WS-ET-NOME | PIC X(12) | Short stage label (e.g., 'PLAN', 'Z CODE SCAN') |
| WS-ET-PRODUTO | PIC X(50) | Full IBM product name associated with the stage |
| WS-ET-ATIVIDADE | PIC X(50) | Description of the activity performed in the stage |
| WS-ET-STATUS | PIC X(10) | Persistent execution outcome written after each stage runs |

---

## 4. Execution Flow — Paragraph-by-Paragraph

### 4.1 `000-MAIN` — Entry Point and Master Orchestration

This paragraph is the top-level controller for the entire program. It drives execution in four sequential steps:

1. **Initialization** — PERFORMs `100-INICIALIZAR` unconditionally.
2. **Stage execution loop** — Executes a PERFORM VARYING loop over WS-IDX, starting at 1, incrementing by 1, stopping when WS-IDX exceeds WS-QTD-ETAPAS (7) **or** when ESTEIRA-ABORTADA evaluates TRUE. For each iteration, `200-EXECUTAR-ETAPA` is PERFORMed. The compound UNTIL condition means the loop exits as soon as a failure is detected, leaving any remaining stages unprocessed.
3. **Abort handling** — After the loop, if ESTEIRA-ABORTADA is TRUE, `800-ABORTAR-ESTEIRA` is PERFORMed to issue a failure alert and set RETURN-CODE.
4. **Summary** — `900-RESUMO-FINAL` is always PERFORMed regardless of success or failure, then `GOBACK` terminates the program.

The PERFORM VARYING loop uses the default TEST BEFORE semantics, meaning the UNTIL condition is evaluated before each iteration. When WS-FALHA-SIMULADA equals 0, all seven stages complete and no abort occurs. When WS-FALHA-SIMULADA is set to a value from 1 to 7, the matching stage triggers abort, and all subsequent stages are skipped.

---

### 4.2 `100-INICIALIZAR` and `110-CARREGAR-TABELA` — Initialization

**`100-INICIALIZAR`** captures the system timestamp by moving FUNCTION CURRENT-DATE into WS-DATA-HORA. FUNCTION CURRENT-DATE returns a 21-character string in the format YYYYMMDDHHMMSSCC±HHMM (year, month, day, hour, minute, second, hundredths, and UTC offset). The program then slices this string with reference modification: characters 1 through 8 are displayed as the date portion, and characters 9 through 14 (positions 9 for 6 characters) are displayed as the time portion. After that, `110-CARREGAR-TABELA` is PERFORMed, followed by the display of a header banner.

**`110-CARREGAR-TABELA`** first applies INITIALIZE with the REPLACING ALPHANUMERIC DATA BY 'PENDENTE' clause to WS-TABELA-ETAPAS. This resets every alphanumeric elementary item in all 7 occurrences — WS-ET-NOME, WS-ET-PRODUTO, WS-ET-ATIVIDADE, and WS-ET-STATUS — to the literal 'PENDENTE', padded with spaces to fill each field's declared length. This provides a clean, known-state baseline before stage data is loaded.

The paragraph then individually MOVEs hardcoded literal values into each of the 7 WS-ETAPA occurrences:

| Index | WS-ET-NOME | WS-ET-PRODUTO | WS-ET-ATIVIDADE |
|---|---|---|---|
| 1 | PLAN | IBM Z Understand / IBM EWM | Analise de impacto e planejamento da mudanca |
| 2 | CODE | IBM Z Open Editor / IBM Developer for z/OS (IDz) | Desenvolvimento e edicao do codigo COBOL |
| 3 | Z CODE SCAN | IBM Z Code Scan (ZCodeScan) | Analise estatica de qualidade e padroes |
| 4 | BUILD | IBM Dependency Based Build (DBB) | Compilacao e link-edit com dependencias |
| 5 | TEST (TAZ) | IBM Test Accelerator for Z (TAZ) | Execucao de testes automatizados (TAZ) |
| 6 | DEPLOY | IBM Wazi Deploy | Implantacao do pacote no ambiente alvo |
| 7 | MONITOR | IBM Z Anomaly Analytics / IBM OMEGAMON | Monitoramento de desempenho e anomalias |

WS-ET-STATUS is not set here; it retains the 'PENDENTE' value assigned by INITIALIZE and is only overwritten when a stage actually executes.

---

### 4.3 `200-EXECUTAR-ETAPA` — Stage Execution Dispatcher

This paragraph is invoked once per loop iteration. It performs the following sequence:

1. **Progress label** — Copies WS-IDX into WS-NUM-ETAPA for display formatting, then emits three DISPLAY statements showing the stage number in the format `[N/7]`, the stage name (WS-ET-NOME), the product name (WS-ET-PRODUTO), and the activity description (WS-ET-ATIVIDADE). All three DISPLAY calls apply FUNCTION TRIM with the TRAILING argument to strip trailing spaces from the fixed-length character fields before displaying them. FUNCTION TRIM TRAILING is an intrinsic function that returns the argument string with all trailing spaces removed, producing compact output regardless of field padding.

2. **Status evaluation** — PERFORMs `240-AVALIAR-STATUS` to determine and persist the stage outcome.

3. **Outcome display** — Emits a `[N/7] STATUS` DISPLAY line showing WS-STATUS-ETAPA, then conditionally displays either `[N/7] CONCLUIDA` (on 'SUCESSO') or `[N/7] FALHA` (on any other value) using the stage name.

---

### 4.4 `240-AVALIAR-STATUS` — Status Evaluation and Abort Triggering

This paragraph is the primary business logic unit of the pipeline simulation. Its decision logic is:

- If WS-IDX equals WS-FALHA-SIMULADA, 'FALHA' is moved to WS-STATUS-ETAPA; otherwise, 'SUCESSO' is moved to WS-STATUS-ETAPA.
- WS-STATUS-ETAPA is then copied into WS-ET-STATUS at the current table index WS-IDX, persisting the result for later summary reporting.
- If the status is 'SUCESSO', WS-QTD-OK is incremented by 1.
- If the status is not 'SUCESSO': WS-IDX is copied into WS-IDX-FALHA, and SET ESTEIRA-ABORTADA TO TRUE moves the character 'S' into WS-FLAG-ABORTA. This causes the PERFORM VARYING loop in `000-MAIN` to exit at the next condition test, since ESTEIRA-ABORTADA is one of the two UNTIL conditions.

**Key silent behavior:** WS-FALHA-SIMULADA defaults to 0 and WS-IDX iterates from 1, so the equality condition WS-IDX = WS-FALHA-SIMULADA is never satisfied unless WS-FALHA-SIMULADA is changed before the program runs (e.g., via a JCL override or a calling program). When WS-FALHA-SIMULADA is 0, the pipeline always completes with 7 successful stages.

---

### 4.5 `800-ABORTAR-ESTEIRA` — Abort Alert

This paragraph is only reached when ESTEIRA-ABORTADA is TRUE after the execution loop. It emits a single DISPLAY line with the text '[ALERTA] ESTEIRA INTERROMPIDA NA ETAPA:' followed by the name of the failing stage retrieved from WS-ET-NOME(WS-IDX-FALHA), trimmed of trailing spaces. It then moves the literal integer 8 to RETURN-CODE. Setting RETURN-CODE to 8 is the conventional z/OS batch mechanism for communicating a non-zero completion code to the job scheduler; a value of 8 typically signals a warning-level or error condition that downstream job steps can test via COND parameters or IF/THEN/ELSE job step logic in JCL.

---

### 4.6 `900-RESUMO-FINAL` — Final Pipeline Summary Report

This paragraph always executes, regardless of pipeline outcome. It performs the following:

1. **Status normalization** — Iterates over all 7 WS-ETAPA occurrences via a PERFORM VARYING loop on WS-IDX. For each occurrence where WS-ET-STATUS still contains 'PENDENTE', it overwrites WS-ET-STATUS with 'NAO EXEC.'. This converts the initial placeholder value to a meaningful indicator for stages that were never reached because an earlier stage failed and aborted the pipeline.

2. **Stage summary output** — For each occurrence, constructs an aligned display line by moving MOVE ALL '.' to WS-RES-NOME (filling the entire 16-character field with period characters), then immediately MOVEing WS-ET-NOME(WS-IDX) over the left portion. This creates a visual dot-fill effect where the stage name occupies the left side and trailing dots fill to column 16, providing visual alignment in the output. The stage name and its final status (trimmed) are then displayed.

3. **Completion statistics** — Displays WS-QTD-OK and WS-QTD-ETAPAS in the format 'ETAPAS CONCLUIDAS: N DE 7'.

4. **Return code display** — Copies the system special register RETURN-CODE into WS-RC-EXIBIR and displays it. RETURN-CODE is read-only as a source in this MOVE; it reflects the value set by `800-ABORTAR-ESTEIRA` (8 on failure) or its default value of 0 if no abort occurred.

5. **Final status banner** — Conditionally displays '*** ESTEIRA FINALIZADA COM FALHA ***' when ESTEIRA-ABORTADA is TRUE, or '*** ESTEIRA FINALIZADA COM SUCESSO ***' otherwise.

---

## 5. Control Flow Summary

The program's end-to-end flow proceeds as follows: initialization captures the timestamp and loads the stage table with hardcoded metadata → the master loop iterates stage-by-stage, displaying execution detail and evaluating simulated success or failure → upon detecting a failure, the abort flag is raised, cutting the loop short → after the loop, if aborted, an alert message is issued and RETURN-CODE is set to 8 → the summary paragraph always runs last, normalizing unexecuted stage statuses to 'NAO EXEC.', displaying the aligned summary table, counting successful stages, and printing the RETURN-CODE → `GOBACK` returns control to the operating system (or calling program) with RETURN-CODE reflecting the pipeline outcome.

---

## 6. Failure Simulation Mechanics

The simulation is fully controlled by the single field WS-FALHA-SIMULADA. Its default value of 0 means no stage index can match it (since WS-IDX runs 1–7), so the pipeline always succeeds. Setting it to any integer from 1 to 7 before or at program startup forces a 'FALHA' on that specific stage, triggers abort, sets RETURN-CODE to 8, and leaves all higher-indexed stages with status 'NAO EXEC.' in the summary. The program header comment explicitly documents this: "Para simular falha, informe o numero da etapa em WS-FALHA-SIMULADA (0 = nenhuma falha, 3 = Z CODE SCAN)".

---

## 7. Output Characteristics

All output is produced through COBOL DISPLAY statements written to SYSOUT. There are no file writes, no MQ puts, no DB2 inserts, and no CICS sends. The output consists of a header banner with the system date and time, one block of four DISPLAY lines per executed stage, an alert line on failure, and a final summary table with statistics and a result banner. The FUNCTION TRIM TRAILING usage throughout ensures that fixed-length table fields produce clean, unpadded display text without requiring manual field-length calculations.

# DEVOPSPL — Program Flow

```mermaid
flowchart TD

    classDef entry     fill:#b5ead7,stroke:#5a9e82,color:#000
    classDef process   fill:#c7ceea,stroke:#6a74b8,color:#000
    classDef loop      fill:#ffdac1,stroke:#d4874e,color:#000
    classDef decision  fill:#fff9b1,stroke:#c8b400,color:#000
    classDef error     fill:#ffb7b2,stroke:#c94040,color:#000
    classDef summary   fill:#e2d9f3,stroke:#7c5cbf,color:#000
    classDef terminal  fill:#b5ead7,stroke:#5a9e82,color:#000

    A([PROGRAM START\nDEVOPSPL]):::entry
    B[000-MAIN\nEntry paragraph]:::process
    C[100-INICIALIZAR\nCapture CURRENT-DATE\ndisplay pipeline banner]:::process
    D[110-CARREGAR-TABELA\nINITIALIZE table to PENDENTE\nLoad all 7 pipeline stage definitions\nPLAN / CODE / Z CODE SCAN /\nBUILD / TEST TAZ / DEPLOY / MONITOR]:::process

    E{PERFORM VARYING WS-IDX 1→7\nUNTIL WS-IDX > 7\nOR ESTEIRA-ABORTADA = S}:::loop

    F[200-EXECUTAR-ETAPA\nDISPLAY stage name, product\nand activity for current WS-IDX]:::process
    G[240-AVALIAR-STATUS\nCompare WS-IDX vs WS-FALHA-SIMULADA]:::process

    H{WS-IDX =\nWS-FALHA-SIMULADA?}:::decision

    I[Set WS-STATUS-ETAPA = FALHA\nMove WS-IDX to WS-IDX-FALHA\nSET ESTEIRA-ABORTADA TO TRUE]:::error
    J[Set WS-STATUS-ETAPA = SUCESSO\nADD 1 TO WS-QTD-OK]:::process

    K{WS-STATUS-ETAPA\n= SUCESSO?}:::decision
    L[DISPLAY stage CONCLUIDA]:::process
    M[DISPLAY stage FALHA]:::error

    N{ESTEIRA-ABORTADA\n= TRUE?}:::decision

    O[800-ABORTAR-ESTEIRA\nDISPLAY alert with failed stage name\nMOVE 8 TO RETURN-CODE]:::error

    P[900-RESUMO-FINAL\nDisplay RESUMO DA ESTEIRA header]:::summary
    Q[PERFORM VARYING WS-IDX 1→7\nFor each stage: set PENDENTE → NAO EXEC.\nDISPLAY stage name + status]:::loop

    R{ESTEIRA-ABORTADA\n= TRUE?}:::decision
    S[DISPLAY ESTEIRA FINALIZADA COM FALHA]:::error
    T[DISPLAY ESTEIRA FINALIZADA COM SUCESSO]:::process

    U([GOBACK\nReturn to OS / JCL]):::terminal

    A --> B
    B --> C
    C --> D
    D --> E

    E -- "WS-IDX ≤ 7 AND pipeline active" --> F
    F --> G
    G --> H
    H -- "YES (simulated failure)" --> I
    H -- "NO (stage passes)" --> J
    I --> K
    J --> K
    K -- "SUCESSO" --> L
    K -- "FALHA" --> M
    L --> E
    M --> E

    E -- "WS-IDX > 7 OR ESTEIRA-ABORTADA = S\n(loop exits)" --> N

    N -- "YES" --> O
    O --> P
    N -- "NO" --> P

    P --> Q
    Q --> R
    R -- "YES" --> S
    R -- "NO" --> T
    S --> U
    T --> U
```

---

Generated by IBM Bob Premium Package for Z
