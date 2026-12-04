# BNK1CAC – Create Account Screen: Business Summary

## Primary Business Function
BNK1CAC is the online screen that lets a bank operator open a new account for an existing customer. It collects the account details and checks that they are sensible. It then hands the request to a back-end account-creation program called CREACC, which creates the account record. BNK1CAC doesn't create the account itself. It is the front door and quality gate for that step.

## User Interaction Model
- **Screen-based, step-by-step dialogue.** The operator sees a blank "Create Account" form. The form asks for:
  - the customer number
  - the account type
  - the interest rate
  - an optional overdraft limit
- **Pseudo-conversational.** The program ends after each screen exchange and restarts when the operator presses a key. It keeps only a small amount of information between steps: customer number, account type, interest rate and overdraft limit. This lets many operators share system resources efficiently.
- **Keys and their meaning:**
  - **Enter** submits the form for checking and account creation.
  - **PF3** returns to the main menu (transaction OMEN).
  - **PF12 or the cancel-type key** ends the session with a "Session Ended" message.
  - **Clear** wipes the screen and exits.
  - **PA keys** are ignored.
  - **Any other key** produces an "Invalid key pressed" message with an audible alarm.
- **Feedback.** After each submission the screen shows either a plain-language error message with the cursor placed on the problem field, or a success message.

## Business Decisions and Actions Supported
**Input validation before any account is opened:**
- **Customer number:** must be entered and numeric (10 digits).
- **Account type:** must be one of ISA, CURRENT, LOAN, SAVING or MORTGAGE. Upper- or lower-case entry is accepted and tidied up automatically.
- **Interest rate:**
  - It must be numeric, not negative, and below 9999.99%.
  - It can have at most one decimal point and two decimal places.
- **Overdraft limit:**
  - It must be a whole, non-negative number.
  - If left blank it defaults to zero.

**Account creation request.** Once the data passes, the program sends CREACC the customer number, account type, interest rate and overdraft limit. All other values start at zero or blank: opening date, statement dates, balances, sort code and account number. The back-end program assigns the real values. The request is made with an instruction to commit the work when CREACC finishes. This is the CICS SYNCONRETURN option. For a local link like this one, CICS ignores it.

**Outcome handling.** The program turns CREACC's result into business-friendly messages:

| Outcome | What the operator is told |
|---|---|
| Customer doesn't exist | The supplied customer number does not exist. |
| Customer data unreachable | The customer data cannot be accessed, so the account can't be created. |
| Account number counter or record problems | Account record creation failed, with the specific step (counter lock, counter update or restore, file write, database insert). |
| Customer already has too many accounts, or accounts can't be counted | Account record creation failed (too many accounts, or unable to count accounts). |
| Unsupported account type | Account type unsupported. |
| Operator not authorised | The operator is not authorised to perform this operation. |
| Security check unavailable | Security check unavailable; please contact support. |
| Any other failure | The account was not created. |

**Success confirmation.** The screen displays:
- the new sort code and account number
- the opening date
- the last and next statement dates
- the available and actual balances
- the echoed customer, account type, interest rate and overdraft values

## Business Domain
Retail banking – customer account administration. It covers the onboarding or opening of deposit, savings, ISA, loan and mortgage accounts.

## Criticality
This is a **core operational, customer-facing function**, important but not the heart of the platform.
- **What depends on it:** it is the only entry point operators use to open accounts, so account opening stops if it is unavailable. Every new account, and therefore every later transaction, statement and balance enquiry on that account, depends on it.
- **Controls it provides:** it screens out bad data, such as non-existent customers, invalid account types and malformed rates, before any record is written. It also relays the authorisation and security results from CREACC.
- **Resilience:** any unexpected system failure (for example a screen send or receive error, or a failed link to CREACC) is recorded with details such as time, transaction, program and response codes. It is passed to a central error-handling program (ABNDPROC) before the task is ended. This gives support teams an audit trail.

The actual account data integrity and security enforcement sit in the back-end CREACC program. BNK1CAC is a supporting but essential front-end for that mission-critical process.

# Program Flow Visualization: BNK1CAC (Create Account Transaction)

```mermaid
flowchart TD
    classDef startEnd fill:#D4E6F1,stroke:#5499C7,stroke-width:1px,color:#000
    classDef process fill:#D5F5E3,stroke:#52BE80,stroke-width:1px,color:#000
    classDef decision fill:#FCF3CF,stroke:#F4D03F,stroke-width:1px,color:#000
    classDef errorNode fill:#FADBD8,stroke:#EC7063,stroke-width:1px,color:#000
    classDef subservice fill:#E8DAEF,stroke:#AF7AC5,stroke-width:1px,color:#000

    Start([Start BNK1CAC Transaction]):::startEnd --> CheckFirstEntry{First Time Entry?<br>EIBCALEN = 0}:::decision

    %% First Time Entry Branch
    CheckFirstEntry -- Yes --> InitEmptyMap[Initialize and Display Empty Account Creation Form]:::process
    InitEmptyMap --> ReturnTransit[Save Context & Wait for User Input<br>TRANSID OCAC]:::process
    ReturnTransit --> EndNormal([End / Return to CICS]):::startEnd

    %% Subsequent Entry Branch / User Action Evaluation
    CheckFirstEntry -- No --> EvalUserAction{Evaluate User Action / Key Pressed}:::decision

    EvalUserAction -- Clear Key --> SendClear[Send Clear & Unlock Keyboard]:::process
    SendClear --> EndNormal

    EvalUserAction -- PF3 Key --> ReturnMenu[Return to Main Banking Menu<br>TRANSID OMEN]:::process
    ReturnMenu --> EndNormal

    EvalUserAction -- PF12 or Cancel Key --> SendTermMsg[Display 'Session Ended' Message]:::process
    SendTermMsg --> EndNormal

    EvalUserAction -- PA Keys --> Bypass[Continue Processing Without Action]:::process
    Bypass --> ReturnTransit

    EvalUserAction -- Other Key --> SetInvalidKey[Set 'Invalid key pressed' Message & Alarm]:::errorNode
    SetInvalidKey --> SendResponseMap[Display Updated Form to User]:::process

    %% Enter Key Processing Flow
    EvalUserAction -- Enter Key --> ReceiveFormData[Receive Input Data from Screen Form]:::process
    ReceiveFormData --> ValidateCustNo{Validate Customer Number<br>Supplied & Numeric?}:::decision

    ValidateCustNo -- Invalid --> ErrCustNo[Set Customer Number Validation Error]:::errorNode
    ErrCustNo --> SendResponseMap

    ValidateCustNo -- Valid --> ValidateAccType{Validate Account Type<br>ISA, CURRENT, LOAN, SAVING, MORTGAGE?}:::decision

    ValidateAccType -- Invalid --> ErrAccType[Set Account Type Validation Error]:::errorNode
    ErrAccType --> SendResponseMap

    ValidateAccType -- Valid --> ValidateIntRate{Validate Interest Rate<br>Numeric, <= 2 Decimals, 0 to 9999.99%}:::decision

    ValidateIntRate -- Invalid --> ErrIntRate[Set Interest Rate Validation Error]:::errorNode
    ErrIntRate --> SendResponseMap

    ValidateIntRate -- Valid --> ValidateOverdraft{Validate Overdraft Limit<br>Numeric & Non-Negative?}:::decision

    ValidateOverdraft -- Invalid --> ErrOverdraft[Set Overdraft Validation Error]:::errorNode
    ErrOverdraft --> SendResponseMap

    ValidateOverdraft -- Valid --> CallCreAcc[Link to Core Account Creation Service<br>CREACC]:::subservice

    %% Core Service Processing & Result Handling
    CallCreAcc --> CheckCreationResult{Account Created Successfully?}:::decision

    CheckCreationResult -- Failed --> MapFailureReason[Translate Business Error Code &<br>Set Error Message]:::errorNode
    MapFailureReason --> SendResponseMap

    CheckCreationResult -- Success --> PopulateSuccessData[Format New Account Number, Sort Code,<br>Dates & Initial Balances]:::process
    PopulateSuccessData --> SendResponseMap

    SendResponseMap --> ReturnTransit

    %% System / CICS Error Abends
    ReceiveFormData -. System Error .-> AbendHandler[Log Failure Diagnostics & Call ABNDPROC]:::errorNode
    CallCreAcc -. System Error .-> AbendHandler
    SendResponseMap -. System Error .-> AbendHandler
    AbendHandler --> TerminateAbend([Abend Task]):::errorNode
```

---

Generated by IBM Bob Premium Package for Z
