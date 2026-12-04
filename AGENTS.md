# AGENTS.md

This file provides guidance to agents when working with code in this repository.

## Workspace Type

**Application platform: IBM Z**
**Detected Languages:** IBM Enterprise COBOL for z/OS, PL/I, HLASM (Assembler), REXX, JCL

Full-stack banking sample: CICS/IMS COBOL core → z/OS Connect API (Gradle, `api.war`) → Liberty-hosted plain HTML/JS frontend (no framework, no build step).

## Source Layout (non-obvious)

| Path | Purpose |
|------|---------|
| `src/base/{cics,ims}/{cobol,copy}/` | Online COBOL programs and their copybooks (`.cpy`) |
| `src/base/cics/bms/` | BMS map sources |
| `src/base/ims/{DBD,PSB}/` | IMS DBD/PSB sources written in HLASM (`.asm`) |
| `src/base/batch/{cobol,jcl,pli}/` | Batch programs and JCL |
| `src/api/src/main/zosAssets/<PROGNAME>/` | One folder per exposed CICS/IMS program; `providerFiles/gen/` is generated — **never edit manually** |
| `multiroot/` | Multi-root example: programs in `sam`, copybooks in `copybooks`. Do **not** add a property group to the `sam` ZAPP |
| `.setup/config/config.yaml` | **Single source of truth** for HLQs, ports, tool paths. Never hardcode these in scripts |
| `dbb-app.yaml`, `zapp.yaml`, `zcodeformat.yaml`, `zcodescan/` | DBB tasks, Z Open Editor profiles, formatter, scanner config |
| `docs/program/<relative-source-path>/<PROGNAME>.md` | Per-program docs mirroring the source path |

## Build, Test & Deploy

No local `npm`/`make`: compilation happens on z/OS via DBB or User Build.

- Single program: right-click → **Run IBM User Build** (default profile `zowe-upload-userbuild2`, set in `zapp.yaml` / `.vscode/settings.json`).
- Full pipeline: `.setup/pipeline-common.sh`; full setup on z/OS: `zowe/zowecli-cobol-upload-run-simple.sh` (run from workspace root; default Zowe RSE profile `bankz`).
- API build: `./gradlew build` in `src/api/` (Gradle 9.5.1 on USS). API on 9080/9444; frontend Liberty on 9081/9445.
- Integration tests need a live z/OS deployment:
  - All: `BASE_URL=http://<host>:9080/api FRONTEND_URL=http://<host>:9081 tests/run-all.sh`
  - Single: `BASE_URL=... FRONTEND_URL=... bash tests/test_get_customer_cics.sh`
  - Skip IMS: `IMS_DISABLED=true`
- Unit tests (batch only, IBM EDT profile `edt-batch` in `zapp.yaml`): cases live in `tests/unit/` (e.g. `DEVOPSPL-unit.test.cbl`).
- Max compile return code: **4** (COBOL and PL/I). Compiler options in `build.properties`: `LIB,MAP,NODYN` (COBOL); `PP(INCLUDE('ID(++INCLUDE)'))` (PL/I). ZCodeScan uses encoding `IBM-1047`, `maxReturnCode: 4`.
- **`dbb-app.yaml` task `Cobol`** covers only `**/cics/cobol/*.cbl` and `**/ims/cobol/*.cbl`; batch COBOL is **not** in DBB (EDT/User Build only).

## Git

- Every commit **must** be signed off: `git commit -s -m "..."` (DCO enforced on PRs; see `.bob/git-commit-guidelines.md`).

## COBOL Conventions (discovered from source)

- CICS programs with BMS: line 1 `PROCESS CICS,NODYNAM,NSYMBOL(NATIONAL),TRUNC(STD)`, line 2 `CBL CICS('SP,EDF')`. Programs without BMS (subprograms/utilities): only `CBL CICS('SP,EDF')`.
- CICS + DB2: add `CBL SQL` line. CICS + DLI (IMS): use `CBL CICS('SP,EDF,DLI')`.
- Formatter: Data/Procedure Division indent = 1; copybook code always uppercase (`zcodeformat.yaml`).
- Capture CICS RESP/RESP2 in `WS-CICS-WORK-AREA` (`PIC S9(8) COMP`) and check after **every** CICS command.
- Boolean switches/flags use 88-level condition names inside `SWITCHES` / `FLAGS` groups.
- Copybooks: CICS `src/base/cics/copy/*.cpy` (lib `syslib`, type `local`), IMS `src/base/ims/copy/*.cpy`.

## Coding Standards

Standards for COBOL, PL/I and JCL are enforced via the workspace skill `bank-of-z-coding-standards`. Use it when generating, reviewing or refactoring code.

## Technical Documentation

**Locations:** `docs/docs/architecture/` (`application-components.md`, `application-flow.md`, `build-and-deployment.md`), `docs/program/`, `docs/explain/`, and per-program technical specs (Markdown, in Portuguese) kept in `.bobz/specs/`.

| Program | Documentation File(s) | Description/Purpose |
|---------|----------------------|---------------------|
| `src/base/batch/cobol/LSTCUST.cbl` | `.bobz/specs/LSTCUST-technical-spec.md` | Batch customer listing |
| `src/base/batch/cobol/DEVOPSPL.cbl` | `.bobz/specs/DEVOPSPL-technical-spec.md`, `docs/explain/developer_DEVOPSPL.md` | Standalone batch, no file I/O (DevOps pipeline demo) |
| `src/base/batch/cobol/CPFVALID.cbl` | `.bobz/specs/CPFVALID-technical-spec.md` | Validação em lote dos dígitos verificadores de CPFs (batch, arquivo sequencial → relatório) |
| `src/base/batch/cobol/BANKTRX.cbl` | `docs/docs/architecture/application-components.md` | Standalone batch, no file I/O |
| `src/base/cics/cobol/BANKDATA.cbl` | `docs/docs/architecture/application-components.md` | Data load/initialization |
| `src/base/cics/cobol/BNKMENU.cbl` | `docs/program/src/base/cics/cobol/BNKMENU.md`, `docs/explain/business_BNKMENU.md` | Main menu UI |
| `src/base/cics/cobol/BNK1CAC.cbl` | `docs/program/src/base/cics/cobol/BNK1CAC.md`, `docs/explain/business_BNK1CAC.md` | Create account UI (pseudoconversational, tran OCAC) |
| `src/base/cics/cobol/CRDTAGY2.cbl` | `docs/program/src/base/cics/cobol/CRDTAGY2.md` | Credit agency interaction |
| `src/base/cics/cobol/BNKSECCK.cbl` | `.bobz/specs/BNKSECCK-technical-spec.md`, `.bobz/specs/RACF-security-technical-index.md` | RACF security check |
| `src/base/cics/cobol/CREACC.cbl` | `.bobz/specs/CREACC-technical-spec.md` | Create account |
| `src/base/cics/cobol/CRECUST.cbl` | `.bobz/specs/CRECUST-technical-spec.md` | Create customer |
| `src/base/cics/cobol/DBCRFUN.cbl` | `.bobz/specs/DBCRFUN-technical-spec.md` | Debit/credit function |
| `src/base/cics/cobol/UPDACC.cbl` | `.bobz/specs/UPDACC-technical-spec.md` | Update account |
| `src/base/cics/cobol/UPDCUST.cbl` | `.bobz/specs/UPDCUST-technical-spec.md` | Update customer |
| `src/base/cics/cobol/XFRFUN.cbl` | `.bobz/specs/XFRFUN-technical-spec.md` | Funds transfer |
| `src/base/cics/cobol/DELACC.cbl` | `.bobz/specs/DELACC-technical-spec.md`, `docs/program/src/base/cics/cobol/DELACC.md` | Delete account |
| `src/base/cics/cobol/DELCUS.cbl` | `.bobz/specs/DELCUS-technical-spec.md` | Delete customer |
| All CICS programs | `docs/docs/architecture/application-components.md`, `docs/docs/architecture/application-flow.md` | Architecture and flow |
| All IMS programs | `docs/docs/architecture/application-components.md` | Architecture |

RACF specs (`.bobz/specs/RACF-*.md`) are cross-cutting references for CICS programs doing security checks.

**Auto-Update Rules:**
1. When a COBOL program is modified, check the mapping table and prompt to sync its spec/doc.
2. When analyzing a program, read its mapped documentation first for context.
3. New programs: create `.bobz/specs/<PROGNAME>-technical-spec.md` following the existing structure; per-program docs go to `docs/program/<relative-source-path>/<PROGNAME>.md`.
4. Update this mapping table whenever programs or documents are added.
