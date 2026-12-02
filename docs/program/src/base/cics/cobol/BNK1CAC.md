## Table of Contents

- [1. Purpose](#1-purpose)
- [2. Inputs](#2-inputs)
  - [2.1 Entradas de terminal e tela (mapa BMS BNK1CA no mapset BNK1CAM)](#21-entradas-de-terminal-e-tela-mapa-bms-bnk1ca-no-mapset-bnk1cam)
  - [2.2 Entradas de invocação do programa (CICS)](#22-entradas-de-invocação-do-programa-cics)
  - [2.3 Dados retornados por programas chamados](#23-dados-retornados-por-programas-chamados)
  - [2.4 Informações do sistema CICS](#24-informações-do-sistema-cics)
- [3. Outputs](#3-outputs)
- [4. Processing Logic](#4-processing-logic)
  - [4.1 Diagrama de Fluxo Mermaid](#41-diagrama-de-fluxo-mermaid)
  - [4.2 Descrição da Lógica de Processamento](#42-descrição-da-lógica-de-processamento)
  - [4.3 Tabelas de Banco de Dados](#43-tabelas-de-banco-de-dados)
- [5. Paragraphs](#5-paragraphs)
- [6. Dependencies](#6-dependencies)
- [7. Constraints](#7-constraints)
  - [7.1 Validação dos Campos de Entrada](#71-validação-dos-campos-de-entrada)
  - [7.2 Restrições Condicionais no Fluxo de Processamento](#72-restrições-condicionais-no-fluxo-de-processamento)
  - [7.3 Restrição de Tamanho da COMMAREA do CICS](#73-restrição-de-tamanho-da-commarea-do-cics)
  - [7.4 Restrições de Sequenciamento](#74-restrições-de-sequenciamento)
  - [7.5 Restrições de Tratamento de Erros e Abend](#75-restrições-de-tratamento-de-erros-e-abend)
  - [7.6 Restrições dos Campos de Saída](#76-restrições-dos-campos-de-saída)
- [8. Error Handling](#8-error-handling)
  - [8.1 Tratamento de Erros de Entrada de Tela e Validação de Dados](#81-tratamento-de-erros-de-entrada-de-tela-e-validação-de-dados)
  - [8.2 Tratamento de Erros da Interface do Subprograma e da Lógica de Negócio](#82-tratamento-de-erros-da-interface-do-subprograma-e-da-lógica-de-negócio)
  - [8.3 Tratamento de Erros de Comandos e Infraestrutura do CICS](#83-tratamento-de-erros-de-comandos-e-infraestrutura-do-cics)
- [9. Examples](#9-examples)
  - [9.1 Exemplo 1: Criação de conta bem-sucedida](#91-exemplo-1-criação-de-conta-bem-sucedida)
  - [9.2 Exemplo 2: Falha de validação (tipo de conta inválido)](#92-exemplo-2-falha-de-validação-tipo-de-conta-inválido)
  - [9.3 Exemplo 3: Taxa de juros rejeitada por excesso de casas decimais](#93-exemplo-3-taxa-de-juros-rejeitada-por-excesso-de-casas-decimais)
  - [9.4 Exemplo 4: Criação recusada pelo CREACC (cliente não encontrado)](#94-exemplo-4-criação-recusada-pelo-creacc-cliente-não-encontrado)
  - [9.5 Exemplo 5: Teclas de navegação](#95-exemplo-5-teclas-de-navegação)

## 1. Purpose

BNK1CAC é um programa online CICS da tela "Criar Conta" do banco. Ele é pseudoconversacional e é executado na transação OCAC. Um operador do banco o utiliza para abrir uma nova conta para um cliente existente.

O operador informa um número de cliente, um tipo de conta (ISA, CURRENT, LOAN, SAVING ou MORTGAGE), uma taxa de juros e um limite de cheque especial opcional. O programa valida cada campo:

- O número do cliente deve ser numérico.
- O tipo de conta deve ser um dos tipos aceitos. Maiúsculas e minúsculas são aceitas, e o valor é normalizado.
- A taxa de juros deve ser numérica. Ela deve ser maior ou igual a zero e no máximo 9999.99, com no máximo duas casas decimais.
- O limite de cheque especial deve ser um número inteiro não negativo. Se for deixado em branco, o padrão é zero.

Se a entrada for válida, o programa faz um link para o subprograma CREACC, que cria o registro da conta.

- **Sucesso:** a tela exibe os detalhes da nova conta: código de agência (sort code), número da conta, data de abertura, datas de extrato e saldos disponível e atual.
- **Falha:** o programa converte o código de falha retornado por CREACC em uma mensagem específica para o usuário. As causas de falha incluem cliente não encontrado, dados do cliente inacessíveis, falhas na criação do registro da conta, tipo de conta não suportado, falta de autorização e verificação de segurança indisponível.

O programa também trata as teclas do terminal:

- **Primeira entrada:** exibe uma tela em branco.
- **Enter:** processa a entrada.
- **PF3:** retorna ao menu principal (transação OMEN).
- **PF12:** encerra a sessão.
- **CLEAR:** limpa a tela.
- **Qualquer outra tecla:** exibe um aviso de tecla inválida.

Se uma chamada CICS falhar, o programa registra os detalhes de diagnóstico e faz um link para o tratador de abend comum (ABNDPROC) antes de finalizar a tarefa com abend.

## 2. Inputs

### 2.1 Entradas de terminal e tela (mapa BMS BNK1CA no mapset BNK1CAM)
- Dados recebidos com `EXEC CICS RECEIVE MAP` em BNK1CAI. O programa valida estes campos antes de utilizá-los.
  - CUSTNOI (com comprimento CUSTNOL)
    - O número do cliente digitado pelo usuário.
    - Deve estar presente, ser numérico e ter 10 dígitos. Ele identifica o cliente que será o titular da nova conta.
    - É repassado como SUBPGM-CUSTNO.
  - ACCTYPI (com comprimento ACCTYPL)
    - O tipo de conta solicitado.
    - Deve ser ISA, CURRENT, LOAN, SAVING ou MORTGAGE, em maiúsculas ou minúsculas.
    - É normalizado para um valor de 8 caracteres e repassado como SUBPGM-ACC-TYPE.
  - INTRTI (com comprimento INTRTL)
    - A taxa de juros, digitada como texto livre.
    - Deve ser numérica, conter no máximo um ponto decimal e no máximo duas casas decimais, e não ser menor que 0 nem maior que 9999.99.
    - É convertida por meio de INTRTI-COMP-1 e repassada como SUBPGM-INT-RT.
  - OVERDRI (com comprimento OVERDRL)
    - O limite de cheque especial, digitado como texto.
    - Deve ser um número inteiro positivo. Se estiver em branco, o valor padrão é zero.
    - É repassado como SUBPGM-OVERDR-LIM.
- Identificador de atenção (EIBAID) do terminal, que seleciona o fluxo de processamento:
  - ENTER processa o mapa.
  - PF3 retorna para a transação de menu principal OMEN.
  - PF12 envia uma mensagem de encerramento e finaliza a sessão.
  - CLEAR limpa a tela e retorna.
  - PA1, PA2 e PA3 são ignorados.
  - Qualquer outra tecla envia uma mensagem de "Invalid key pressed".

### 2.2 Entradas de invocação do programa (CICS)
- DFHCOMMAREA (linkage section), transmitida a partir da iteração pseudo-conversacional anterior.
  - COMM-CUSTNO, COMM-ACCTYPE, COMM-INTRT e COMM-OVERDR contêm o número do cliente, o tipo de conta, a taxa de juros e o limite de cheque especial da interação anterior.
  - O programa não lê esses campos diretamente. Ele apenas testa se uma commarea existe.
- EIBCALEN (EXEC interface block) informa ao programa se esta é a primeira entrada.
  - Se for zero, o programa envia um mapa vazio e inicializa WS-COMM-AREA.
  - Se não for zero, o programa processa a entrada do usuário.
- Outros campos EIB (EIBRESP, EIBRESP2, EIBTASKN, EIBTRNID) são lidos somente quando as informações de abend são construídas após uma falha do CICS.

### 2.3 Dados retornados por programas chamados
- Resultados da criação de conta a partir do LINK para CREACC, retornados na commarea SUBPGM-PARMS.
  - SUBPGM-SUCCESS é o indicador de sucesso. 'N' significa falha.
  - SUBPGM-FAIL-CODE é o código de motivo da falha. Ele seleciona a mensagem exibida ao usuário.
  - SUBPGM-SORTCODE e SUBPGM-NUMBER são o sort code e o número da nova conta.
  - SUBPGM-OPENED, SUBPGM-NEXT-STMT-DT e SUBPGM-LAST-STMT-DT são as datas de abertura, do próximo extrato e do último extrato, no formato DDMMYYYY.
  - SUBPGM-AVAIL-BAL e SUBPGM-ACT-BAL são os saldos disponível e real.

### 2.4 Informações do sistema CICS
- APPLID e o nome do programa atual, obtidos com `EXEC CICS ASSIGN`.
- A data e hora atuais, obtidas em POPULATE-TIME-DATE. Este é o relógio do sistema, lido quando o registro de abend é construído.
- Ambos são usados apenas para construir o registro de abend transmitido para ABNDPROC após uma falha do CICS.

## 3. Outputs

- **Saída de tela do terminal (mapa BMS `BNK1CA`, mapset `BNK1CAM`, via `SEND MAP` a partir de `BNK1CAO`)**
  - O mapa é enviado em três modos:
    - ERASE com o cursor posicionado, na primeira entrada.
    - DATAONLY, definido, mas não alcançado no fluxo normal.
    - DATAONLY com ALARM, depois que Enter é processado ou quando uma tecla inválida é pressionada.
  - Linha de mensagem
    - `MESSAGEO` é a principal saída voltada ao usuário. Ela contém uma destas opções:
      - Em branco na primeira entrada.
      - "Invalid key pressed."
      - Erros de validação:
        - "Please enter a 10 digit Customer Number"
        - "Please enter a numeric Customer number"
        - "Account Type should be ISA,CURRENT,LOAN,SAVING or MORTGAGE"
        - "Please supply a numeric interest rate"
        - "Use one decimal point for interest rate only"
        - "Only up to two decimal places are supported"
        - "Please supply a zero or positive interest rate"
        - "Please supply an interest rate less than 9999.99%"
        - "Overdraft Limit must be numeric positive int"
        - "The Overdraft Limit must be numeric"
        - "Missing expected data."
      - Mensagens de falha escolhidas por `SUBPGM-FAIL-CODE`:
        - '1': o cliente não existe.
        - '2': não é possível acessar os dados do cliente.
        - '3' a '9': falhas na criação do registro da conta (ENQ, incremento, restauração, WRITE, INSERT, excesso de contas, impossibilidade de contar as contas).
        - 'A': tipo de conta não suportado.
        - 'S': não autorizado.
        - 'X': verificação de segurança indisponível.
        - Qualquer outro código: "The account was not created."
      - Sucesso: "The Account has been successfully created".
  - Campos de entrada ecoados (sempre preenchidos depois que `CRE-ACC-DATA` é executado)
    - `CUSTNOO` vem de `SUBPGM-CUSTNO`.
    - `ACCTYPO` vem de `SUBPGM-ACC-TYPE`, na forma normalizada.
    - `INTRTO` vem de `SUBPGM-INT-RT`, editado por meio de `INTRT-PIC9`.
    - `OVERDRO` vem de `SUBPGM-OVERDR-LIM`.
  - Detalhes da nova conta (somente em caso de criação bem-sucedida)
    - `SRTCDO` vem de `SUBPGM-SORTCODE`.
    - `ACCNOO` vem de `SUBPGM-NUMBER`.
    - `OPENDDO`, `OPENMMO` e `OPENYYO` são a data de abertura, separada a partir de `SUBPGM-OPENED`.
    - `NSTMTDDO`, `NSTMTMMO` e `NSTMTYYO` são a data do próximo extrato, separada a partir de `SUBPGM-NEXT-STMT-DT`.
    - `LSTMDDO`, `LSTMMMO` e `LSTMYYO` são a data do último extrato, separada a partir de `SUBPGM-LAST-STMT-DT`.
    - `AVAILO` vem de `SUBPGM-AVAIL-BAL`, editado por meio de `AVAILABLE-BALANCE-DISPLAY`.
    - `ACTBALO` vem de `SUBPGM-ACT-BAL`, editado por meio de `ACTUAL-BALANCE-DISPLAY`.
  - Posicionamento do cursor
    - Os campos de comprimento `CUSTNOL`, `ACCTYPL`, `INTRTL` e `OVERDRL` são definidos como -1. Isso coloca o cursor no primeiro campo que falhou na validação.
- **Saída de texto do terminal e controle de sessão**
  - `SEND TEXT` envia `END-OF-SESSION-MESSAGE` ("Session Ended") com ERASE e FREEKB. É executado quando a tecla AID é DFHAID ou PF12.
  - `SEND CONTROL ERASE FREEKB` limpa a tela quando CLEAR é pressionada. Em seguida, o programa emite um `RETURN` simples, que encerra a tarefa.
  - PF3 emite `RETURN TRANSID('OMEN') IMMEDIATE`, que transfere o controle para a transação do menu principal.
- **Solicitação de criação de conta ao subprograma CREACC (`EXEC CICS LINK PROGRAM('CREACC')` com `SYNCONRETURN`)**
  - Este é o principal efeito colateral de negócio. CREACC cria o registro da conta no datastore de contas e o confirma (commit) no retorno.
  - Parâmetros da solicitação enviados em `SUBPGM-PARMS`:
    - `SUBPGM-CUSTNO` é o número do cliente proprietário.
    - `SUBPGM-ACC-TYPE` é o tipo de conta normalizado.
    - `SUBPGM-INT-RT` é a taxa de juros.
    - `SUBPGM-OVERDR-LIM` é o limite de cheque especial.
    - `SUBPGM-SORTCODE`, `SUBPGM-NUMBER`, os saldos e as datas são enviados como zeros. CREACC os preenche.
    - `SUBPGM-SUCCESS` é inicializado com 'N'.
    - `SUBPGM-FAIL-CODE` é inicializado com um espaço.
  - Valores retornados por CREACC e usados como saídas:
    - `SUBPGM-SORTCODE` e `SUBPGM-NUMBER` são a chave da nova conta.
    - `SUBPGM-OPENED`, `SUBPGM-LAST-STMT-DT` e `SUBPGM-NEXT-STMT-DT` são as datas da conta.
    - `SUBPGM-AVAIL-BAL` e `SUBPGM-ACT-BAL` são os saldos.
    - `SUBPGM-SUCCESS` e `SUBPGM-FAIL-CODE` indicam o resultado. Eles determinam a mensagem exibida e se `VALID-DATA-SW` é definido como 'N'.
- **Retorno pseudoconversacional e estado passado para a próxima invocação**
  - `EXEC CICS RETURN TRANSID('OCAC') COMMAREA(WS-COMM-AREA) LENGTH(32)` transfere o controle para a próxima instância da transação.
  - `WS-COMM-AREA` é transportada para a frente:
    - `WS-COMM-CUSTNO` é copiado de `SUBPGM-CUSTNO`.
    - `WS-COMM-ACCTYPE` é copiado de `SUBPGM-ACC-TYPE`.
    - `WS-COMM-INTRT` é copiado de `SUBPGM-INT-RT`.
    - `WS-COMM-OVERDR` é copiado de `SUBPGM-OVERDR-LIM`.
  - Na primeira entrada (`EIBCALEN = 0`), `WS-COMM-AREA` é inicializada.
- **Estado de validação e valores normalizados**
  - `VALID-DATA-SW` é definido como 'N' em qualquer falha de validação ou falha na criação da conta. Ele decide se CREACC é chamado.
  - `ACCTYPI` é reescrito na forma em maiúsculas, com 8 caracteres, do tipo de conta.
  - `OVERDRI` é forçado a zero quando nenhum limite de cheque especial foi informado.
  - `INTRTI-COMP-1` é a taxa de juros numérica usada nas verificações de faixa e no valor movido para `SUBPGM-INT-RT`.
- **Saídas de tratamento de erros e abend (qualquer chamada CICS com falha: RETURN TRANSID, RECEIVE MAP, LINK CREACC, SEND MAP, SEND TEXT)**
  - Mensagem de console ou SYSOUT
    - `DISPLAY WS-FAIL-INFO` grava uma linha. Ela contém:
      - O id do programa `BNK1CAC`.
      - Uma descrição da falha em `WS-CICS-FAIL-MSG`.
      - `RESP` em `WS-CICS-RESP-DISP`.
      - `RESP2` em `WS-CICS-RESP2-DISP`.
      - O texto "ABENDING TASK."
  - Registro de abend enviado por LINK a `ABNDPROC` (`WS-ABEND-PGM`) por meio de `ABNDINFO-REC`. Esse manipulador registra o abend. O programa não grava o registro por conta própria. Os campos são:
    - `ABND-RESPCODE` e `ABND-RESP2CODE` vêm de `EIBRESP` e `EIBRESP2`.
    - `ABND-APPLID` vem de ASSIGN APPLID.
    - `ABND-TASKNO-KEY` vem de `EIBTASKN`.
    - `ABND-TRANID` vem de `EIBTRNID`.
    - `ABND-PROGRAM` vem de ASSIGN PROGRAM.
    - `ABND-DATE` vem de `WS-ORIG-DATE`.
    - `ABND-TIME` é montado a partir dos campos de hora (veja a observação abaixo).
    - `ABND-UTIME-KEY` vem de `WS-U-TIME`.
    - `ABND-CODE` é 'HBNK'.
    - `ABND-SQLCODE` é zeros.
    - `ABND-FREEFORM` contém a descrição da falha com RESP e RESP2.
  - Abend da tarefa
    - `EXEC CICS ABEND ABCODE('HBNK') NODUMP` encerra a tarefa de forma anormal.
  - Campos de hora e data por trás do registro de abend
    - `WS-ORIG-DATE` e `WS-TIME-NOW` são preenchidos por ASKTIME e FORMATTIME.
    - A string de hora do abend repete o campo de minutos no lugar dos segundos, portanto os segundos nunca são registrados.

## 4. Processing Logic

### 4.1 Diagrama de Fluxo Mermaid

```mermaid
graph TD
    A([Start BNK1CAC transaction OCAC]) --> B{{First entry with no COMMAREA}}
    B -- Yes --> C[Clear map and set cursor<br>Send blank map with ERASE]
    B -- No --> D{{Which key was pressed}}
    D -- PA1 PA2 PA3 --> E[Ignore and continue]
    D -- PF3 --> F[Return to menu transaction OMEN immediately]
    F --> Z1([End])
    D -- PF12 or other AID --> G[Send Session Ended text]
    G --> H[Return to CICS]
    H --> Z2([End])
    D -- CLEAR --> I[Erase screen and free keyboard]
    I --> J[Return to CICS]
    J --> Z3([End])
    D -- ENTER --> K[Receive map BNK1CA]
    D -- Other key --> L[Show Invalid key pressed<br>Send map data only with alarm]
    K --> KR{{Receive map OK}}
    KR -- No --> ERR
    KR -- Yes --> M[Validate input fields]
    M --> N{{Customer number entered and numeric}}
    N -- No --> V1[Set error message and mark data invalid]
    N -- Yes --> O{{Account type is ISA CURRENT LOAN SAVING or MORTGAGE}}
    O -- No --> V1
    O -- Yes --> P[Normalise account type to upper case]
    P --> Q{{Interest rate supplied and numeric<br>one decimal point and max two decimals}}
    Q -- No --> V1
    Q -- Yes --> R{{Interest rate between 0 and 9999.99}}
    R -- No --> V1
    R -- Yes --> S{{Overdraft limit numeric or blank}}
    S -- No --> V1
    S -- Yes --> T[Default blank overdraft to zero]
    T --> U{{All data valid}}
    V1 --> W
    U -- No --> W[Set alarm send flag]
    U -- Yes --> X[Build CREACC parameter block]
    X --> Y[Link to CREACC]
    Y --> YR{{Link response normal}}
    YR -- No --> ERR
    YR -- Yes --> YS{{CREACC reports success}}
    YS -- No --> YF[Mark data invalid<br>Set message from failure code 1 to 9 A S X or default]
    YS -- Yes --> YOK[Set success message<br>Fill sort code account number dates and balances]
    YF --> YE[Echo customer type rate and overdraft on map]
    YOK --> YE
    YE --> W
    W --> SM[Send map data only with alarm]
    SM --> SMR{{Send map OK}}
    SMR -- No --> ERR
    SMR -- Yes --> RT
    C --> RT
    E --> RT
    L --> RT
    RT[Save customer type rate and overdraft in COMMAREA<br>or initialise on first entry] --> RR[Return TRANSID OCAC with COMMAREA]
    RR --> RRR{{Return response normal}}
    RRR -- Yes --> Z4([End pseudo conversational turn])
    RRR -- No --> ERR
    ERR[Build abend info with applid task date time and response codes] --> ERL[Link to ABNDPROC abend handler]
    ERL --> ERA[Display failure info and ABEND HBNK NODUMP]
    ERA --> Z5([End abended])

    classDef start fill:#d4f1f4,stroke:#5ba4b5,color:#000
    classDef proc fill:#e8f5e9,stroke:#81c784,color:#000
    classDef dec fill:#fff9c4,stroke:#d4c04a,color:#000
    classDef err fill:#ffd6d6,stroke:#e08a8a,color:#000
    classDef ok fill:#e1d5f5,stroke:#9b84c9,color:#000

    class A,Z1,Z2,Z3,Z4,Z5 start
    class B,D,KR,N,O,Q,R,S,U,YR,YS,SMR,RRR dec
    class C,E,F,G,H,I,J,K,L,M,P,T,X,Y,YE,SM,W,RT,RR proc
    class V1,YF,ERR,ERL,ERA err
    class YOK ok
```

### 4.2 Descrição da Lógica de Processamento

**Resumo de Alto Nível**

BNK1CAC é um programa COBOL CICS pseudoconversacional para a tela de Criação de Conta. Ele é executado sob a transação OCAC e usa o mapa BMS BNK1CA no mapset BNK1CAM. O programa lê da tela o número do cliente, o tipo de conta, a taxa de juros e o limite de cheque especial, e valida esses dados. Se forem válidos, o programa faz um link para o subprograma CREACC para criar a conta. Em seguida, exibe os detalhes da nova conta ou uma mensagem de erro correspondente ao código de falha.

**Fluxo de Execução**

1. **Entrada e despacho por AID (A010).** O programa avalia a situação na seguinte ordem:
   - **Sem COMMAREA (`EIBCALEN = 0`).** Esta é a primeira entrada. O programa limpa o mapa de saída, posiciona o cursor no número do cliente, deixa a mensagem em branco e envia o mapa com ERASE.
   - **PA1, PA2 ou PA3.** O programa ignora a tecla e continua.
   - **PF3.** O programa retorna imediatamente à transação OMEN, o menu principal.
   - **PF12 ou o campo `DFHAID`.** O programa envia o texto "Session Ended" e retorna sem transação.
   - **CLEAR.** O programa apaga a tela, libera o teclado e retorna.
   - **ENTER.** O programa executa PROCESS-MAP.
   - **Qualquer outra tecla.** O programa envia a mensagem "Invalid key pressed." com o alarme.
2. **Retorno com estado.** Se o tamanho da COMMAREA não for zero, o programa copia o número do cliente, o tipo de conta, a taxa de juros e o limite de cheque especial de `SUBPGM-PARMS` para `WS-COMM-AREA`. Na primeira entrada, ele inicializa `WS-COMM-AREA`. Em seguida, emite `RETURN TRANSID('OCAC')` com a COMMAREA de 32 bytes. Se esse RETURN falhar, o programa executa a rotina de abend.
3. **PROCESS-MAP.** Esta seção executa RECEIVE-MAP e depois EDIT-DATA. Se `VALID-DATA` continuar verdadeiro, executa CRE-ACC-DATA. Em seguida, define o indicador de alarme e executa SEND-MAP.
4. **RECEIVE-MAP.** O programa emite `RECEIVE MAP('BNK1CA') MAPSET('BNK1CAM')`. Qualquer resposta diferente de normal monta o registro de abend e encerra a tarefa com abend.
5. **EDIT-DATA.** Cada verificação que falha define `VALID-DATA-SW` como 'N', coloca uma mensagem em `MESSAGEO`, define o campo de tamanho do cursor como -1 e salta para o fim da seção. As verificações são executadas nesta ordem:
   - **Número do cliente.** O programa executa um `DEEDIT` do CICS no campo. O campo deve estar presente, não pode ser composto por sublinhados e deve ser numérico.
   - **Tipo de conta.** O campo deve estar presente. O programa compara o valor, em maiúsculas ou minúsculas, com ISA, CURRENT, LOAN, SAVING e MORTGAGE, considerando o preenchimento com sublinhados. Ele reescreve o valor na forma normalizada, em maiúsculas e preenchida com espaços. Qualquer outro valor é rejeitado.
   - **Taxa de juros.** O campo deve ser informado. Se não for puramente numérico, o programa contabiliza os caracteres. Somente dígitos, `.`, `+`, `-` e espaços são permitidos. O programa admite no máximo um ponto decimal e no máximo dois dígitos após ele. Em seguida, converte o texto com `FUNCTION NUMVAL` para o campo COMP-1 `INTRTI-COMP-1`. O valor não pode ser negativo e não pode exceder 9999.99.
   - **Limite de cheque especial.** O programa remove os espaços à direita invertendo o campo e contando os espaços à esquerda. Depois, verifica se todos os caracteres restantes são dígitos. Executa `DEEDIT` no campo. Um valor em branco ou com sublinhado torna-se zero. O resultado deve ser numérico.
   - **Verificação final.** Se o número do cliente ou o tipo de conta tiver tamanho zero, a mensagem é "Missing expected data."
6. **CRE-ACC-DATA.** O programa inicializa `SUBPGM-PARMS` e define o eyecatcher como 'ACCT'. Define `SUBPGM-SUCCESS` como 'N' e o código de falha como espaço. Zera o sort code, o número da conta, as datas e os saldos. Copia o número do cliente, o tipo de conta, a taxa de juros convertida e o limite de cheque especial. Em seguida, emite `LINK PROGRAM('CREACC') COMMAREA(SUBPGM-PARMS) SYNCONRETURN`. Uma resposta de LINK diferente de normal aciona a rotina de abend.
   - **Falha (`SUBPGM-SUCCESS = 'N'`).** O programa define `VALID-DATA-SW` como 'N' e escolhe uma mensagem a partir de `SUBPGM-FAIL-CODE`:
     - '1' cliente não encontrado.
     - '2' dados do cliente inacessíveis.
     - '3' não foi possível fazer ENQ no contador de números de conta.
     - '4' não foi possível incrementar o contador.
     - '5' não foi possível restaurar o contador.
     - '6' não foi possível fazer WRITE no arquivo ACCOUNT.
     - '7' não foi possível fazer INSERT em ACCOUNT.
     - '8' contas em excesso.
     - '9' não foi possível contar as contas.
     - 'A' tipo de conta não suportado.
     - 'S' não autorizado.
     - 'X' verificação de segurança indisponível.
     - Qualquer outro código resulta em "The account was not created."
   - **Sucesso.** A mensagem é "The Account has been successfully created". O programa preenche o sort code, o número da conta, a data de abertura, as datas do próximo extrato e do último extrato (cada uma dividida em dia, mês e ano) e os saldos disponível e real (editados para exibição).
   - **Ambos os resultados.** O programa devolve ao mapa o número do cliente, o tipo de conta, a taxa de juros e o limite de cheque especial.
7. **SEND-MAP.** O programa envia o mapa com uma de três opções: ERASE, DATAONLY ou DATAONLY com ALARM. Todas usam CURSOR e FREEKB. Qualquer falha no envio executa a rotina de abend.
8. **SEND-TERMINATION-MSG.** O programa envia o texto "Session Ended" com ERASE e FREEKB. Uma falha executa a rotina de abend.
9. **Tratamento de erros.**
   - **Registro de abend.** Em qualquer resposta inesperada do CICS, o programa preenche `WS-FAIL-INFO` e `ABNDINFO-REC`. Ele registra os códigos de resposta do EIB, o applid obtido de `ASSIGN`, o número da tarefa, o id da transação e o nome do programa. Obtém a data e a hora por meio de POPULATE-TIME-DATE, que usa `ASKTIME` e `FORMATTIME`. Define o código de abend como 'HBNK' e monta uma mensagem de texto livre.
   - **Tratador de abend e abend.** Em seguida, o programa faz link para `ABNDPROC` e executa ABEND-THIS-TASK. Essa rotina exibe `WS-FAIL-INFO` e emite `ABEND ABCODE('HBNK') NODUMP`.
   - **Defeito no campo de hora.** As rotinas de abend montam a string de hora usando o campo de minutos duas vezes, portanto os segundos nunca são registrados.

**Interações Externas**

- **Serviços de terminal CICS.** O programa usa o mapa BMS BNK1CA no mapset BNK1CAM, `SEND TEXT`, `SEND CONTROL` e `BIF DEEDIT`.
- **CREACC.** Este é o subprograma que cria a conta. Ele valida o cliente, atribui um número de conta e grava o registro da conta. Retorna um indicador de sucesso e um código de falha.
- **ABNDPROC.** Este é o tratador de abend. Ele registra os detalhes da falha.
- **OMEN.** Esta é a transação do menu principal. O programa retorna a ela quando PF3 é pressionada.
- **Tabelas de banco de dados.** BNK1CAC não acessa nenhuma diretamente. Os dados de clientes e contas são tratados pelo CREACC.
- **IBM MQ.** O programa não utiliza.

**Resumo em Linguagem Simples**

O programa é a tela "Abrir uma nova conta". Quando aparece pela primeira vez, a tela está vazia. O usuário digita um número de cliente, um tipo de conta, uma taxa de juros e um limite de cheque especial opcional, e então pressiona Enter. O programa verifica se o número do cliente é um número de 10 dígitos. Verifica se o tipo de conta é um dos cinco tipos permitidos e aceita maiúsculas ou minúsculas. Verifica se a taxa de juros é um número razoável, com no máximo duas casas decimais. Verifica se o limite de cheque especial é um número inteiro e trata um valor em branco como zero.

Se algo estiver errado, a tela mostra uma mensagem, o cursor se move para o campo com problema e o terminal emite um sinal sonoro. Se tudo estiver correto, o programa solicita ao programa de criação de contas que abra a conta. Quando isso é bem-sucedido, a tela mostra o novo número da conta, o sort code, as datas e os saldos. Quando falha, a tela mostra o motivo em linguagem simples, como cliente desconhecido ou falta de autorização. PF3 leva o usuário de volta ao menu principal. PF12 encerra a sessão. CLEAR limpa a tela. Se algo inesperado der errado no sistema, o programa registra o problema e encerra a tarefa.

### 4.3 Tabelas de Banco de Dados

```mermaid
erDiagram
    ACCOUNT_REQUEST_VIA_CREACC {
        string CUSTNO "length 10"
        string SORTCODE "length 6"
        string ACCOUNT_NUMBER "length 8"
        string ACCOUNT_TYPE "length 8"
        decimal INTEREST_RATE "9999.99"
        int OVERDRAFT_LIMIT "8 digits"
        date OPENED "DDMMYYYY"
        date LAST_STATEMENT_DATE "DDMMYYYY"
        date NEXT_STATEMENT_DATE "DDMMYYYY"
        decimal AVAILABLE_BALANCE "signed 2 decimals"
        decimal ACTUAL_BALANCE "signed 2 decimals"
    }
    ABEND_INFO_VIA_ABNDPROC {
        int UTIME_KEY "COMP-3"
        int TASKNO_KEY
        string APPLID "length 8"
        string TRANID "length 4"
        string ABEND_DATE "length 10"
        string ABEND_TIME "length 8"
        string ABEND_CODE "length 4"
        string PROGRAM "length 8"
        int RESPCODE
        int RESP2CODE
        int SQLCODE
        string FREEFORM "length 600"
    }
```

## 5. Paragraphs

- **A010**
  - **Finalidade:** Serve como ponto de entrada principal e controlador pseudoconversacional da transação da tela Create Account.
  - **Operações:**
    - Verifica `EIBCALEN` para determinar se o programa está sendo executado na primeira entrada ou respondendo a uma entrada de tela.
    - Na primeira entrada (`EIBCALEN = 0`), limpa os campos de saída da tela, posiciona o cursor no número do cliente, define `SEND-ERASE` e exibe o mapa vazio por meio de `PERFORM SEND-MAP`.
    - Trata os Attention Identifiers (teclas AID) da tela: PF3 retorna à transação do menu principal `OMEN`; PF12/teclas PA ou AID tratam o encerramento da sessão por meio de `PERFORM SEND-TERMINATION-MSG`; a tecla Clear limpa o terminal; Enter invoca o processamento do mapa por meio de `PERFORM PROCESS-MAP`; teclas não suportadas exibem um alarme de erro.
    - Prepara `WS-COMM-AREA` com os dados da conta atuais ou inicializados e executa `EXEC CICS RETURN TRANSID('OCAC')`, passando a área de comunicação para manter a execução pseudoconversacional.
    - Se `EXEC CICS RETURN` falhar, captura os códigos de resposta do CICS, preenche `ABNDINFO-REC` com os detalhes da transação/tarefa por meio de `PERFORM POPULATE-TIME-DATE`, faz link com `ABNDPROC` e executa `ABEND-THIS-TASK`.
  - **Fluxo de Controle:**
    - Usa `EVALUATE TRUE` para ramificar com base em `EIBCALEN` e `EIBAID`.
    - Avalia `WS-CICS-RESP` em relação a `DFHRESP(NORMAL)` para o tratamento de erros.
  - **Sistemas Externos:**
    - Serviços de nível de comando do CICS (`EXEC CICS RETURN`, `EXEC CICS ASSIGN`, `EXEC CICS LINK`).

- **A999**
  - **Finalidade:** Atua como ponto de saída comum da seção `PREMIERE`.
  - **Operações:** Executa uma instrução `EXIT` para concluir o processamento da seção.
  - **Fluxo de Controle:** Nenhum.
  - **Sistemas Externos:** Nenhum.

- **PM010**
  - **Finalidade:** Orquestra a sequência de processamento da entrada do usuário na tela Create Account.
  - **Operações:**
    - Invoca `RECEIVE-MAP` para ler a entrada do usuário a partir do mapset do terminal.
    - Invoca `EDIT-DATA` para validar e reformatar as entradas da tela.
    - Se a validação da entrada for bem-sucedida (`VALID-DATA`), invoca `CRE-ACC-DATA` para chamar a lógica de backend de criação de conta.
    - Define o indicador `SEND-DATAONLY-ALARM` e invoca `SEND-MAP` para devolver os resultados e as mensagens ao usuário.
  - **Fluxo de Controle:**
    - Executa o bloco condicional `IF VALID-DATA` antes de chamar a criação da conta.
  - **Sistemas Externos:** Nenhum diretamente (delega as operações CICS aos parágrafos executados com PERFORM).

- **PM999**
  - **Finalidade:** Atua como ponto de saída comum da seção `PROCESS-MAP`.
  - **Operações:** Executa uma instrução `EXIT`.
  - **Fluxo de Controle:** Nenhum.
  - **Sistemas Externos:** Nenhum.

- **RM010**
  - **Finalidade:** Lê a entrada do mapa enviada pelo terminal 3270 para o working storage.
  - **Operações:**
    - Executa `EXEC CICS RECEIVE MAP('BNK1CA') MAPSET('BNK1CAM') INTO(BNK1CAI)`.
    - Valida a resposta do CICS; se não for normal, registra dados de diagnóstico, preenche `ABNDINFO-REC`, obtém o contexto por meio de `EXEC CICS ASSIGN` e `PERFORM POPULATE-TIME-DATE`, faz link com `ABNDPROC` e chama `ABEND-THIS-TASK`.
  - **Fluxo de Controle:**
    - `IF WS-CICS-RESP NOT = DFHRESP(NORMAL)` condicional para o tratamento de abend.
  - **Sistemas Externos:**
    - CICS Basic Mapping Support (`EXEC CICS RECEIVE MAP`).
    - Serviços de sistema do CICS (`EXEC CICS ASSIGN`, `EXEC CICS LINK`).

- **RM999**
  - **Finalidade:** Atua como ponto de saída comum da seção `RECEIVE-MAP`.
  - **Operações:** Executa uma instrução `EXIT`.
  - **Fluxo de Controle:** Nenhum.
  - **Sistemas Externos:** Nenhum.

- **ED010**
  - **Finalidade:** Valida e normaliza todos os campos enviados a partir do mapa do usuário.
  - **Operações:**
    - Remove a formatação do número do cliente usando `EXEC CICS BIF DEEDIT`.
    - Valida a presença, o tamanho e o conteúdo numérico do número do cliente.
    - Normaliza as strings de entrada do tipo de conta (suporta variações em maiúsculas e minúsculas para `ISA`, `CURRENT`, `LOAN`, `SAVING` e `MORTGAGE`) e verifica se há tipos não suportados.
    - Valida a taxa de juros quanto à presença, à composição numérica, à quantidade de casas decimais (máximo de 1 ponto decimal e 2 dígitos decimais) e à faixa numérica permitida (0.00 a 9999.99%) usando `INSPECT` e `FUNCTION NUMVAL`.
    - Remove os espaços à direita do limite de cheque especial usando `FUNCTION REVERSE`, valida os caracteres numéricos por meio de `INSPECT`, aplica `EXEC CICS BIF DEEDIT` e define como zero as entradas em branco ou vazias.
    - Define `VALID-DATA-SW` como `'N'`, define o indicador de posicionamento do cursor (tamanho `-1`) e preenche a mensagem de tela `MESSAGEO` ao encontrar qualquer falha de validação.
  - **Fluxo de Controle:**
    - Múltiplas instruções `IF` e um bloco `EVALUATE ACCTYPI` para a verificação dos dados.
    - Saídas antecipadas para `ED999` usando `GO TO ED999` em caso de falha de validação.
  - **Sistemas Externos:**
    - Funções internas do CICS (`EXEC CICS BIF DEEDIT`).

- **ED999**
  - **Finalidade:** Atua como ponto de saída comum da seção `EDIT-DATA`.
  - **Operações:** Executa uma instrução `EXIT`.
  - **Fluxo de Controle:** Nenhum.
  - **Sistemas Externos:** Nenhum.

- **CAD010**
  - **Finalidade:** Faz a interface com o subprograma de backend `CREACC` para executar a solicitação de criação de conta e trata a resposta retornada.
  - **Operações:**
    - Inicializa a estrutura de parâmetros `SUBPGM-PARMS` com o eyecatcher literal `'ACCT'`, o indicador de sucesso padrão `'N'`, o número do cliente, chaves/saldos zerados, o tipo de conta, a taxa de juros convertida (`INTRTI-COMP-1`) e o limite de cheque especial.
    - Invoca `EXEC CICS LINK PROGRAM('CREACC') COMMAREA(SUBPGM-PARMS) SYNCONRETURN`.
    - Verifica a resposta do CICS; se o link falhar, registra as informações de abend, faz link com `ABNDPROC` e aciona `ABEND-THIS-TASK`.
    - Se `SUBPGM-SUCCESS` for `'N'`, mapeia `SUBPGM-FAIL-CODE` para mensagens de diagnóstico específicas ao usuário (por exemplo, cliente não encontrado, falha de bloqueio de arquivo/ENQ, contas duplicadas/em excesso, tipo não suportado, falha de autorização de segurança) e redefine `VALID-DATA-SW` como `'N'`.
    - Se bem-sucedido, formata os detalhes da conta nos campos de saída da tela (`BNK1CAO`), formatando o sort code gerado, o número da conta, a data de abertura, as datas de extrato e os valores formatados dos saldos disponível/real.
    - Repete os parâmetros de entrada (número do cliente, tipo de conta, taxa de juros, limite de cheque especial) nos campos de exibição de saída.
  - **Fluxo de Controle:**
    - `IF WS-CICS-RESP NOT = DFHRESP(NORMAL)` condicional para falha de link.
    - `IF SUBPGM-SUCCESS = 'N'` condicional com `EVALUATE SUBPGM-FAIL-CODE` aninhado para o tratamento de erros de negócio.
  - **Sistemas Externos:**
    - Controle de programas do CICS (`EXEC CICS LINK PROGRAM('CREACC')`).
    - Serviços de diagnóstico do CICS (`EXEC CICS ASSIGN`, `EXEC CICS LINK`).

- **CAD999**
  - **Finalidade:** Atua como ponto de saída comum da seção `CRE-ACC-DATA`.
  - **Operações:** Executa uma instrução `EXIT`.
  - **Fluxo de Controle:** Nenhum.
  - **Sistemas Externos:** Nenhum.

- **SM010**
  - **Finalidade:** Envia o mapa BMS ao terminal em diferentes modos de formatação de tela.
  - **Operações:**
    - Avalia os modos de envio com base nos indicadores ativos:
      - `SEND-ERASE`: Envia o mapa apagando o buffer de tela do terminal (`EXEC CICS SEND MAP('BNK1CA') MAPSET('BNK1CAM') ERASE CURSOR FREEKB`).
      - `SEND-DATAONLY`: Envia o mapa atualizando apenas os campos de dados variáveis (`EXEC CICS SEND MAP('BNK1CA') MAPSET('BNK1CAM') DATAONLY CURSOR FREEKB`).
      - `SEND-DATAONLY-ALARM`: Envia os campos de dados variáveis e aciona o alarme sonoro do terminal (`EXEC CICS SEND MAP('BNK1CA') MAPSET('BNK1CAM') DATAONLY ALARM CURSOR FREEKB`).
    - Verifica os códigos de resposta do CICS após cada operação de envio; em caso de falha, captura o status, obtém os carimbos de data/hora por meio de `PERFORM POPULATE-TIME-DATE`, faz link com `ABNDPROC` e executa `ABEND-THIS-TASK`.
  - **Fluxo de Controle:**
    - Blocos condicionais consecutivos (`IF SEND-ERASE`, `IF SEND-DATAONLY`, `IF SEND-DATAONLY-ALARM`).
    - Usa `GO TO SM999` para sair após a transmissão bem-sucedida do mapa.
  - **Sistemas Externos:**
    - Mapeamento de saída BMS do CICS (`EXEC CICS SEND MAP`).
    - Serviços de sistema do CICS (`EXEC CICS ASSIGN`, `EXEC CICS LINK`).

- **SM999**
  - **Finalidade:** Atua como ponto de saída comum da seção `SEND-MAP`.
  - **Operações:** Executa uma instrução `EXIT`.
  - **Fluxo de Controle:** Nenhum.
  - **Sistemas Externos:** Nenhum.

- **STM010**
  - **Finalidade:** Envia uma mensagem de texto não formatada de encerramento de sessão à tela do terminal.
  - **Operações:**
    - Executa `EXEC CICS SEND TEXT FROM(END-OF-SESSION-MESSAGE) ERASE FREEKB`.
    - Avalia o código de resposta do CICS; se for anormal, reúne os parâmetros de abend, preenche `ABNDINFO-REC`, faz link com `ABNDPROC` e aciona `ABEND-THIS-TASK`.
  - **Fluxo de Controle:**
    - `IF WS-CICS-RESP NOT = DFHRESP(NORMAL)` condicional para o processamento de erros.
  - **Sistemas Externos:**
    - Controle de terminal do CICS (`EXEC CICS SEND TEXT`).
    - Serviços de sistema do CICS (`EXEC CICS ASSIGN`, `EXEC CICS LINK`).

- **STM999**
  - **Finalidade:** Atua como ponto de saída comum da seção `SEND-TERMINATION-MSG`.
  - **Operações:** Executa uma instrução `EXIT`.
  - **Fluxo de Controle:** Nenhum.
  - **Sistemas Externos:** Nenhum.

- **ATT010**
  - **Finalidade:** Encerra a tarefa CICS atual de forma anormal após um erro de execução irrecuperável.
  - **Operações:**
    - Grava a mensagem de informações de falha em `WS-FAIL-INFO` no log do sistema/console por meio de `DISPLAY`.
    - Emite `EXEC CICS ABEND ABCODE('HBNK') NODUMP` para encerrar a execução da tarefa.
  - **Fluxo de Controle:** Execução linear terminando em um abend do CICS.
  - **Sistemas Externos:**
    - Console/log do sistema (`DISPLAY`).
    - Controle de encerramento anormal do CICS (`EXEC CICS ABEND`).

- **ATT999**
  - **Finalidade:** Atua como ponto de saída comum da seção `ABEND-THIS-TASK`.
  - **Operações:** Executa uma instrução `EXIT`.
  - **Fluxo de Controle:** Nenhum.
  - **Sistemas Externos:** Nenhum.

- **PTD010**
  - **Finalidade:** Obtém e formata a data e a hora atuais do sistema para os registros de diagnóstico e de relatório de abend.
  - **Operações:**
    - Obtém o tempo absoluto bruto do sistema por meio de `EXEC CICS ASKTIME ABSTIME(WS-U-TIME)`.
    - Converte o tempo bruto em data formatada (`DDMMYYYY`) com separadores de data e em hora (`HHMMSS`) por meio de `EXEC CICS FORMATTIME`.
  - **Fluxo de Controle:** Execução sequencial linear.
  - **Sistemas Externos:**
    - Serviços de tempo do CICS (`EXEC CICS ASKTIME`, `EXEC CICS FORMATTIME`).

- **PTD999**
  - **Finalidade:** Atua como ponto de saída comum da seção `POPULATE-TIME-DATE`.
  - **Operações:** Executa uma instrução `EXIT`.
  - **Fluxo de Controle:** Nenhum.
  - **Sistemas Externos:** Nenhum.

## 6. Dependencies

- **Programas e transações chamados**
  - **CREACC**
    - É chamado com `EXEC CICS LINK PROGRAM('CREACC') COMMAREA(SUBPGM-PARMS) SYNCONRETURN`. É o único subprograma de negócio que o programa chama.
    - Ele cria a conta no repositório de dados de contas (Account datastore). Também aloca o número da conta e o sort code, e retorna a data de abertura, as datas de extrato e os saldos.
    - Ele retorna `SUBPGM-SUCCESS` e `SUBPGM-FAIL-CODE`. O BNK1CAC mapeia os códigos de falha para mensagens ao usuário.
    - Os códigos de falha abrangem: cliente não encontrado, dados do cliente inacessíveis, falhas na criação do registro da conta, tipo de conta não suportado, não autorizado e verificação de segurança indisponível.
    - A alocação do número da conta, o repositório de dados de contas, a verificação do cliente e a verificação de segurança ocorrem todas dentro do CREACC. O BNK1CAC só chega a elas por meio do CREACC.
  - **ABNDPROC**
    - É o manipulador de abend. O nome fica armazenado em `WS-ABEND-PGM`.
    - É chamado com `EXEC CICS LINK` e `COMMAREA(ABNDINFO-REC)` quando um comando CICS falha.
    - Ele registra os detalhes do abend: applid, ID da transação, número da tarefa, data e hora, programa, RESP e RESP2, SQLCODE e texto livre.
  - **Transação OCAC**
    - `EXEC CICS RETURN TRANSID('OCAC')` reinvoca este programa de forma pseudoconversacional.
    - A `WS-COMM-AREA` de 32 bytes transporta o número do cliente, o tipo de conta, a taxa de juros e o limite de cheque especial entre as interações.
  - **Transação OMEN**
    - `RETURN TRANSID('OMEN') IMMEDIATE` é emitido quando a tecla PF3 é pressionada.
    - Ele devolve o usuário ao programa do menu principal.
- **Recursos de tela e terminal (BMS)**
  - **Mapset BNK1CAM e mapa BNK1CA**
    - São usados por `RECEIVE MAP` e `SEND MAP`. O `SEND MAP` é emitido com ERASE, DATAONLY e DATAONLY mais ALARM.
    - O mapa define os campos de entrada (`CUSTNOI`, `ACCTYPI`, `INTRTI`, `OVERDRI`) e os campos de saída (`SRTCDO`, `ACCNOO`, `OPENDDO`, `AVAILO`, `ACTBALO`, `MESSAGEO` e outros).
    - Ele também define os campos de comprimento e de posicionamento do cursor (`CUSTNOL`, `ACCTYPL`, `INTRTL`, `OVERDRL`).
  - **Saída do terminal**
    - `SEND TEXT` exibe a mensagem "Session Ended".
    - `SEND CONTROL ERASE FREEKB` trata a tecla CLEAR.
  - **Entrada do terminal**
    - O programa lê o identificador de atenção (`EIBAID`): ENTER, PF3, PF12, CLEAR e PA1–PA3.
    - O usuário deve informar o número do cliente, o tipo de conta, a taxa de juros e o limite de cheque especial.
- **Copybooks**
  - **BNK1CAM**
    - O mapa simbólico gerado pelo BMS. Ele fornece a estrutura de entrada `BNK1CAI` e a estrutura de saída `BNK1CAO`.
  - **DFHAID**
    - As constantes de identificador de atenção fornecidas pelo CICS. Exemplos são `DFHENTER`, `DFHPF3`, `DFHPF12`, `DFHCLEAR` e `DFHPA1` a `DFHPA3`.
  - **ABNDINFO**
    - O layout do registro de informações de abend. Ele é expandido inline como `ABNDINFO-REC`, e seu código-fonte é `src/base/cics/copy/ABNDINFO.cpy`.
    - Ele contém a chave VSAM, applid, tranid, data, hora, código de abend, programa, RESP e RESP2, SQLCODE e texto livre.
- **Serviços de runtime do CICS**
  - **Campos do Execution Interface Block (EIB)**
    - `EIBCALEN` distingue a primeira entrada da reentrada.
    - `EIBAID` identifica a tecla pressionada.
    - `EIBRESP`, `EIBRESP2`, `EIBTASKN` e `EIBTRNID` alimentam o registro de abend.
  - **EXEC CICS ASSIGN**
    - Ele recupera `APPLID` e `PROGRAM` para o registro de abend.
  - **EXEC CICS ASKTIME e FORMATTIME**
    - Eles obtêm o horário absoluto e o formatam como DDMMYYYY com separador de data, além da hora. O resultado vai para `WS-U-TIME`, `WS-ORIG-DATE` e `WS-TIME-NOW`.
  - **EXEC CICS BIF DEEDIT**
    - Ele remove os caracteres não numéricos dos campos de número do cliente e de limite de cheque especial.
  - **EXEC CICS ABEND**
    - Ele encerra a tarefa com abend usando o código `HBNK` e NODUMP após uma falha.
  - **DFHRESP(NORMAL)**
    - É usado para testar o valor de RESP após cada comando CICS.
  - **Opções do tradutor CICS**
    - `PROCESS CICS,NODYNAM,NSYMBOL(NATIONAL),TRUNC(STD)` e `CBL CICS('SP,EDF')` são as opções de compilação para CICS e EDF.
- **Parâmetros de entrada e fontes de dados**
  - **DFHCOMMAREA (linkage)**
    - Ela contém `COMM-CUSTNO`, `COMM-ACCTYPE`, `COMM-INTRT` e `COMM-OVERDR`.
    - É recebida na reentrada. Um comprimento igual a zero indica a primeira chamada.
  - **Entrada de tela**
    - O usuário informa o número do cliente, o tipo de conta (ISA, CURRENT, LOAN, SAVING ou MORTGAGE, sem distinção entre maiúsculas e minúsculas), a taxa de juros e o limite de cheque especial.
  - **Bloco de requisição/resposta `SUBPGM-PARMS`**
    - É o bloco de parâmetros compartilhado com o CREACC. Ele transporta `SUBPGM-CUSTNO`, `SUBPGM-ACC-TYPE`, `SUBPGM-INT-RT` e `SUBPGM-OVERDR-LIM`. Também transporta a chave da conta, datas, saldos e campos de status.
    - O eyecatcher é definido como `ACCT`.
- **Repositórios de dados e arquivos externos**
  - O programa não abre arquivos, bancos de dados, filas MQ nem APIs diretamente. A persistência dos dados da conta é delegada inteiramente ao CREACC.
  - O registro de abend construído para o ABNDPROC tem uma chave VSAM (`ABND-VSAM-KEY`). O ABNDPROC é o responsável por esse repositório.
- **Valores de configuração e constantes fixas no código**
  - IDs de transação `OCAC` e `OMEN`.
  - Nome do programa manipulador de abend `ABNDPROC`.
  - Código de abend `HBNK`.
  - Nome do mapa `BNK1CA` e mapset `BNK1CAM`.
  - Comprimento da COMMAREA 32.
  - Limite da taxa de juros de 9999.99, com no máximo 2 casas decimais.
- **Funções e bibliotecas de runtime**
  - As funções intrínsecas COBOL `NUMVAL` e `REVERSE` são usadas para interpretar a taxa de juros e para remover os espaços do limite de cheque especial.
  - As instruções `INSPECT` e `STRING` são usadas para validação de entrada e construção de mensagens.
- **IBM MQ**
  - Nenhuma operação do IBM MQ é utilizada.

## 7. Constraints

### 7.1 Validação dos Campos de Entrada

- **Número do Cliente — presença**
  - `CUSTNOI` deve ser informado. Se o comprimento do campo `CUSTNOL` for menor que 1, ou se `CUSTNOI` for igual à cadeia de caracteres de preenchimento `'__________'` (dez sublinhados), a validação falha imediatamente com a mensagem *"Informe um Número de Cliente de 10 dígitos"* e `VALID-DATA-SW` recebe `'N'` (linhas 464–473).
  - Se o campo estiver presente, mas seu conteúdo não for totalmente numérico, a validação falha com a mensagem *"Informe um número de Cliente numérico"* (linhas 475–484).

- **Número do Cliente — formato**
  - `CUSTNOI` é pré-processado com `EXEC CICS BIF DEEDIT` antes da verificação numérica, o que remove os caracteres de edição da entrada (linhas 460–462). Somente após essa transformação o valor é testado quanto a conteúdo numérico.

- **Tipo de Conta — presença e conjunto de valores**
  - `ACCTYPI` deve ser informado. Se `ACCTYPL` for menor que 1 ou `ACCTYPI` for igual ao preenchimento `'________'` (oito sublinhados), a validação falha com a mensagem que lista os valores aceitos (linhas 486–495).
  - Os únicos valores de tipo de conta aceitos são `ISA`, `CURRENT`, `LOAN`, `SAVING` e `MORTGAGE`. Qualquer outro valor define `VALID-DATA-SW` como `'N'` (linhas 551–559).
  - São aceitas grafias em maiúsculas e minúsculas. Os sublinhados à direita usados como preenchimento BMS são removidos, e o valor é normalizado para a forma canônica em maiúsculas, completada até 8 caracteres, antes de ser encaminhado a `CREACC` (linhas 499–563).

- **Taxa de Juros — presença**
  - `INTRTL` deve ser maior que zero. Um comprimento zero faz a validação falhar com a mensagem *"Informe uma taxa de juros numérica"* (linhas 565–573).

- **Taxa de Juros — conjunto de caracteres**
  - Os caracteres de entrada são contabilizados. Somente são permitidos os dígitos `0`–`9`, o ponto decimal `.`, o sinal de menos `-`, o sinal de mais `+` e espaços à direita. Qualquer outro caractere causa falha na validação (linhas 575–610).

- **Taxa de Juros — quantidade de pontos decimais**
  - É permitido no máximo um ponto decimal. Mais de um causa a mensagem *"Use somente um ponto decimal para a taxa de juros"* e a falha na validação (linhas 621–629).

- **Taxa de Juros — casas decimais**
  - São suportados no máximo dois dígitos após o ponto decimal. Mais de dois dígitos numéricos após o ponto causam a mensagem *"Somente até duas casas decimais são suportadas"* e a falha na validação (linhas 633–677).

- **Taxa de Juros — sinal**
  - Após a conversão com `FUNCTION NUMVAL`, o valor de ponto flutuante resultante deve ser zero ou positivo. Um valor negativo falha na validação com a mensagem *"Informe uma taxa de juros igual a zero ou positiva"* (linhas 690–698).

- **Taxa de Juros — valor máximo**
  - O valor convertido não deve exceder `9999.99`. Ultrapassar esse limite falha na validação com a mensagem *"Informe uma taxa de juros menor que 9999.99%"* (linhas 700–708).

- **Limite de Cheque Especial (Overdraft) — conjunto de caracteres**
  - Os espaços à direita são removidos antes da contabilização. Depois disso, os caracteres restantes são contados individualmente apenas para os dígitos `0`–`9`. Se houver qualquer caractere que não seja dígito, o campo falha com a mensagem *"O Limite de Cheque Especial deve ser um inteiro positivo numérico"* (linhas 710–735).
  - `EXEC CICS BIF DEEDIT` é aplicado a `OVERDRI` para remover os símbolos de edição antes do teste numérico final (linhas 737–738).

- **Limite de Cheque Especial (Overdraft) — opcional / valor padrão**
  - Se o campo de cheque especial estiver ausente (comprimento < 1), for igual ao preenchimento `'________'` ou for igual a espaços após `BIF DEEDIT`, ele assume zero silenciosamente como valor padrão, sem causar erro (linhas 744–746).
  - Se houver um valor presente após a aplicação do padrão, mas ele ainda não for numérico em termos de COBOL, a validação falha com a mensagem *"O Limite de Cheque Especial deve ser numérico"* (linhas 751–758).

- **Verificação secundária de completude**
  - Depois que todas as verificações individuais dos campos são aprovadas, uma proteção final confirma que `CUSTNOL` e `ACCTYPL` ainda são, ambos, de pelo menos 1. Se algum estiver ausente nesse ponto, a validação falha com a mensagem *"Dados esperados ausentes."* (linhas 763–769).

---

### 7.2 Restrições Condicionais no Fluxo de Processamento

- **Barreira de validação antes da chamada ao subprograma**
  - A seção `CRE-ACC-DATA` (que faz o link para `CREACC`) só é chamada quando a condição de nível 88 `VALID-DATA` é verdadeira, isto é, `VALID-DATA-SW = 'Y'`. Qualquer falha individual de validação interrompe todas as verificações de entrada seguintes por meio de `GO TO ED999` e impede a chamada (linhas 363–365).

- **Barreira `SUBPGM-SUCCESS` na exibição do resultado**
  - Depois que o link para `CREACC` retorna, os detalhes da conta (código de agência, número da conta, datas de abertura/extrato, saldos) só são movidos para o mapa de saída quando `SUBPGM-SUCCESS` não é igual a `'N'`. Se `SUBPGM-SUCCESS = 'N'`, o programa avalia `SUBPGM-FAIL-CODE` para selecionar uma mensagem de erro e define `VALID-DATA-SW` como `'N'` (linhas 872–988).

- **Despacho por código de falha**
  - Cada valor distinto de `SUBPGM-FAIL-CODE` dispara uma mensagem específica:
    - `'1'` — o número do cliente não existe
    - `'2'` — dados do cliente inacessíveis
    - `'3'` — não foi possível fazer ENQ em ACCOUNT NC
    - `'4'` — não foi possível incrementar ACCOUNT NC
    - `'5'` — não foi possível restaurar ACCOUNT NC
    - `'6'` — não foi possível fazer WRITE no arquivo ACCOUNT
    - `'7'` — não foi possível fazer INSERT em ACCOUNT
    - `'8'` — contas em excesso
    - `'9'` — não foi possível contar as contas
    - `'A'` — tipo de conta não suportado
    - `'S'` — não autorizado
    - `'X'` — verificação de segurança indisponível
    - `OTHER` — mensagem genérica *"A conta não foi criada"*

- **Roteamento por tecla de Identificador de Atenção (AID)**
  - Somente `DFHENTER` aciona `PROCESS-MAP` (recebimento e validação da entrada). As teclas PA (`DFHPA1`/`DFHPA2`/`DFHPA3`) são ignoradas silenciosamente. `DFHPF3` devolve o controle à transação `OMEN`. `DFHAID`/`DFHPF12` encerram a sessão. `DFHCLEAR` apaga a tela. Qualquer outra tecla resulta na mensagem *"Tecla inválida pressionada."* (linhas 190–258).

---

### 7.3 Restrição de Tamanho da COMMAREA do CICS

- **Comprimento fixo da COMMAREA de 32 bytes**
  - O `EXEC CICS RETURN` pseudoconversacional passa `WS-COMM-AREA` com uma cláusula explícita `LENGTH(32)`. `WS-COMM-AREA` é definida como um grupo de 32 bytes que contém o número do cliente (10 dígitos), o tipo de conta (8 caracteres), a taxa de juros (decimal compactado 4+2) e o cheque especial (8 dígitos) (linhas 275–281, 74–78).
  - Na primeira entrada (`EIBCALEN = ZERO`), a COMMAREA é inicializada com os valores padrão. Nas entradas seguintes, seu conteúdo é restaurado a partir de `SUBPGM-PARMS` após a chamada ao subprograma, preservando o contexto entre as interações pseudoconversacionais (linhas 266–273).

---

### 7.4 Restrições de Sequenciamento

- **Recebimento do mapa, depois edição, depois criação**
  - Dentro de `PROCESS-MAP`, as operações devem ocorrer em ordem estrita: `RECEIVE-MAP` → `EDIT-DATA` → (condicionalmente) `CRE-ACC-DATA` → `SEND-MAP`. A criação nunca é tentada antes de o mapa ter sido recebido e de todos os dados terem sido validados (linhas 352–372).

- **Inicialização de `SUBPGM-PARMS` antes do link para `CREACC`**
  - `SUBPGM-PARMS` é totalmente inicializado com `INITIALIZE` e depois preenchido campo a campo, antes de `EXEC CICS LINK PROGRAM('CREACC')` ser emitido. O eyecatcher `'ACCT'`, o indicador de sucesso `'N'` e o código de falha `' '` devem ser definidos antes da chamada (linhas 780–808).

- **`SYNCONRETURN` no link para CREACC**
  - O `EXEC CICS LINK` para `CREACC` traz a opção `SYNCONRETURN`, que exige que `CREACC` confirme (commit) qualquer syncpoint antes de devolver o controle. Essa é uma restrição de sequenciamento transacional que garante que as atualizações de `CREACC` sejam confirmadas atomicamente em relação ao link (linha 807).

- **Verificação de RESP do CICS imediatamente após cada comando CICS**
  - Após cada comando `EXEC CICS` (`RECEIVE MAP`, `SEND MAP`, `LINK`, `RETURN`, `SEND TEXT`), o programa testa `WS-CICS-RESP` em relação a `DFHRESP(NORMAL)`. Uma resposta diferente de normal aciona o caminho de abend antes de qualquer lógica subsequente ser executada.

---

### 7.5 Restrições de Tratamento de Erros e Abend

- **Código de abend fixo `'HBNK'`**
  - Todos os términos anormais emitem `EXEC CICS ABEND ABCODE('HBNK') NODUMP`. O código de abend fixo de quatro caracteres e a supressão do dump são restrições rígidas sobre como as falhas são reportadas (linhas 1318–1321).

- **O caminho de abend é irreversível depois de iniciado**
  - `PERFORM ABEND-THIS-TASK` sempre termina em `EXEC CICS ABEND`. Não há retorno dessa seção, portanto qualquer falha de comando CICS encerra a tarefa permanentemente.

- **O tratador de abend deve existir**
  - Antes de emitir o ABEND do CICS, o programa faz um link para `ABNDPROC` (mantido em `WS-ABEND-PGM`) para registrar informações de diagnóstico. O programa presume que `ABNDPROC` esteja disponível na biblioteca de programas do CICS.

---

### 7.6 Restrições dos Campos de Saída

- **Precisão de exibição da taxa de juros**
  - A taxa de juros é formatada por meio de `INTRT-PIC9 PIC 9999.99` antes de ser movida para o campo de saída `INTRTO`, o que restringe o valor exibido a exatamente quatro dígitos inteiros e duas casas decimais (linhas 993–994).

- **Formato de exibição dos saldos**
  - Os saldos disponível e atual são editados por meio de `AVAILABLE-BALANCE-DISPLAY PIC +9(10).99` e `ACTUAL-BALANCE-DISPLAY PIC +9(10).99` antes da exibição. Isso restringe os saldos exibíveis à faixa de ±9.999.999.999,99 (linhas 121–122, 984–987).

- **Decomposição da exibição de datas**
  - Os valores de 8 dígitos `SUBPGM-OPENED`, `SUBPGM-NEXT-STMT-DT` e `SUBPGM-LAST-STMT-DT` (formato `DDMMYYYY`) são divididos por deslocamentos fixos de substring (1:2 para o dia, 3:2 para o mês, 5:4 para o ano) antes de serem colocados na tela de confirmação. Qualquer desvio desse layout exato no valor retornado pelo subprograma corromperia a data exibida (linhas 975–983).

---

## 8. Error Handling

### 8.1 Tratamento de Erros de Entrada de Tela e Validação de Dados

- Tratamento de Identificador de Atenção (AID) e Tecla Inválida
  - Acionado na avaliação de controle principal quando o usuário do terminal pressiona uma tecla não reconhecida ou não suportada, em vez das teclas de função esperadas.
  - Implementado capturando todos os identificadores de atenção não tratados no ramo `WHEN OTHER` da avaliação de `EIBAID`, preenchendo uma mensagem de erro que indica que uma tecla inválida foi pressionada, ativando a transmissão do mapa somente com dados (data-only) com um alarme sonoro no terminal e enviando o mapa de volta ao usuário.

- Validação do Número do Cliente
  - Acionada na seção de edição de entrada, quando o campo de número do cliente recebido do mapa BMS é inspecionado.
  - Implementada fazendo a desedição do campo de entrada e avaliando se o tamanho é menor que um, se o campo contém os caracteres de máscara padrão de sublinhado ou se o conteúdo não é numérico. Se qualquer verificação falhar, uma mensagem de erro descritiva é colocada no campo de mensagem de saída, o indicador de validação é marcado como inválido, a posição do cursor é definida no campo de número do cliente por meio da atribuição de menos um ao seu atributo de tamanho, e a execução ignora as validações seguintes.

- Validação do Tipo de Conta
  - Acionada quando o tipo de conta informado é verificado em relação às categorias de contas bancárias suportadas.
  - Implementada verificando se o campo está preenchido e se não é composto apenas por caracteres de máscara padrão. Uma instrução de avaliação (evaluate) compara o valor informado com os nomes de contas suportados (ISA, CURRENT, LOAN, SAVING, MORTGAGE), em maiúsculas e minúsculas, normalizando entradas válidas em minúsculas ou com máscara para o formato padrão em maiúsculas. Se um tipo de conta não suportado for detectado, é preenchida uma mensagem informativa listando os tipos válidos, o indicador de validação é sinalizado como inválido, o atributo do campo é modificado para posicionar o cursor e a edição seguinte é encerrada.

- Verificações de Formato e Intervalo da Taxa de Juros
  - Acionadas quando a taxa de juros informada na tela é validada, antes de sua conversão para um valor computacional de ponto flutuante.
  - Implementadas por meio de uma sequência de inspeções e avaliações de limites:
    - Verifica se um tamanho para a taxa de juros foi informado; caso contrário, sinaliza um erro.
    - Inspeciona as representações em cadeia não numéricas para validar os caracteres permitidos (dígitos, pontos decimais, sinais e espaços).
    - Contabiliza os pontos decimais para garantir que não haja mais de um ponto decimal.
    - Verifica os caracteres após o ponto decimal para impor o máximo de duas casas decimais.
    - Converte o texto em valor numérico e verifica as condições de limite, garantindo que o valor seja zero ou positivo e que não exceda a taxa máxima permitida de 9999.99%.
    - Em qualquer violação, uma mensagem específica ao usuário é formatada, o indicador de validação de dados é definido como inválido, o tamanho do campo é definido como menos um para posicionar o cursor e a edição salta para o final da seção.

- Validação e Valor Padrão do Limite de Cheque Especial (Overdraft)
  - Acionada durante o exame do campo de entrada do limite de cheque especial.
  - Implementada invertendo a cadeia e contabilizando os espaços iniciais para eliminar os espaços finais, depois contabilizando os dígitos numéricos para confirmar que todos os caracteres são inteiros positivos numéricos. Se for inválido, uma mensagem de erro é emitida e o posicionamento do cursor é sinalizado. Se o campo de cheque especial for omitido, deixado em branco ou contiver os caracteres de máscara, a lógica de recuperação define o limite de cheque especial como zero. Um teste numérico final garante que qualquer entrada não vazia contenha apenas números válidos.

- Verificação Geral de Dados Obrigatórios Ausentes
  - Acionada ao final da edição dos dados de entrada.
  - Implementada verificando se os tamanhos mínimos do número do cliente e do tipo de conta permanecem positivos. Se campos obrigatórios estiverem ausentes, uma mensagem de erro informando que os dados esperados estão ausentes é movida para a tela e o indicador de validação é marcado como inválido.

### 8.2 Tratamento de Erros da Interface do Subprograma e da Lógica de Negócio

- Verificação de Linkage e Execução do Subprograma de Criação de Conta
  - Acionada após o link com o subprograma de criação de conta `CREACC` por meio de um bloco de comunicação de parâmetros.
  - Implementada verificando o indicador de sucesso do subprograma. Se o subprograma retornar um indicador de falha, o programa limpa o campo de mensagem do mapa, redefine o indicador de validação e avalia o código de falha específico retornado pelo subprograma.

- Mapeamento do Código de Falha do Subprograma e Notificação ao Usuário
  - Acionado quando o subprograma de criação de conta encontra erros de negócio, de segurança ou de armazenamento de dados.
  - Implementado por meio de uma avaliação (evaluate) do código de falha retornado, para exibir mensagens de diagnóstico personalizadas:
    - Código '1': O número do cliente não existe.
    - Código '2': Os dados do cliente não podem ser acessados.
    - Código '3': Falha na criação do registro da conta devido à impossibilidade de efetuar o enqueue do controle de números de conta.
    - Código '4': Impossibilidade de incrementar o controle de números de conta.
    - Código '5': Impossibilidade de restaurar o controle de números de conta.
    - Código '6': Impossibilidade de gravar no armazenamento de dados de contas.
    - Código '7': Impossibilidade de inserir na estrutura de contas.
    - Código '8': Existem contas demais para o cliente.
    - Código '9': Impossibilidade de contar as contas existentes.
    - Código 'A': Tipo de conta não suportado identificado pelo subprograma.
    - Código 'S': Usuário não autorizado a realizar a operação.
    - Código 'X': Verificação de segurança indisponível, solicitando que se entre em contato com o suporte técnico.
    - Padrão (`WHEN OTHER`): Notificação genérica de que a conta não foi criada.

### 8.3 Tratamento de Erros de Comandos e Infraestrutura do CICS

- Verificação Padronizada dos Códigos de Resposta do CICS
  - Acionada após a execução de cada comando CICS, incluindo operações de E/S de terminal (`RECEIVE MAP`, `SEND MAP`, `SEND TEXT`), linkage entre programas (`LINK PROGRAM`) e gerenciamento de sessão pseudoconversacional (`RETURN`).
  - Implementada especificando os parâmetros explícitos `RESP` e `RESP2` em cada comando CICS e testando imediatamente se a resposta é igual à condição normal (`DFHRESP(NORMAL)`).

- Construção Centralizada do Registro de Abend e Log de Diagnóstico
  - Acionada sempre que um comando CICS produz um código de resposta anormal.
  - Implementada montando informações abrangentes de diagnóstico de execução em um registro de abend estruturado:
    - Captura os códigos de resposta primário e secundário exatos do CICS.
    - Consulta o Identificador de Aplicação do CICS (`APPLID`) e o nome do programa atual por meio de `EXEC CICS ASSIGN`.
    - Captura o número da tarefa e o identificador da transação a partir do Execute Interface Block (`EIBTASKN`, `EIBTRNID`).
    - Obtém os detalhes de data e hora por meio de `EXEC CICS ASKTIME` e `EXEC CICS FORMATTIME`, em campos estruturados de data e hora.
    - Constrói uma cadeia de texto descritivo livre contendo a seção do procedimento específico, a descrição do comando e os códigos de resposta formatados.

- Linkage do Tratador de Abend Externo e Encerramento da Tarefa
  - Acionados como etapa final na sequência de tratamento de resposta anormal do CICS.
  - Implementados invocando o programa externo de tratamento de abend `ABNDPROC` por meio de `EXEC CICS LINK`, passando o registro de abend preenchido na área de comunicação, emitindo as informações de falha por meio de uma instrução display e executando o comando `EXEC CICS ABEND` com um código de abend de aplicação (`HBNK`) e sem solicitação de dump, para encerrar a tarefa com segurança.

## 9. Examples

### 9.1 Exemplo 1: Criação de conta bem-sucedida

**Entrada (campos de tela após ENTER):**

| Campo | Valor |
|---|---|
| Customer Number | `0000000123` |
| Account Type | `saving` |
| Interest Rate | `2.5` |
| Overdraft Limit | `500` |

O CREACC retorna `SUBPGM-SUCCESS` diferente de `'N'`. Neste exemplo, ele atribui o sort code `987654`, o número de conta `00000042` e saldos iguais a 0.

**Saída esperada (tela):**
- Mensagem: `The Account has been successfully created`
- Número do cliente `0000000123` e tipo de conta `SAVING` (normalizado para maiúsculas)
- Taxa de juros `0002.50` e limite de cheque especial `00000500`
- Sort code, número de conta, data de abertura, data do próximo extrato e data do último extrato, todos obtidos da resposta do CREACC
- Saldo disponível e saldo real `+0000000000.00`
- O mapa é reenviado com a opção de alarme.

**Explicação:** O `EDIT-DATA` aceita o número do cliente como numérico. Ele normaliza `saving` para `SAVING  `. Ele aceita `2.5` como uma taxa válida com um ponto decimal e no máximo duas casas decimais. `NUMVAL` converte o valor para 2.50, que está entre 0 e 9999.99. O limite de cheque especial é numérico. `VALID-DATA` permanece `'Y'`, portanto o `CRE-ACC-DATA` constrói o `SUBPGM-PARMS` com o eyecatcher `ACCT`, `SUBPGM-SUCCESS='N'` e chave, datas e saldos zerados. Em seguida, ele executa o LINK para o `CREACC`. Em caso de sucesso, os campos de resposta são copiados para o mapa de saída. A `WS-COMM-AREA` é então preenchida e o programa retorna com `TRANSID('OCAC')`.

### 9.2 Exemplo 2: Falha de validação (tipo de conta inválido)

**Entrada:**

| Campo | Valor |
|---|---|
| Customer Number | `0000000123` |
| Account Type | `GOLD` |
| Interest Rate | `2.5` |
| Overdraft Limit | `0` |

**Saída esperada:**
- Mensagem: `Account Type should be ISA,CURRENT,LOAN,SAVING or MORTGAGE`
- O cursor é posicionado no campo do tipo de conta (`ACCTYPL = -1`).
- O CREACC **não** é chamado, e nenhum detalhe da conta é exibido.

**Explicação:** O tipo de conta `GOLD` não corresponde a nenhum dos valores aceitos no `EVALUATE ACCTYPI`. O ramo `WHEN OTHER` define a mensagem, define `VALID-DATA-SW` como `'N'` e salta para `ED999`. O `PROCESS-MAP` ignora o `CRE-ACC-DATA` porque `VALID-DATA` é falso. Ele então reenvia o mapa com o alarme.

### 9.3 Exemplo 3: Taxa de juros rejeitada por excesso de casas decimais

**Entrada:**

| Campo | Valor |
|---|---|
| Customer Number | `0000000123` |
| Account Type | `CURRENT` |
| Interest Rate | `1.234` |
| Overdraft Limit | blank |

**Saída esperada:**
- Mensagem: `Only up to two decimal places are supported`
- O cursor é posicionado no campo da taxa de juros.

**Explicação:** `1.234` contém apenas caracteres válidos e um único ponto decimal. No entanto, `INSPECT … CHARACTERS AFTER '.'` conta três caracteres após o ponto, e todos os três são dígitos. Como isso é mais do que 2, a validação falha.

### 9.4 Exemplo 4: Criação recusada pelo CREACC (cliente não encontrado)

**Entrada:**

| Campo | Valor |
|---|---|
| Customer Number | `9999999999` |
| Account Type | `ISA` |
| Interest Rate | `1` |
| Overdraft Limit | blank |

O CREACC retorna `SUBPGM-SUCCESS='N'` e `SUBPGM-FAIL-CODE='1'`.

**Saída esperada:**
- Mensagem: `The supplied customer number does not exist.`
- Os valores inseridos são retornados: cliente `9999999999`, tipo `ISA`, taxa `0001.00`, limite de cheque especial `00000000`.
- O número da conta, as datas e os saldos não são preenchidos.

**Explicação:** A entrada passa pela validação, e um limite de cheque especial em branco é tratado como zero. Após o LINK, `SUBPGM-SUCCESS = 'N'`, portanto o programa avalia `SUBPGM-FAIL-CODE`. O código `'1'` seleciona a mensagem "customer does not exist". Outros códigos selecionam suas próprias mensagens: `'S'` resulta em "not authorised" e `'A'` resulta em "account type unsupported".

### 9.5 Exemplo 5: Teclas de navegação

| Ação | Resultado |
|---|---|
| Transação iniciada sem COMMAREA (`EIBCALEN = 0`) | Um mapa em branco é enviado com `ERASE`, e o cursor é posicionado no número do cliente. |
| PF3 | O programa retorna imediatamente para a transação `OMEN` (menu principal). |
| PF12 | `Session Ended` é enviado e a transação é encerrada. |
| CLEAR | A tela é limpa e a transação é encerrada. |
| Qualquer outra tecla (por exemplo PF5) | A mensagem `Invalid key pressed.` é exibida com um alarme. |

---

Generated by IBM Bob Premium Package for Z
