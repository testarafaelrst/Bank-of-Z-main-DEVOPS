## Table of Contents

- [1. Purpose](#1-purpose)
- [2. Inputs](#2-inputs)
- [3. Outputs](#3-outputs)
- [4. Processing Logic](#4-processing-logic)
- [5. Paragraphs](#5-paragraphs)
- [6. Dependencies](#6-dependencies)
- [7. Constraints](#7-constraints)
- [8. Error Handling](#8-error-handling)
  - [8.1 Validação de entrada e de teclas](#81-validação-de-entrada-e-de-teclas)
  - [8.2 Condições recuperáveis e lógica de fallback](#82-condições-recuperáveis-e-lógica-de-fallback)
  - [8.3 Verificação de código de resposta do CICS (RESP/RESP2)](#83-verificação-de-código-de-resposta-do-cics-respresp2)
  - [8.4 Diagnóstico e registro centralizados de abend](#84-diagnóstico-e-registro-centralizados-de-abend)
  - [8.5 Término e notificação de task](#85-término-e-notificação-de-task)
  - [8.6 Recurso de depuração (Debug aid)](#86-recurso-de-depuração-debug-aid)
- [9. Examples](#9-examples)
  - [9.1 Exemplo 1: Primeira entrada no menu (sem COMMAREA)](#91-exemplo-1-primeira-entrada-no-menu-sem-commarea)
  - [9.2 Exemplo 2: Opção válida selecionada (ENTER com `ACTIONI = '3'`)](#92-exemplo-2-opção-válida-selecionada-enter-com-actioni--3)
  - [9.3 Exemplo 3: Opção inválida (ENTER com `ACTIONI = '9'`)](#93-exemplo-3-opção-inválida-enter-com-actioni--9)
  - [9.4 Exemplo 4: PF3 ou PF12 pressionado (fim da sessão)](#94-exemplo-4-pf3-ou-pf12-pressionado-fim-da-sessão)
  - [9.5 Exemplo 5: Outras teclas](#95-exemplo-5-outras-teclas)
  - [9.6 Exemplo 6: Caminho de falha](#96-exemplo-6-caminho-de-falha)

## 1. Purpose

`BNKMENU` é o programa de menu principal da aplicação CICS BMS do Bank-of-Z. É o primeiro programa que a aplicação inicia. Ele exibe a tela de menu `BNK1ME` do mapset `BNK1MAI`. O usuário escolhe uma destas opções:

- 1: exibir detalhes do cliente.
- 2: exibir detalhes da conta.
- 3: criar um cliente.
- 4: criar uma conta.
- 5: atualizar uma conta.
- 6: creditar ou debitar fundos.
- 7: transferir fundos.
- A: buscar as contas de um cliente.

O programa verifica se a entrada é um desses valores. Se não for, ele exibe novamente a tela com uma mensagem de erro e um alarme sonoro. Se for válida, o programa transfere o controle diretamente para a transação bancária correspondente: `ODCS`, `ODAC`, `OCCS`, `OCAC`, `OUAC`, `OCRA`, `OTFN` ou `OCCA`.

Ele também gerencia as teclas do terminal:

- **PF3 ou PF12:** mostra uma mensagem "Session Ended" e encerra a sessão.
- **CLEAR:** limpa a tela e encerra a sessão.
- **Teclas PA:** ignoradas.
- **Qualquer outra tecla:** mostra uma mensagem "Invalid key pressed".

O menu é executado de forma pseudoconversacional. Ele mantém uma área de comunicação de um byte e retorna para o seu próprio ID de transação, `OMEN`, para aguardar a próxima entrada. Se uma operação CICS falhar, como um send, receive ou return, o programa cria um registro de diagnóstico. O registro contém os códigos de resposta, `applid`, número da tarefa, ID da transação, nome do programa, data e hora, e uma descrição da falha. O programa passa este registro para o manipulador de abend central `ABNDPROC` e, em seguida, gera um abend na tarefa.

## 2. Inputs

- **Terminal e entrada do usuário (mapa BMS `BNK1ME` no mapset `BNK1MAI`)**
  - `BNK1MEI`: a estrutura do mapa de entrada que o `EXEC CICS RECEIVE MAP` preenche a partir da tela do terminal.
    - `ACTIONI`: a opção de menu digitada pelo usuário. O programa aceita `1` a `7` ou `A`. Cada valor seleciona uma transação:
      - `1`: exibir detalhes do cliente (`ODCS`).
      - `2`: exibir detalhes da conta (`ODAC`).
      - `3`: criar um cliente (`OCCS`).
      - `4`: criar uma conta (`OCAC`).
      - `5`: atualizar uma conta (`OUAC`).
      - `6`: creditar ou debitar fundos (`OCRA`).
      - `7`: transferir fundos (`OTFN`).
      - `A`: consultar as contas de um cliente (`OCCA`).
    - `ACTIONL`: o campo de comprimento e posicionamento do cursor no mapa. O programa define seu valor como -1 para posicionar o cursor no campo de ação.
  - O programa valida `ACTIONI` e copia um valor válido em `ACTION-ALPHA`.

- **Tecla de atenção pressionada pelo usuário (CICS Execute Interface Block, EIB)**
  - `EIBAID`: identifica a tecla que acionou a tarefa. O programa o compara com as constantes do copybook `DFHAID`.
    - `DFHENTER`: valida e processa a seleção do menu.
    - `DFHPF3` e `DFHPF12`: enviam a mensagem "Session Ended" e encerram a sessão.
    - `DFHCLEAR`: limpa a tela e retorna.
    - `DFHPA1`, `DFHPA2` e `DFHPA3`: ignorados.
    - Qualquer outra tecla: exibe a mensagem "Invalid key pressed." com um alarme.

- **Parâmetros de invocação do programa**
  - `DFHCOMMAREA` (1 byte, Linkage Section): a área de comunicação passada de volta pelo `RETURN TRANSID('OMEN')` pseudo-conversacional anterior. Seu conteúdo não é utilizado. Apenas sua presença é relevante.
  - `EIBCALEN`: o comprimento da área de comunicação. Um valor zero indica a primeira entrada, fazendo com que o programa envie o mapa de menu vazio. Um valor diferente de zero indica um retorno de uma interação anterior.

- **Ambiente CICS e contexto de execução**
  - `EIBRESP` e `EIBRESP2`: os códigos de resposta CICS do último comando com falha. Eles são registrados nas informações de abend.
  - `EIBTASKN`: o número da tarefa, utilizado como parte da chave do registro de abend.
  - `EIBTRNID`: o identificador de transação, registrado em `ABND-TRANID`.
  - `ASSIGN APPLID`: o identificador da aplicação CICS, armazenado em `ABND-APPLID`.
  - `ASSIGN PROGRAM`: o nome do programa em execução, armazenado em `ABND-PROGRAM`.
  - `WS-CICS-RESP` e `WS-CICS-RESP2`: os códigos de resposta retornados pelos comandos `RECEIVE MAP`, `SEND MAP`, `SEND TEXT` e `RETURN`. O programa os utiliza para detectar erros como `MAPFAIL`.
  - A data e hora do sistema, usadas para construir `WS-ORIG-DATE`, `WS-TIME-NOW` e `WS-U-TIME` em `POPULATE-TIME-DATE`. Essa rotina está fora da parte do fonte que foi lida.

- **Copybooks e definições estáticas**
  - `BNK1MAI`: o layout simbólico do mapa para as áreas de mapa de entrada e saída.
  - `DFHAID`: as constantes de identificador de atenção fornecidas pela IBM.
  - `ABNDINFO`: o layout do registro de abend, incorporado como `ABNDINFO-REC`.

- **Fontes de dados externas**
  - O programa não lê arquivos, bancos de dados, filas de mensagens, variáveis de ambiente ou APIs diretamente.

## 3. Outputs

- **Saída de tela (mapa BMS `BNK1ME` no mapset `BNK1MAI`, enviado para o terminal)**
  - **Área de saída do mapa `BNK1MEO`**
    - É a área de dados para todo SEND MAP.
    - É limpa para LOW-VALUES antes de cada envio.
  - **Posicionamento do cursor**
    - `ACTIONL` é definido como -1 para que o cursor fique posicionado no campo de entrada de ação.
  - **Campo de mensagem `MESSAGEO`**
    - Exibe `You must enter a valid value (1-7 or A).` quando a opção informada não for de 1 a 7 ou A.
    - Exibe `Invalid key pressed.` quando uma tecla AID não suportada é utilizada.
    - Permanece vazio na primeira exibição.
  - **Modo de envio (`SEND-FLAG`)**
    - `SEND-ERASE` envia o mapa com ERASE e FREEKB. É utilizado na primeira entrada (`EIBCALEN = 0`) e após um MAPFAIL no receive.
    - `SEND-DATAONLY` envia apenas os dados com DATAONLY e FREEKB. A rotina de envio o trata, mas o fluxo principal nunca o define.
    - `SEND-DATAONLY-ALARM` envia os dados com DATAONLY, ALARM e FREEKB. É utilizado para entrada inválida, tecla inválida e na reexibição após o processamento da opção.
  - **Texto de encerramento**
    - `END-OF-SESSION-MESSAGE` ("Session Ended") é enviado com SEND TEXT ERASE FREEKB quando PF3 ou PF12 é pressionado.
  - **Tratamento da tecla CLEAR**
    - SEND CONTROL ERASE FREEKB limpa a tela e, em seguida, a tarefa retorna.

- **Controle de transação e valores de retorno**
  - **Retorno pseudoconversacional**
    - RETURN TRANSID('OMEN') com `COMMUNICATION-AREA` (tamanho 1) reativa a transação de menu após cada interação.
    - `COMMUNICATION-AREA` transporta o estado da sessão entre as interações.
    - `WS-CICS-RESP` e `WS-CICS-RESP2` capturam o resultado deste RETURN.
  - **Roteamento de opções do menu (RETURN TRANSID ... IMMEDIATE)**
    - Cada opção válida transfere o controle para outra transação. `ACTION-ALPHA` armazena a opção validada, e `VALID-DATA-SW` / `VALID-DATA` controlam o roteamento.
    - A opção 1 inicia `ODCS` (exibir cliente).
    - A opção 2 inicia `ODAC` (exibir conta).
    - A opção 3 inicia `OCCS` (criar cliente).
    - A opção 4 inicia `OCAC` (criar conta).
    - A opção 5 inicia `OUAC` (atualizar conta).
    - A opção 6 inicia `OCRA` (creditar/debitar fundos).
    - A opção 7 inicia `OTFN` (transferir fundos).
    - A opção A inicia `OCCA` (consultar contas de um cliente).
  - **Encerramento da sessão**
    - Um CICS RETURN simples encerra a tarefa após a mensagem de encerramento (PF3/PF12) ou após a tecla CLEAR.
  - **Resultado da validação**
    - `VALID-DATA-SW` é definido como 'N' para uma opção inválida. O programa então reexibe o menu com a mensagem de erro e o alarme.

- **Saídas de erro e abend**
  - **Registro de informações de abend `ABNDINFO-REC`**
    - É passado via COMMAREA para o programa centralizado de tratamento de abend nomeado em `WS-ABEND-PGM` ('ABNDPROC') através de EXEC CICS LINK.
    - O link é executado quando uma chamada CICS falha: RETURN TRANSID, RECEIVE MAP (diferente de MAPFAIL), SEND MAP, SEND TEXT ou o RETURN de roteamento de opções.
    - **Campos de identificação**
      - `ABND-APPLID` provém de ASSIGN APPLID.
      - `ABND-TRANID` provém de `EIBTRNID`.
      - `ABND-PROGRAM` provém de ASSIGN PROGRAM.
      - `ABND-TASKNO-KEY` provém de `EIBTASKN`.
      - `ABND-CODE` é definido como 'HBNK'.
    - **Campos de temporização**
      - `ABND-UTIME-KEY` provém de `WS-U-TIME`, definido por ASKTIME.
      - `ABND-DATE` provém de `WS-ORIG-DATE`, definido por FORMATTIME no formato DD/MM/YYYY.
      - `ABND-TIME` é construído como HH:MM:MM. O valor dos minutos é utilizado duas vezes, de modo que a posição dos segundos repete os minutos.
    - **Campos de diagnóstico**
      - `ABND-RESPCODE` e `ABND-RESP2CODE` provêm de `EIBRESP` e `EIBRESP2`.
      - `ABND-SQLCODE` é definido com zeros.
      - `ABND-FREEFORM` contém uma descrição textual da falha. Ele nomeia o parágrafo e a operação, como "RMM010 - RECEIVE MAP FAIL." ou "SMM010 - SEND MAP ERASE FAIL.". Ele termina com os valores de EIBRESP e RESP2.
  - **Mensagem de console/log**
    - `WS-FAIL-INFO` é gravado com DISPLAY.
    - `WS-FAIL-INFO` contém o nome do programa 'BNKMENU', `WS-CICS-FAIL-MSG`, `WS-CICS-RESP-DISP`, `WS-CICS-RESP2-DISP` e o texto "ABENDING TASK.".
  - **Abend da tarefa**
    - EXEC CICS ABEND ABCODE('HBNK') NODUMP encerra a tarefa de forma anormal após o registro de abend ser gravado e a mensagem ser exibida.

- **Valores de data e hora utilizados nas saídas**
  - `WS-ORIG-DATE` e o grupo `WS-TIME-NOW` são preenchidos por POPULATE-TIME-DATE através de ASKTIME e FORMATTIME.
  - Eles alimentam apenas o registro de abend.

## 4. Processing Logic

- **Função do programa e fluxo geral**
  - BNKMENU é o menu de entrada de uma aplicação bancária CICS pseudoconversacional. Ele exibe o mapa BNK1ME do mapset BNK1MAI, lê a opção de menu escolhida pelo usuário e a valida. Em seguida, direciona o usuário para outra transação.
  - A cada execução, ele exibe ou atualiza o menu, ou transfere o controle para outra transação. Quando permanece no menu, devolve o controle ao CICS sob a transação OMEN com uma COMMUNICATION-AREA de 1 byte.
  - O tamanho da commarea determina a lógica de primeira execução. EIBCALEN = 0 significa um início novo. Um tamanho diferente de zero significa que o programa está sendo reentrado após uma interação de tela.

- **Lógica de controle principal (A010 – despacho por tecla de atenção)**
  - Um EVALUATE TRUE testa o estado da chamada e o identificador de atenção (EIBAID), nesta ordem:
    - **Primeira entrada (EIBCALEN = ZERO):**
      - Define o mapa de saída BNK1MEO como LOW-VALUE e define o campo de posição do cursor ACTIONL como -1.
      - Define SEND-ERASE e executa PERFORM de SEND-MAP, que exibe um menu limpo.
    - **PA1, PA2 ou PA3 pressionada:** CONTINUE. Nada é processado, e o programa vai direto para o RETURN final.
    - **PF3 ou PF12 pressionada (saída):**
      - Executa PERFORM de SEND-TERMINATION-MSG, que envia o texto "Session Ended".
      - Emite EXEC CICS RETURN sem TRANSID, o que encerra a conversação.
    - **CLEAR pressionada:**
      - Emite CICS SEND CONTROL ERASE FREEKB para limpar a tela e destravar o teclado.
      - Emite CICS RETURN, o que encerra a conversação.
    - **ENTER pressionada:** Executa PERFORM de PROCESS-MENU-MAP para tratar a seleção do usuário.
    - **Qualquer outra tecla:**
      - Define MESSAGEO como "Invalid key pressed."
      - Posiciona o cursor em ACTIONL, define SEND-DATAONLY-ALARM e executa PERFORM de SEND-MAP.
  - Após o EVALUATE, qualquer caminho que ainda não tenha encerrado a tarefa emite CICS RETURN TRANSID('OMEN') com COMMAREA(COMMUNICATION-AREA) e LENGTH(1). Isso rearma a transação de menu para a próxima entrada do usuário.
  - Se esse RETURN não retornar uma resposta NORMAL, o programa executa a rotina comum de tratamento de erros. O texto da falha é "A010 - RETURN TRANSID(MENU) FAIL".

- **Processamento da seleção do menu (PROCESS-MENU-MAP)**
  - Esta seção executa em sequência:
    - Executa PERFORM de RECEIVE-MENU-MAP para ler a entrada do usuário.
    - Executa PERFORM de EDIT-MENU-DATA para validá-la.
    - Executa PERFORM de INVOKE-OTHER-TXNS somente se VALID-DATA for verdadeiro.
    - Define SEND-DATAONLY-ALARM e executa PERFORM de SEND-MAP.
  - Quando uma escolha válida dispara uma troca de transação, o RETURN ... IMMEDIATE encerra esta tarefa, portanto o SEND-MAP final não é alcançado para opções válidas.
  - Se a entrada for inválida, o mapa somente com dados é reenviado com um alarme e a mensagem de validação.

- **Obtenção da entrada (RECEIVE-MENU-MAP)**
  - Emite CICS RECEIVE MAP('BNK1ME') MAPSET('BNK1MAI') INTO(BNK1MEI) com RESP e RESP2 capturados.
  - Se a resposta não for NORMAL, ele se ramifica de acordo com o valor de RESP:
    - **MAPFAIL (o usuário pressionou Enter sem informar dados):**
      - Limpa BNK1MEO e posiciona o cursor em ACTIONL.
      - Define SEND-ERASE e executa PERFORM de SEND-MAP para redesenhar um menu em branco.
    - **Qualquer outro erro:** Executa a rotina comum de tratamento de erros com o texto "RMM010 - RECEIVE MAP FAIL".

- **Validação (EDIT-MENU-DATA)**
  - ACTIONI, a opção informada, é comparada com os valores permitidos '1', '2', '3', '4', '5', '6', '7' e 'A'.
  - **Se o valor não for permitido:**
    - Move espaços para MESSAGEO e, em seguida, "You must enter a valid value (1-7 or A)."
    - Define VALID-DATA-SW como 'N'.
  - **Se o valor for permitido:** Copia ACTIONI para ACTION-ALPHA (ACTION-CHAR).
  - VALID-DATA-SW começa como 'Y', e o nível 88 VALID-DATA é verdadeiro somente enquanto ele for 'Y'.

- **Roteamento de transações (INVOKE-OTHER-TXNS)**
  - Uma série de testes IF independentes sobre ACTIONI emite CICS RETURN TRANSID(...) IMMEDIATE com RESP e RESP2. Não usa LINK nem XCTL. A transação de destino é iniciada assim que esta tarefa termina.
  - O mapeamento de opção para transação é:
    - 1: ODCS, exibir detalhes do cliente
    - 2: ODAC, exibir detalhes da conta
    - 3: OCCS, criar um cliente
    - 4: OCAC, criar uma conta
    - 5: OUAC, atualizar uma conta
    - 6: OCRA, creditar ou debitar fundos em uma conta
    - 7: OTFN, transferir fundos entre contas
    - A: OCCA, consultar as contas de um determinado cliente
  - Se um RETURN IMMEDIATE não retornar uma resposta NORMAL, a rotina comum de tratamento de erros é executada. O texto da falha nomeia a transação de destino, por exemplo "IOT010 - RETURN TRANSID(ODCS) FAIL".

- **Saída de tela (SEND-MAP)**
  - Os nomes de condição de SEND-FLAG selecionam o tipo de CICS SEND MAP('BNK1ME') MAPSET('BNK1MAI') FROM(BNK1MEO). Cada variante usa FREEKB, e cada uma captura RESP e RESP2.
    - **SEND-ERASE:**
      - Envia o mapa com ERASE.
      - Uma falha é reportada como "SMM010 - SEND MAP ERASE FAIL".
      - Em seguida, o controle salta para SMM999 (GO TO SMM999).
    - **SEND-DATAONLY:**
      - Envia somente os campos de dados (DATAONLY).
      - Uma falha é reportada como "SMM010 - SEND MAP DATAONLY FAIL".
      - Em seguida, o controle salta para SMM999 (GO TO SMM999).
    - **SEND-DATAONLY-ALARM:**
      - Envia somente os dados e aciona o alarme do terminal (DATAONLY mais ALARM).
      - Uma falha é reportada como "SMM010 - SEND MAP DATAONLY ALARM FAIL".
  - Cada caminho de envio verifica WS-CICS-RESP em relação a DFHRESP(NORMAL) antes de continuar.

- **Mensagem de encerramento de sessão (SEND-TERMINATION-MSG)**
  - Emite CICS SEND TEXT FROM(END-OF-SESSION-MESSAGE) ERASE FREEKB com RESP e RESP2.
  - Uma falha é reportada como "STM010 - SEND TEXT FAIL".

- **Tratamento de erros e abend (padrão repetido após cada chamada CICS com falha)**
  - Toda chamada CICS com falha executa os mesmos passos, com textos de falha diferentes:
    - Inicializa ABNDINFO-REC.
    - Move EIBRESP e EIBRESP2 para ABND-RESPCODE e ABND-RESP2CODE.
    - Emite CICS ASSIGN APPLID(ABND-APPLID).
    - Move EIBTASKN para ABND-TASKNO-KEY e EIBTRNID para ABND-TRANID.
    - Executa PERFORM de POPULATE-TIME-DATE.
    - Move WS-ORIG-DATE para ABND-DATE.
    - Usa STRING para montar ABND-TIME no formato HH:MM:SS. O código move o campo de minutos (WS-TIME-NOW-GRP-MM) também para a posição dos segundos, de modo que a parte dos segundos repete os minutos.
    - Move WS-U-TIME para ABND-UTIME-KEY e define ABND-CODE como 'HBNK'.
    - Emite CICS ASSIGN PROGRAM(ABND-PROGRAM).
    - Define ABND-SQLCODE como zeros.
    - Usa STRING para montar ABND-FREEFORM a partir do texto de localização mais os valores de EIBRESP e RESP2.
    - Emite CICS LINK PROGRAM(WS-ABEND-PGM) com COMMAREA(ABNDINFO-REC). WS-ABEND-PGM é 'ABNDPROC', que grava o registro de diagnóstico.
    - Inicializa WS-FAIL-INFO, preenche WS-CICS-FAIL-MSG e move WS-CICS-RESP e WS-CICS-RESP2 para os campos de exibição.
    - Executa PERFORM de ABEND-THIS-TASK.
  - **ABEND-THIS-TASK:** Executa DISPLAY de WS-FAIL-INFO e, em seguida, emite CICS ABEND ABCODE('HBNK') NODUMP para encerrar a tarefa de forma anormal.

- **Obtenção de data e hora (POPULATE-TIME-DATE)**
  - Emite CICS ASKTIME ABSTIME(WS-U-TIME) para obter o horário absoluto atual.
  - Emite CICS FORMATTIME ABSTIME(WS-U-TIME) DDMMYYYY(WS-ORIG-DATE) TIME(WS-TIME-NOW) DATESEP. Isso produz uma data no formato DD/MM/YYYY e uma hora no formato HHMMSS. WS-ORIG-DATE-GRP e WS-TIME-NOW-GRP redefinem esses campos para que as partes de dia, mês, ano, hora, minuto e segundo possam ser lidas separadamente.
  - Somente a rotina de tratamento de erros usa esta seção.

- **Interações com sistemas externos**
  - **E/S de terminal BMS:** RECEIVE MAP, SEND MAP, SEND TEXT e SEND CONTROL.
  - **Controle de transações CICS:** RETURN TRANSID (com ou sem IMMEDIATE), RETURN, LINK para ABNDPROC, ASSIGN, ASKTIME, FORMATTIME e ABEND.
  - O programa não usa arquivos, bancos de dados nem chamadas MQ.

## 5. Paragraphs

**PREMIERE (A010 / A999)**
- Seção de entrada principal. Ela conduz o fluxo pseudo-conversacional da transação BANK MENU.
- Um EVALUATE TRUE testa o estado da tarefa e a tecla pressionada (EIBCALEN e EIBAID):
  - EIBCALEN = 0 significa primeira entrada. Limpa BNK1MEO para LOW-VALUE, define ACTIONL como -1 para posicionar o cursor, define SEND-ERASE e executa PERFORM em SEND-MAP.
  - PA1, PA2 ou PA3 não faz nada (CONTINUE).
  - PF3 ou PF12 executa PERFORM em SEND-TERMINATION-MSG e depois emite CICS RETURN sem TRANSID, o que encerra a sessão.
  - CLEAR emite CICS SEND CONTROL ERASE FREEKB e depois CICS RETURN.
  - ENTER executa PERFORM em PROCESS-MENU-MAP.
  - Qualquer outra tecla move 'Invalid key pressed.' para MESSAGEO, define SEND-DATAONLY-ALARM e executa PERFORM em SEND-MAP.
- Após o EVALUATE, emite CICS RETURN TRANSID('OMEN') com COMMAREA(COMMUNICATION-AREA), tamanho 1. Isso rearma a transação de menu para a próxima entrada do usuário.
- Verifica WS-CICS-RESP após o RETURN. Se a resposta não for NORMAL, monta o registro de abend:
  - Inicializa ABNDINFO-REC e move EIBRESP e EIBRESP2 para ele.
  - Usa CICS ASSIGN para APPLID e PROGRAM.
  - Move EIBTASKN e EIBTRNID para o registro de abend.
  - Executa PERFORM em POPULATE-TIME-DATE.
  - Monta ABND-TIME e ABND-FREEFORM com STRING.
  - Define ABND-CODE como 'HBNK'.
  - Emite CICS LINK para ABNDPROC (WS-ABEND-PGM) com ABNDINFO-REC como COMMAREA.
  - Preenche WS-FAIL-INFO e executa PERFORM em ABEND-THIS-TASK.
- Interações externas: CICS RETURN, ASSIGN e LINK. O programa chamado por LINK é o tratador central de abends.

**PROCESS-MENU-MAP (PMM010 / PMM999)**
- Trata a tecla ENTER.
- Executa PERFORM em RECEIVE-MENU-MAP e depois em EDIT-MENU-DATA.
- Se VALID-DATA for verdadeiro, executa PERFORM em INVOKE-OTHER-TXNS.
- Em seguida, define SEND-DATAONLY-ALARM e executa PERFORM em SEND-MAP. Esse ponto só é alcançado quando a validação falhou ou a troca de transação não ocorreu. Assim, o usuário vê a mensagem com o alarme.
- Não tem E/S externa direta. Delega o trabalho às outras seções.

**RECEIVE-MENU-MAP (RMM010 / RMM999)**
- Lê a entrada do usuário no terminal 3270 com CICS RECEIVE MAP('BNK1ME') MAPSET('BNK1MAI') INTO(BNK1MEI), com RESP e RESP2.
- Fluxo de controle:
  - Se a resposta não for NORMAL e for MAPFAIL, o usuário não enviou dados. Limpa BNK1MEO, posiciona o cursor, define SEND-ERASE e executa PERFORM em SEND-MAP.
  - Se a resposta for qualquer outro valor diferente de NORMAL, monta ABNDINFO-REC. O texto livre é 'RMM010 - RECEIVE MAP FAIL.' mais os códigos do EIB. Obtém APPLID, PROGRAM, número da tarefa, ID da transação, data e hora. Faz o LINK para ABNDPROC, preenche WS-FAIL-INFO e executa PERFORM em ABEND-THIS-TASK.
- Interações externas: entrada de mapa BMS, CICS ASSIGN, CICS LINK para o tratador de abends.

**EDIT-MENU-DATA (EMD010 / EMD999)**
- Valida o campo de opção do menu ACTIONI.
- Os valores válidos são '1' a '7' e 'A'.
- Se o valor não for válido, limpa MESSAGEO, move para ele 'You must enter a valid value (1-7 or A).' e define VALID-DATA-SW como 'N'.
- Se o valor for válido, move ACTIONI para ACTION-ALPHA.
- É uma validação puramente em memória, sem interação externa.

**INVOKE-OTHER-TXNS (IOT010 / IOT999)**
- Encaminha o usuário para a transação que corresponde à opção escolhida. Usa uma série de testes IF independentes sobre ACTIONI. Cada um emite CICS RETURN TRANSID(...) IMMEDIATE com RESP e RESP2, o que transfere o controle para a transação de destino sem esperar mais entrada:
  - '1' vai para ODCS (exibir detalhes do cliente).
  - '2' vai para ODAC (exibir detalhes da conta).
  - '3' vai para OCCS (criar um cliente).
  - '4' vai para OCAC (criar uma conta).
  - '5' vai para OUAC (atualizar uma conta).
  - '6' vai para OCRA (creditar ou debitar fundos).
  - '7' vai para OTFN (transferir fundos).
  - 'A' vai para OCCA (consultar as contas de um cliente).
- Se um RETURN retornar com resposta diferente de NORMAL, cada ramo usa o mesmo tratamento de erro:
  - Monta os diagnósticos de ABNDINFO-REC, incluindo APPLID, número da tarefa, ID da transação, data, hora, programa e uma mensagem como 'IOT010 - RETURN TRANSID(xxxx) FAIL.'
  - Faz o LINK para ABNDPROC.
  - Preenche WS-FAIL-INFO e executa PERFORM em ABEND-THIS-TASK.
- Interações externas: CICS RETURN IMMEDIATE para iniciar outras transações, CICS ASSIGN, CICS LINK para o tratador de abends.

**SEND-MAP (SMM010 / SMM999)**
- Envia o mapa BNK1ME a partir de BNK1MEO para o terminal. SEND-FLAG seleciona um dentre três modos:
  - SEND-ERASE envia o mapa com ERASE e FREEKB e depois executa GO TO SMM999.
  - SEND-DATAONLY envia o mapa com DATAONLY e FREEKB e depois executa GO TO SMM999.
  - SEND-DATAONLY-ALARM envia o mapa com DATAONLY, ALARM e FREEKB. Segue direto para a saída.
- Cada CICS SEND MAP usa RESP e RESP2. Se a resposta não for NORMAL, monta ABNDINFO-REC com uma mensagem como 'SMM010 - SEND MAP ERASE FAIL.', 'SMM010 - SEND MAP DATAONLY FAIL.' ou 'SMM010 - SEND MAP DATAONLY ALARM FAIL.' Em seguida, faz o LINK para ABNDPROC e executa PERFORM em ABEND-THIS-TASK.
- Interações externas: saída de terminal BMS, CICS ASSIGN, CICS LINK.

**SEND-TERMINATION-MSG (STM010 / STM009 → STM999)**
- Envia o texto simples END-OF-SESSION-MESSAGE ('Session Ended') ao terminal com CICS SEND TEXT ERASE FREEKB e RESP e RESP2.
- Se a resposta não for NORMAL, monta o registro de abend com 'STM010 - SEND TEXT FAIL.' e os códigos do EIB. Faz o LINK para ABNDPROC, preenche WS-FAIL-INFO e executa PERFORM em ABEND-THIS-TASK.
- É chamada quando PF3 ou PF12 é pressionada.
- Interações externas: saída de terminal, CICS ASSIGN, CICS LINK.

**ABEND-THIS-TASK (ATT010 / ATT999)**
- Esta é a rotina comum de encerramento anormal.
- Grava WS-FAIL-INFO no log do job ou do sistema com DISPLAY.
- Em seguida, emite CICS ABEND ABCODE('HBNK') NODUMP, o que encerra a tarefa.
- Interações externas: saída para o log do sistema, CICS ABEND.

**POPULATE-TIME-DATE (PTD010 / PTD999)**
- Obtém a data e a hora atuais para os diagnósticos de abend.
- CICS ASKTIME armazena o tempo absoluto em WS-U-TIME.
- CICS FORMATTIME converte WS-U-TIME em WS-ORIG-DATE (DDMMYYYY com separador de data) e WS-TIME-NOW (HHMMSS).
- Uma linha DISPLAY usada apenas para depuração está comentada com o indicador 'D' na coluna 7.
- Interações externas: serviços de hora do CICS.

## 6. Dependencies

- **Copybooks (inclusões em tempo de compilação)**
  - `BNK1MAI`
    - Copybook de mapa simbólico gerado a partir do mapset BMS `BNK1MAI`.
    - Fornece as estruturas de mapa de entrada e saída `BNK1MEI` e `BNK1MEO`.
    - Também fornece os campos que o programa usa: `ACTIONI`, `ACTIONL` e `MESSAGEO`.
  - `DFHAID`
    - Constantes de identificador de atenção (AID) do CICS, fornecidas pela IBM.
    - O programa usa `DFHENTER`, `DFHCLEAR`, `DFHPA1`, `DFHPA2`, `DFHPA3`, `DFHPF3` e `DFHPF12`.
    - Ele as compara com `EIBAID` para decidir como tratar cada tecla pressionada.
  - `ABNDINFO`
    - Layout do registro de informações de abend, de `src/base/cics/copy/ABNDINFO.cpy`.
    - É expandido inline como `ABNDINFO-REC`.
    - Contém `ABND-VSAM-KEY`, `ABND-APPLID`, `ABND-TRANID`, `ABND-DATE`, `ABND-TIME`, `ABND-CODE`, `ABND-PROGRAM`, `ABND-RESPCODE`, `ABND-RESP2CODE`, `ABND-SQLCODE` e `ABND-FREEFORM`.
    - É a commarea passada ao tratador de abend.

- **Configuração do compilador e do tradutor**
  - `PROCESS CICS,NODYNAM,NSYMBOL(NATIONAL),TRUNC(STD)`
    - Opções do compilador que exigem o tradutor CICS integrado.
  - `CBL CICS('SP,EDF')`
    - Opções do tradutor CICS. `SP` é a opção padrão, e `EDF` habilita o Execution Diagnostic Facility.

- **Ambiente de execução CICS**
  - Região CICS Transaction Server
    - O programa é executado como uma transação CICS pseudoconversacional.
    - Depende do EXEC Interface Block (`EIBCALEN`, `EIBAID`, `EIBRESP`, `EIBRESP2`, `EIBTASKN`, `EIBTRNID`).
    - Também depende da área de linkage `DFHCOMMAREA`, que tem 1 byte.
  - Retorno pseudoconversacional
    - `EXEC CICS RETURN TRANSID('OMEN')` com `COMMAREA(COMMUNICATION-AREA)` e `LENGTH(1)`.
    - Isso reinvoca a transação de menu `OMEN` na próxima entrada do usuário.
    - A transação `OMEN` deve estar definida no CICS e associada ao `BNKMENU`.
  - Tratamento de respostas
    - `RESP` e `RESP2` são capturados em `WS-CICS-RESP` e `WS-CICS-RESP2`.
    - Eles são verificados em relação a `DFHRESP(NORMAL)` e `DFHRESP(MAPFAIL)`.

- **Recursos de terminal e de tela BMS**
  - Mapset `BNK1MAI`, mapa `BNK1ME`
    - A definição da tela de menu, que deve estar instalada ou definida no CICS.
    - `EXEC CICS RECEIVE MAP` lê a escolha de menu do usuário em `BNK1MEI`.
    - `EXEC CICS SEND MAP` grava o menu a partir de `BNK1MEO`. Ele é enviado em um de três modos: `ERASE`, `DATAONLY` ou `DATAONLY` com `ALARM`. `FREEKB` é usado nos três.
  - Terminal 3270
    - `EXEC CICS SEND TEXT` exibe a `END-OF-SESSION-MESSAGE` ("Session Ended") quando PF3 ou PF12 é pressionada.
    - `EXEC CICS SEND CONTROL ERASE FREEKB` limpa a tela quando CLEAR é pressionada.

- **Transações subsequentes invocadas**
  - Elas são iniciadas com `EXEC CICS RETURN TRANSID(...) IMMEDIATE` de acordo com a opção do menu. Cada uma deve estar definida no CICS e associada ao programa que a implementa.
    - `ODCS`, para a opção 1, exibir detalhes do cliente.
    - `ODAC`, para a opção 2, exibir detalhes da conta.
    - `OCCS`, para a opção 3, criar um cliente.
    - `OCAC`, para a opção 4, criar uma conta.
    - `OUAC`, para a opção 5, atualizar uma conta.
    - `OCRA`, para a opção 6, creditar ou debitar fundos em uma conta.
    - `OTFN`, para a opção 7, transferir fundos entre contas.
    - `OCCA`, para a opção A, consultar as contas de um cliente.

- **Programas e sub-rotinas externos**
  - `ABNDPROC`
    - Tratador de abend centralizado, mantido em `WS-ABEND-PGM`.
    - É chamado com `EXEC CICS LINK PROGRAM(WS-ABEND-PGM) COMMAREA(ABNDINFO-REC)`.
    - A chamada é feita a cada falha do CICS, depois que o registro de diagnóstico é montado.
    - O programa deve estar instalado no CICS. Presume-se que ele persista o registro de abend, mas o código dele não está neste programa.

- **Serviços de sistema CICS usados para diagnóstico**
  - `EXEC CICS ASSIGN APPLID`
    - Obtém o ID de aplicação da região CICS para o registro de abend.
  - `EXEC CICS ASSIGN PROGRAM`
    - Obtém o nome do programa atual para o registro de abend.
  - `EXEC CICS ASKTIME ABSTIME`
    - Obtém o tempo absoluto atual em `WS-U-TIME`.
  - `EXEC CICS FORMATTIME`
    - Converte `WS-U-TIME` na data (`DDMMYYYY` com separador) em `WS-ORIG-DATE`.
    - Também produz a hora em `WS-TIME-NOW`.
  - `EXEC CICS ABEND ABCODE('HBNK') NODUMP`
    - Encerra a tarefa de forma anormal depois que a falha é registrada.
  - `DISPLAY WS-FAIL-INFO`
    - Grava a mensagem de falha na saída do sistema (SYSOUT) antes do abend.

- **Dados de entrada e parâmetros**
  - Entrada do usuário no terminal
    - A opção de menu em `ACTIONI`.
    - Os valores válidos são 1–7 e A.
    - O valor validado é armazenado em `ACTION-ALPHA`.
  - Tecla de atenção (`EIBAID`)
    - Enter, PF3, PF12, CLEAR e PA1–PA3 conduzem, cada uma, a caminhos diferentes do programa.
  - `EIBCALEN`
    - Um valor zero indica a primeira entrada, então o programa envia o menu inicial em branco.
  - `DFHCOMMAREA` / `COMMUNICATION-AREA`
    - Uma commarea de 1 byte que transporta o estado da sessão entre as invocações pseudoconversacionais.

- **Armazenamentos de dados e arquivos**
  - O programa não acessa diretamente arquivos, datasets VSAM, bancos de dados (sem SQL) nem filas MQ.
  - `ABND-SQLCODE` é sempre definido como zeros. A estrutura de chave VSAM em `ABNDINFO-REC` (`ABND-VSAM-KEY`) é usada pelo tratador de abend subsequente, não por este programa.

- **Valores de configuração e constantes**
  - IDs de transação fixos no código: `OMEN` e as oito transações listadas acima.
  - Código de abend fixo `HBNK`, também usado como `ABND-CODE`.
  - Nomes fixos de mapa e mapset: `BNK1ME` e `BNK1MAI`.
  - Nome fixo do programa tratador de abend: `ABNDPROC`.
  - O programa não usa variáveis de ambiente, arquivos de parâmetros nem configuração externa.

## 7. Constraints

-  Validação da entrada do menu
  -  Valores permitidos para o campo de ação do menu
    -  `EDIT-MENU-DATA` aceita apenas os valores de `ACTIONI` '1', '2', '3', '4', '5', '6', '7' ou 'A'.
    -  Qualquer outro valor, incluindo branco ou 'a' minúsculo, falha na validação. O programa define `MESSAGEO` como "You must enter a valid value (1-7 or A)." e define `VALID-DATA-SW` como 'N'.
    -  Somente um valor válido é movido para `ACTION-ALPHA`.
  -  O campo de ação é um único caractere
    -  `ACTION-CHAR` é `PIC X`, portanto a seleção tem um caractere.
  -  Controle por dados válidos
    -  `PROCESS-MENU-MAP` executa `INVOKE-OTHER-TXNS` somente se `VALID-DATA` for verdadeiro.
    -  `VALID-DATA-SW` começa como 'Y' e só é alterado para 'N' pelo parágrafo de edição.
    -  Se os dados forem inválidos, o programa reenvia os dados do mapa somente (data-only) com alarme.
  -  Falhas no recebimento do mapa
    -  `MAPFAIL` em `RECEIVE MAP` é tolerado. O programa reenvia um mapa em branco, apagado, com o cursor no campo de ação (`ACTIONL` = -1).
    -  Qualquer outra resposta diferente de NORMAL em `RECEIVE MAP` faz um link para o tratador de abend e termina a tarefa de forma anormal.

- Regras de roteamento de transações
  -  Mapeamento de opção do menu para transação
    -  Cada opção válida corresponde a exatamente uma transação de destino.
      -  '1' vai para ODCS (exibir cliente).
      -  '2' vai para ODAC (exibir conta).
      -  '3' vai para OCCS (criar cliente).
      -  '4' vai para OCAC (criar conta).
      -  '5' vai para OUAC (atualizar conta).
      -  '6' vai para OCRA (creditar/debitar fundos).
      -  '7' vai para OTFN (transferir fundos).
      -  'A' vai para OCCA (consultar as contas de um cliente).
  -  Mecanismo de transferência
    -  O programa inicia o destino com `EXEC CICS RETURN TRANSID(...) IMMEDIATE`. Isso encerra BNKMENU e inicia a transação de destino imediatamente, sem aguardar nova entrada do terminal.
    -  Cada RETURN usa `RESP` e `RESP2`. Uma resposta diferente de NORMAL aciona o processamento de abend.
  -  Retorno pseudoconversacional
    -  Se o programa não transferir o controle, ele termina com `RETURN TRANSID('OMEN')` com `COMMAREA(COMMUNICATION-AREA)` e `LENGTH(1)`. Isso traz o menu de volta na próxima entrada do terminal.
    -  A commarea tem um byte (`PIC X`, e `DFHCOMMAREA` é `PIC X`).
    -  Uma falha desse RETURN é verificada e resulta em abend.

- Tratamento de tela e teclas
  -  Sequenciamento por `EIBCALEN` e `EIBAID`
    -  `EVALUATE TRUE` avalia as condições em uma ordem fixa, e somente a primeira que corresponder é executada.
      -  `EIBCALEN = 0` (primeira invocação): envia o mapa com `ERASE` e campos vazios, e posiciona o cursor no campo de ação.
      -  PA1, PA2 ou PA3: não faz nada (`CONTINUE`) e segue para o RETURN pseudoconversacional.
      -  PF3 ou PF12: envia "Session Ended" (`END-OF-SESSION-MESSAGE`, 13 caracteres) com `ERASE` e `FREEKB`, e então executa `RETURN` sem transid. Isso encerra a sessão.
      -  CLEAR: envia control com `ERASE` e `FREEKB`, e então executa `RETURN` sem transid.
      -  ENTER: recebe e valida o mapa, e então roteia a entrada.
      -  Qualquer outra tecla: envia "Invalid key pressed." somente com dados (data-only) e com alarme, e posiciona o cursor no campo de ação.
  -  Modos de envio do mapa
    -  O programa envia o mapa em um de três modos, escolhido por `SEND-FLAG`: `SEND-ERASE` ('1'), `SEND-DATAONLY` ('2') ou `SEND-DATAONLY-ALARM` ('3').
    -  Os modos de `SEND-FLAG` (`SEND-ERASE`, `SEND-DATAONLY`, `SEND-DATAONLY-ALARM`) são mutuamente exclusivos.
    -  `SEND-MAP` testa as três flags em sequência.
      -  Os ramos `SEND-ERASE` e `SEND-DATAONLY` desviam para `SMM999` após o envio.
      -  O ramo `SEND-DATAONLY-ALARM` não tem `GO TO`. Ele é o último, portanto a execução segue para `SMM999` de qualquer forma.
    -  Todos os envios usam `FREEKB`, portanto o teclado é destravado após cada envio.
  -  Ordem de processamento no ENTER
    -  O programa deve receber o mapa, depois editá-lo, depois roteá-lo e, por fim, reenviar a tela (`PROCESS-MENU-MAP`).
    -  `SET SEND-DATAONLY-ALARM` e `SEND-MAP` são executados após a etapa de roteamento. Eles só são alcançados se nenhuma transferência válida tiver ocorrido, pois um `RETURN IMMEDIATE` bem-sucedido encerra a tarefa.

- Restrições de tratamento de erros e abend
  -  Verificações obrigatórias de resposta do CICS
    -  As chamadas a seguir usam `RESP`/`RESP2` e testam o resultado em relação a `DFHRESP(NORMAL)`.
      -  `RETURN TRANSID`
      -  `RECEIVE MAP`
      -  `SEND MAP` (todos os três modos)
      -  `SEND TEXT`
    -  A exceção é `MAPFAIL` em `RECEIVE MAP`, que é tratado conforme descrito acima.
    -  `SEND CONTROL` para CLEAR não tem verificação de `RESP`.
    -  O `RETURN` após PF3, PF12 ou CLEAR não tem verificação de `RESP`.
  -  Sequência padrão de abend
    -  Quando uma resposta não é NORMAL, o programa executa o seguinte, em ordem.
      -  Inicializa `ABNDINFO-REC`.
      -  Registra `EIBRESP` e `EIBRESP2`.
      -  Atribui o APPLID e o nome do programa.
      -  Registra o número da tarefa (`EIBTASKN`) e o identificador da transação (`EIBTRNID`).
      -  Chama `POPULATE-TIME-DATE` para a data, a hora e o tempo absoluto.
      -  Define o código de abend 'HBNK' e `ABND-SQLCODE` como zeros.
      -  Monta `ABND-FREEFORM`, que tem 600 caracteres, com o parágrafo que falhou e os códigos de resposta.
      -  Faz o link para `ABNDPROC` (`WS-ABEND-PGM`) com `ABNDINFO-REC` como commarea.
      -  Monta `WS-FAIL-INFO`, que contém uma mensagem de 70 caracteres mais `RESP` e `RESP2`.
      -  Executa `ABEND-THIS-TASK`.
    -  `ABEND-THIS-TASK` exibe `WS-FAIL-INFO` e emite `EXEC CICS ABEND ABCODE('HBNK') NODUMP`.
    -  O código de abend é sempre 'HBNK', e nenhum dump é gerado.
  -  Preenchimento de hora e data
    -  `ASKTIME` deve ser executado antes de `FORMATTIME`. A data é formatada como DD/MM/YYYY (`DDMMYYYY` com `DATESEP`) em `WS-ORIG-DATE`, que é `PIC X(10)`.
    -  A string de hora do abend é montada a partir de `WS-TIME-NOW-GRP-HH`, depois `WS-TIME-NOW-GRP-MM` e, novamente, `WS-TIME-NOW-GRP-MM`, de modo que a posição dos segundos repete os minutos. Este é um defeito conhecido, e a hora não é precisa.
  -  Limites de tamanho de campo
    -  `ABND-TIME` é `PIC X(8)`.
    -  `WS-CICS-FAIL-MSG` é `PIC X(70)`.
    -  `ABND-FREEFORM` é `PIC X(600)`.
    -  Os comandos `STRING` não usam tratamento `ON OVERFLOW`, portanto qualquer estouro é truncado silenciosamente.

- Restrições de ambiente e recursos
  -  Ambiente de execução
    -  O programa deve ser executado sob o CICS. Ele é compilado com a opção `PROCESS CICS` e `CBL CICS('SP,EDF')`.
    -  Ele depende do mapset `BNK1MAI` com o mapa `BNK1ME`, do copybook `DFHAID` para as constantes de teclas e do programa externo `ABNDPROC`.
    -  As transações OMEN, ODCS, ODAC, OCCS, OCAC, OUAC, OCRA, OTFN e OCCA devem estar definidas no CICS.
  -  Tratamento de dados
    -  O programa não usa arquivos nem bancos de dados e não mantém nenhum estado além da commarea de um byte.
    -  `TRUNC(STD)` e `NSYMBOL(NATIONAL)` são as opções de compilação em vigor.

## 8. Error Handling

Aqui está a tradução da seção de tratamento de erros do programa `BNKMENU.cbl` para o português do Brasil:

### 8.1 Validação de entrada e de teclas

- **Validação de opção de menu inválida (EDIT-MENU-DATA)**
  - Após o mapa ser recebido, o valor da ação digitado é comparado com o conjunto permitido: 1, 2, 3, 4, 5, 6, 7 e A.
  - Se o valor não estiver nesse conjunto, o programa faz o seguinte:
    - Limpa o campo de mensagem e define uma mensagem voltada para o usuário: "You must enter a valid value (1-7 or A)."
    - Define o switch valid-data para 'N'.
  - Se o valor for válido, ele é copiado para o campo de trabalho action-alpha.
  - A condição valid-data então controla o fluxo. A invocação da transação ocorre apenas quando os dados são válidos.
  - Após a validação, o mapa é sempre reenviado com as opções de data-only e alarm, para que o usuário ouça um alerta sonoro e veja a mensagem.
- **Tratamento de tecla de atenção inválida (EVALUATE principal)**
  - Qualquer identificador de atenção diferente dos esperados cai na ramificação WHEN OTHER.
    - Os esperados são PA1–PA3, PF3, PF12, CLEAR e ENTER.
  - Essa ramificação monta a mensagem "Invalid key pressed." e posiciona o cursor no campo de ação definindo seu campo de comprimento (length) como -1.
  - Em seguida, envia o mapa com data only e a opção alarm.
- **Tolerância a teclas PA**
  - PA1, PA2 e PA3 são deliberadamente ignorados com um CONTINUE. O programa prossegue para o RETURN pseudo-conversacional, portanto, essas teclas não causam erro.

### 8.2 Condições recuperáveis e lógica de fallback

- **MAPFAIL no RECEIVE MAP (RECEIVE-MENU-MAP)**
  - O valor de RESP é verificado após o RECEIVE MAP.
  - Uma resposta MAPFAIL é tratada como recuperável. Este é o caso em que o usuário pressionou ENTER sem digitar nenhum dado.
    - O mapa de saída é reiniciado para low-values.
    - O cursor é posicionado no campo de ação.
    - O mapa é reenviado com a opção erase, o que efetivamente exibe um novo menu limpo.
  - Qualquer outra resposta não normal é tratada como fatal e vai para a rotina de abend.
- **Primeira entrada (EIBCALEN = 0)**
  - Isso não é um erro. Quando nenhuma área de comunicação é passada, o programa envia um mapa em branco com erase, iniciando o menu de forma limpa.
- **Encerramento de sessão e tratamento da tecla CLEAR**
  - PF3 ou PF12 envia o texto "Session Ended" e depois retorna, encerrando a sessão de forma limpa.
  - CLEAR envia uma solicitação de controle para limpar a tela e liberar o teclado, depois retorna.

### 8.3 Verificação de código de resposta do CICS (RESP/RESP2)

- **Padrão utilizado em todo o programa**
  - Quase todos os comandos CICS especificam RESP e RESP2, que são capturados em WS-CICS-RESP e WS-CICS-RESP2.
  - Cada um deles é seguido por um teste para verificar se a resposta não é DFHRESP(NORMAL).
  - Os comandos que utilizam esse padrão são:
    - o RETURN pseudo-conversacional TRANSID('OMEN') com a área de comunicação, na linha principal (A010)
    - RECEIVE MAP (RMM010)
    - as chamadas imediatas RETURN TRANSID em INVOKE-OTHER-TXNS (IOT010), uma por opção de menu:
      - ODCS para a opção 1, display customer
      - ODAC para a opção 2, display account
      - OCCS para a opção 3, create customer
      - OCAC para a opção 4, create account
      - OUAC para a opção 5, update account
      - OCRA para a opção 6, credit/debit
      - OTFN para a opção 7, transfer funds
      - OCCA para a opção A, accounts for a customer
    - SEND MAP com ERASE, DATAONLY e DATAONLY mais ALARM (SMM010)
    - SEND TEXT para a mensagem de término (STM010)
- **Comandos sem verificações RESP**
  - Os comandos ASSIGN, ASKTIME e FORMATTIME nas rotinas de diagnóstico não especificam opções RESP.
  - Os comandos RETURN simples para PF3, PF12 e CLEAR também não especificam opções RESP.
  - Uma falha nesses comandos não é tratada explicitamente.

### 8.4 Diagnóstico e registro centralizados de abend

- **Construção do registro de abend**
  - Quando uma resposta não é normal, o programa monta um registro padrão de informações de abend. O registro é inicializado primeiro e depois preenchido com:
    - EIBRESP e EIBRESP2, armazenados como os códigos de resposta principal e secundária
    - o applid do CICS, obtido por meio de ASSIGN APPLID
    - o número da task e o ID da transação obtidos do EIB
    - a data e hora atuais, produzidas pela seção POPULATE-TIME-DATE usando ASKTIME e FORMATTIME
    - o tempo absoluto, que é armazenado como a chave
    - um código de abend fixo de 'HBNK'
    - o nome do programa ativo, obtido por meio de ASSIGN PROGRAM
    - um campo de código SQL definido com zeros, já que nenhum SQL é utilizado
    - um campo de texto livre que nomeia o parágrafo e a operação que falharam e inclui os valores de RESP e RESP2
  - Cada ponto de falha usa uma mensagem distinta, permitindo identificar o local da falha.
    - Exemplos incluem falha de RETURN em A010, falha de RECEIVE MAP em RMM010, falha de RETURN em IOT010 para um ID de transação específico, falha de SEND MAP em SMM010 para cada modo de envio, e falha de SEND TEXT em STM010.
- **Link para o tratador de abend**
  - O programa então faz um link para o programa centralizado de tratamento de abend ABNDPROC, cujo nome é mantido em WS-ABEND-PGM.
  - O registro de abend é passado como a área de comunicação, permitindo que o tratador o registre em log ou o persista.
- **Defeitos conhecidos no registro de diagnóstico**
  - O valor dos minutos é usado duas vezes quando a string de tempo é construída. Portanto, a porção dos segundos repete os minutos, tornando o tempo registrado impreciso.
  - A mensagem de texto livre para as opções 2 a 7 e A refere-se consistentemente a IOT010, o que está correto. A mensagem em A010 diz "TRANSID(MENU)", enquanto a transação realmente utilizada é OMEN.

### 8.5 Término e notificação de task

- **ABEND-THIS-TASK**
  - Após fazer o link para o tratador de abend, o programa prepara uma linha de informações de falha. Ela é inicializada e, em seguida, preenchida com a mensagem de falha, o valor de RESP e o valor de RESP2.
  - A linha é gravada na saída do sistema com DISPLAY. Isso serve como uma notificação para o operador ou log, finalizando com o texto "ABENDING TASK."
  - O programa então emite um ABEND do CICS com o código de abend 'HBNK' e a opção NODUMP.
    - Isso encerra a task de forma anormal.
    - Suprime o dump de transação, pois os detalhes já foram capturados pelo tratador de abend.
- **Tratamento em nível de task**
  - O programa não define HANDLE ABEND do CICS, HANDLE CONDITION ou tratamento de file-status. O tratamento de erros depende inteiramente de verificações explícitas de RESP.
  - O programa não possui operações de E/S de arquivos, SQL ou MQ, portanto, não há tratamento de erros de file-status, SQLCODE ou filas de mensagens.

### 8.6 Recurso de depuração (Debug aid)

- **Linha de diagnóstico condicional**
  - POPULATE-TIME-DATE possui uma linha debug DISPLAY, marcada com um "D" na coluna 7 e compila apenas em modo de depuração. Ela não fica ativa em produção.

## 9. Examples

### 9.1 Exemplo 1: Primeira entrada no menu (sem COMMAREA)

**Entrada**
- `EIBCALEN = 0`. A transação é iniciada do zero, portanto não há COMMAREA.
- Nenhum dado de mapa foi recebido.

**Saída esperada**
- O terminal é limpo e o mapa vazio `BNK1ME` do mapset `BNK1MAI` é exibido.
- O cursor é posicionado no campo ACTION (`ACTIONL = -1`).
- O programa termina com `RETURN TRANSID('OMEN') COMMAREA(COMMUNICATION-AREA) LENGTH(1)`, de modo que o próximo pressionamento de tecla reinicia BNKMENU.

**Explicação**
- `WHEN EIBCALEN = ZERO` move `LOW-VALUE` para `BNK1MEO` e define `SEND-ERASE`.
- `SEND-MAP` então emite `SEND MAP ... ERASE FREEKB`.
- O programa então segue para o `RETURN TRANSID('OMEN')` pseudoconversacional.

### 9.2 Exemplo 2: Opção válida selecionada (ENTER com `ACTIONI = '3'`)

**Entrada**
- `EIBAID = DFHENTER`.
- O usuário digita `3` no campo ACTION.

**Saída esperada**
- A tarefa termina com `RETURN TRANSID('OCCS') IMMEDIATE`, que é a transação de "Criar cliente".
- O menu não é reexibido, pois o controle passa para `OCCS`.

**Explicação**
- `PROCESS-MENU-MAP` executa `RECEIVE MAP('BNK1ME')`, depois `EDIT-MENU-DATA`.
- `3` está no conjunto aceito (`1`-`7` ou `A`), portanto `ACTION-ALPHA` é definido como `3` e `VALID-DATA` permanece `'Y'`.
- `INVOKE-OTHER-TXNS` é executado e `ACTIONI = '3'` corresponde.
- O controle passa imediatamente para `OCCS`.

O mapeamento completo de opção para transação é:

| ACTION | Transação | Função |
|---|---|---|
| 1 | `ODCS` | Exibir cliente |
| 2 | `ODAC` | Exibir conta |
| 3 | `OCCS` | Criar cliente |
| 4 | `OCAC` | Criar conta |
| 5 | `OUAC` | Atualizar conta |
| 6 | `OCRA` | Creditar/debitar fundos |
| 7 | `OTFN` | Transferir fundos |
| A | `OCCA` | Contas de um cliente |

### 9.3 Exemplo 3: Opção inválida (ENTER com `ACTIONI = '9'`)

**Entrada**
- `EIBAID = DFHENTER`.
- O usuário digita `9`. Um espaço em branco ou `B` se comportaria da mesma forma.

**Saída esperada**
- O menu é reexibido com a mensagem `You must enter a valid value (1-7 or A).`
- O alarme do terminal soa.
- O programa retorna com `TRANSID('OMEN')`.

**Explicação**
- `EDIT-MENU-DATA` identifica que `9` não é um dos valores entre `1`-`7` ou `A`.
- Ele move a mensagem para `MESSAGEO` e define `VALID-DATA-SW` como `'N'`.
- `INVOKE-OTHER-TXNS` é ignorado.
- `SEND-DATAONLY-ALARM` é definido, portanto `SEND MAP ... DATAONLY ALARM FREEKB` é emitido.

### 9.4 Exemplo 4: PF3 ou PF12 pressionado (fim da sessão)

**Entrada**
- `EIBAID = DFHPF3` ou `DFHPF12`, com uma COMMAREA presente.

**Saída esperada**
- A tela é limpa e exibe o texto `Session Ended`.
- A tarefa termina com um `EXEC CICS RETURN` simples, portanto nenhuma transação posterior é agendada.

**Explicação**
- `SEND-TERMINATION-MSG` envia `END-OF-SESSION-MESSAGE` com `SEND TEXT ERASE FREEKB`.
- `RETURN` então encerra a tarefa sem um `TRANSID`.

### 9.5 Exemplo 5: Outras teclas

| Tecla pressionada | Resultado |
|---|---|
| PA1, PA2 ou PA3 | Ignorado. O programa pula para `RETURN TRANSID('OMEN')` sem redesenhar a tela. |
| CLEAR | `SEND CONTROL ERASE FREEKB`, depois um `RETURN` simples, o que deixa uma tela em branco. |
| Qualquer outra tecla, como PF5 | A mensagem `Invalid key pressed.` é exibida com um alarme e `SEND-DATAONLY-ALARM`. O programa então retorna com `TRANSID('OMEN')`. |

### 9.6 Exemplo 6: Caminho de falha

**Entrada**
- ENTER é pressionado e `RECEIVE MAP` retorna uma resposta diferente de `NORMAL` ou `MAPFAIL`. Outros comandos CICS, como `SEND MAP` ou `RETURN TRANSID`, podem falhar da mesma maneira.

**Saída esperada**
- `ABNDINFO-REC` é preenchido com:
  - `ABND-TRANID` definido como `EIBTRNID`
  - `ABND-PROGRAM` definido como o programa atual
  - `ABND-CODE` definido como `HBNK`
  - `ABND-FREEFORM` definido como `RMM010  - RECEIVE MAP FAIL. EIBRESP=... RESP2=...`
- O programa emite `LINK PROGRAM('ABNDPROC')` com este registro e, em seguida, encerra a tarefa de forma anormal (abend).

**Explicação**
- Se a resposta for `MAPFAIL`, o programa não gera abend. Ele reenvia o mapa vazio com `SEND-ERASE`.

---

Generated by IBM Bob Premium Package for Z
