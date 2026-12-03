# BNKMENU – Bank Main Menu: Business Summary

## Primary business function
BNKMENU is the main menu for the Bank-of-Z online banking application. It is the first screen a bank user sees. It shows the list of available banking services and sends the user to the service they pick. It doesn't process any banking data itself. Its job is to direct the user and to check that the choice is valid.

## User interaction model
The program works as a simple, screen-based dialogue with a teller or bank operator at a terminal.

- **First visit:** The user sees a blank menu screen with the cursor placed on the selection field.
- **Making a choice:** The user enters one character and presses Enter. Valid choices are 1 to 7, or the letter A.
- **Invalid entry:** The screen shows "You must enter a valid value (1-7 or A)." and sounds an audible alarm. The same happens if the user presses a key the menu doesn't support. The user can then try again.
- **Ending the session:** PF3 or PF12 shows a "Session Ended" message and closes the dialogue. CLEAR wipes the screen and exits. PA keys are ignored.
- **Between interactions:** The program doesn't keep the terminal tied up while the user decides. After each screen it hands control back to the system and is restarted when the user responds. The system tells it whether the menu is already on screen. This lets many users share the system efficiently.

## Business actions it facilitates
The data dictionary shows that the program saves the validated choice in an action field. It then starts the matching banking function:

| Menu choice | Business function started |
|---|---|
| 1 | Display customer details |
| 2 | Display account details |
| 3 | Create a new customer |
| 4 | Create a new account |
| 5 | Update an account |
| 6 | Credit or debit funds to an account |
| 7 | Transfer funds between accounts |
| A | Look up the accounts held by a given customer |

The program doesn't make decisions about money, customers or accounts. It checks that the entry is one of the allowed options and routes the user to the right function. Each function is a separate transaction (ODCS, ODAC, OCCS, OCAC, OUAC, OCRA, OTFN and OCCA, in the order of the table). Those transactions carry out the real work.

## Error handling and supportability
Every screen send, screen receive and transaction handoff is checked for failure.

- **Empty screen:** If the user presses Enter without typing anything, the program redisplays a clean menu. It does not treat this as an error.
- **Real failures:** The program writes a diagnostic record and then ends the task abnormally with the code HBNK. The record holds:
  - the system and transaction identifiers
  - the program name
  - the date and time
  - the response codes
  - a short description of what failed
- **Who sees it:** The record goes to a shared abend-handling program named ABNDPROC, so support staff can trace problems.

## Business domain
Retail and core banking. Specifically, this is a customer service front end for managing customers and accounts and for moving funds.

## Criticality
This is a **mission-critical entry point** for the online banking application. It handles no money itself, but every customer, account and funds-movement function is reached through it. If it fails, users can't reach those services. Its input validation and consistent failure logging also help keep users from starting the wrong function and help support teams fix problems quickly.

# BNKMENU – Program Flow

```mermaid
flowchart TD
    START([Bank menu transaction starts]):::startend --> CHK{What did the user do?}:::decision

    CHK -->|First visit, no prior data| FIRST[Prepare blank menu screen<br/>and place cursor on the option field]:::process
    FIRST --> SENDERASE[Display the menu screen<br/>with cleared fields]:::process

    CHK -->|PA key pressed| IGNORE[Ignore the key and carry on]:::process

    CHK -->|PF3 or PF12 pressed| BYE[Display 'Session Ended' message]:::process
    BYE --> BYEOK{Message displayed<br/>successfully?}:::decision
    BYEOK -->|No| ERR
    BYEOK -->|Yes| ENDSESS([End session and return to CICS]):::startend

    CHK -->|CLEAR pressed| CLR[Clear the screen and unlock keyboard]:::process
    CLR --> ENDSESS

    CHK -->|ENTER pressed| RCV[Read the option the user entered<br/>from the menu screen]:::data
    RCV --> RCVOK{Screen data<br/>received OK?}:::decision
    RCVOK -->|No data entered - map fail| REFRESH[Redisplay a blank menu screen]:::process
    RCVOK -->|Other failure| ERR
    RCVOK -->|Yes| VAL{Is the option valid?<br/>1 to 7 or A}:::decision
    REFRESH --> RTN
    VAL -->|No| MSG[Set message:<br/>'You must enter a valid value 1-7 or A']:::error
    VAL -->|Yes| ROUTE{Which option<br/>was chosen?}:::decision

    ROUTE -->|1| T1[Hand over to<br/>Display Customer Details]:::process
    ROUTE -->|2| T2[Hand over to<br/>Display Account Details]:::process
    ROUTE -->|3| T3[Hand over to<br/>Create a Customer]:::process
    ROUTE -->|4| T4[Hand over to<br/>Create an Account]:::process
    ROUTE -->|5| T5[Hand over to<br/>Update an Account]:::process
    ROUTE -->|6| T6[Hand over to<br/>Credit or Debit Funds]:::process
    ROUTE -->|7| T7[Hand over to<br/>Transfer Funds between Accounts]:::process
    ROUTE -->|A| T8[Hand over to<br/>Look up Accounts for a Customer]:::process

    T1 --> HANDOK{Hand-over<br/>successful?}:::decision
    T2 --> HANDOK
    T3 --> HANDOK
    T4 --> HANDOK
    T5 --> HANDOK
    T6 --> HANDOK
    T7 --> HANDOK
    T8 --> HANDOK
    HANDOK -->|Yes| NEXTTXN([Control passes to the selected<br/>banking function]):::startend
    HANDOK -->|No| ERR

    MSG --> SENDALARM[Redisplay menu with message<br/>and audible alarm]:::process

    CHK -->|Any other key| INV[Set message:<br/>'Invalid key pressed']:::error
    INV --> SENDALARM2[Redisplay menu with message<br/>and audible alarm]:::process

    SENDERASE --> SENDOK{Screen displayed<br/>successfully?}:::decision
    SENDALARM --> SENDOK
    SENDALARM2 --> SENDOK
    SENDOK -->|No| ERR
    SENDOK -->|Yes| RTN
    IGNORE --> RTN

    RTN[Wait for next user input:<br/>return to menu transaction]:::process --> RTNOK{Return<br/>successful?}:::decision
    RTNOK -->|Yes| WAIT([Menu awaits user's next action]):::startend
    RTNOK -->|No| ERR

    ERR[Gather failure details:<br/>system ID, task, date and time,<br/>response codes]:::error --> LOG[Record failure through<br/>the abend handler program]:::data
    LOG --> ABEND([Terminate task abnormally<br/>with code HBNK]):::abend

    classDef startend fill:#C8E6C9,stroke:#4E8F5A,color:#000;
    classDef process fill:#BBDEFB,stroke:#5B8DB8,color:#000;
    classDef decision fill:#FFF9C4,stroke:#B5A642,color:#000;
    classDef data fill:#E1BEE7,stroke:#8E5FA0,color:#000;
    classDef error fill:#FFCCBC,stroke:#C0765A,color:#000;
    classDef abend fill:#F8BBD0,stroke:#B5607A,color:#000;
```

---

Generated by IBM Bob Premium Package for Z
