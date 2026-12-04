      ******************************************************************
      *                                                                *
      *  Copyright IBM Corp. 2026                                      *
      *                                                                *
      ******************************************************************
      ******************************************************************
      * PROGRAM:  CPFVALID
      * Valida os dois digitos verificadores de varios CPFs (modulo 11)
      * e gera um relatorio com o resultado de cada um.
      *
      * Entrada  (DD CPFIN):  arquivo sequencial, RECFM=FB LRECL=80,
      *   um CPF por registro nas colunas 1-14, com mascara
      *   (999.999.999-99) ou apenas com 11 digitos. Registros em
      *   branco sao ignorados.
      * Saida    (DD CPFRPT): relatorio, RECFM=FB LRECL=80, com uma
      *   linha de detalhe por CPF (CPF e status) e totalizadores.
      *
      * Regras:
      *   - formato: exatamente 11 digitos; apenas '.', '-' e espacos
      *     sao aceitos como separadores
      *   - CPF com os 11 digitos iguais (ex.: 111.111.111-11) e
      *     considerado invalido
      *   - DV1: soma dos 9 primeiros digitos com pesos 10 a 2
      *   - DV2: soma dos 10 primeiros digitos com pesos 11 a 2
      *   - DV = 0 se resto da divisao por 11 < 2, senao 11 - resto
      *
      * Return codes:
      *    0  = Todos os CPFs validos
      *    4  = Pelo menos um CPF invalido (formato ou digito)
      *    8  = Erro de I/O nos arquivos de entrada ou saida
      ******************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. CPFVALID.
       AUTHOR. IBM Bank-of-Z.

       ENVIRONMENT DIVISION.
       CONFIGURATION SECTION.
       SOURCE-COMPUTER. IBM-Z.
       OBJECT-COMPUTER. IBM-Z.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT CPF-ENTRADA-FILE
               ASSIGN TO CPFIN
               ORGANIZATION IS SEQUENTIAL
               ACCESS MODE  IS SEQUENTIAL
               FILE STATUS  IS WS-IN-STATUS.
           SELECT CPF-RELAT-FILE
               ASSIGN TO CPFRPT
               ORGANIZATION IS SEQUENTIAL
               ACCESS MODE  IS SEQUENTIAL
               FILE STATUS  IS WS-OUT-STATUS.

       DATA DIVISION.
       FILE SECTION.

       FD  CPF-ENTRADA-FILE
           RECORDING MODE IS F
           BLOCK CONTAINS 0 RECORDS
           RECORD CONTAINS 80 CHARACTERS.
       01  CPF-ENTRADA-REG            PIC X(80).

       FD  CPF-RELAT-FILE
           RECORDING MODE IS F
           BLOCK CONTAINS 0 RECORDS
           RECORD CONTAINS 80 CHARACTERS.
       01  CPF-RELAT-REG              PIC X(80).

       WORKING-STORAGE SECTION.
       01 WS-CPF-ENTRADA           PIC X(14) VALUE SPACES.

       01 WS-CPF                   PIC X(11) VALUE SPACES.
       01 WS-CPF-NUM REDEFINES WS-CPF.
           03 WS-DIG               PIC 9 OCCURS 11 TIMES.

       01 WS-STATUS-ARQ.
           03 WS-IN-STATUS         PIC XX VALUE SPACES.
              88 WS-IN-OK                VALUE '00'.
              88 WS-IN-EOF               VALUE '10'.
           03 WS-OUT-STATUS        PIC XX VALUE SPACES.
              88 WS-OUT-OK               VALUE '00'.

       01 WS-CONTROLE.
           03 WS-I                 PIC 9(02) VALUE 0.
           03 WS-QTD-DIG           PIC 9(02) VALUE 0.
           03 WS-QTD-IGUAIS        PIC 9(02) VALUE 0.
           03 WS-SOMA              PIC 9(04) VALUE 0.
           03 WS-QUOCIENTE         PIC 9(04) VALUE 0.
           03 WS-RESTO             PIC 9(02) VALUE 0.
           03 WS-DV1               PIC 9     VALUE 0.
           03 WS-DV2               PIC 9     VALUE 0.

       01 WS-TOTAIS.
           03 WS-QTD-LIDOS         PIC 9(07) VALUE 0.
           03 WS-QTD-VALIDOS       PIC 9(07) VALUE 0.
           03 WS-QTD-FMT-INV       PIC 9(07) VALUE 0.
           03 WS-QTD-DV-INV        PIC 9(07) VALUE 0.

       01 SWITCHES.
           03 WS-FLAG-FORMATO      PIC X VALUE 'S'.
              88 FORMATO-OK              VALUE 'S'.
              88 FORMATO-INVALIDO        VALUE 'N'.
           03 WS-FLAG-DV           PIC X VALUE 'S'.
              88 DV-OK                   VALUE 'S'.
              88 DV-INVALIDO             VALUE 'N'.
           03 WS-FLAG-EOF          PIC X VALUE 'N'.
              88 FIM-ARQUIVO             VALUE 'S'.
           03 WS-FLAG-ERRO-IO      PIC X VALUE 'N'.
              88 ERRO-IO                 VALUE 'S'.
           03 WS-FLAG-ABERTO       PIC X VALUE 'N'.
              88 ARQUIVOS-ABERTOS        VALUE 'S'.

      * Layout do relatorio (80 colunas)
       01 RPT-TITULO.
           03 FILLER               PIC X(80)
              VALUE 'RELATORIO DE VALIDACAO DE CPF'.

       01 RPT-SEPARADOR.
           03 FILLER               PIC X(80) VALUE ALL '-'.

       01 RPT-COLUNAS.
           03 FILLER               PIC X(14) VALUE 'CPF'.
           03 FILLER               PIC X(02) VALUE SPACES.
           03 FILLER               PIC X(30) VALUE 'STATUS'.
           03 FILLER               PIC X(34) VALUE SPACES.

       01 RPT-DETALHE.
           03 RPT-CPF              PIC X(14) VALUE SPACES.
           03 FILLER               PIC X(02) VALUE SPACES.
           03 RPT-STATUS           PIC X(30) VALUE SPACES.
           03 FILLER               PIC X(34) VALUE SPACES.

       01 RPT-TOTAL.
           03 RPT-TOT-ROTULO       PIC X(30) VALUE SPACES.
           03 RPT-TOT-VALOR        PIC Z(6)9 VALUE ZERO.
           03 FILLER               PIC X(43) VALUE SPACES.

       PROCEDURE DIVISION.

       000-MAIN.
           PERFORM 010-ABRIR-ARQUIVOS
           IF NOT ERRO-IO
              PERFORM 020-GRAVAR-CABECALHO
              PERFORM 100-LER-ENTRADA
              PERFORM UNTIL FIM-ARQUIVO OR ERRO-IO
                 PERFORM 150-PROCESSAR-CPF
                 PERFORM 100-LER-ENTRADA
              END-PERFORM
              IF NOT ERRO-IO
                 PERFORM 800-GRAVAR-TOTAIS
              END-IF
           END-IF
           PERFORM 850-FECHAR-ARQUIVOS
           PERFORM 950-DEFINIR-RETURN-CODE
           GOBACK.

       010-ABRIR-ARQUIVOS.
           OPEN INPUT CPF-ENTRADA-FILE
           IF NOT WS-IN-OK
              DISPLAY 'ERRO ABERTURA CPFIN. FILE-STATUS: '
                      WS-IN-STATUS
              SET ERRO-IO TO TRUE
           ELSE
              OPEN OUTPUT CPF-RELAT-FILE
              IF NOT WS-OUT-OK
                 DISPLAY 'ERRO ABERTURA CPFRPT. FILE-STATUS: '
                         WS-OUT-STATUS
                 SET ERRO-IO TO TRUE
                 CLOSE CPF-ENTRADA-FILE
              ELSE
                 SET ARQUIVOS-ABERTOS TO TRUE
              END-IF
           END-IF.

       020-GRAVAR-CABECALHO.
           WRITE CPF-RELAT-REG FROM RPT-TITULO
           PERFORM 890-VERIFICAR-GRAVACAO
           WRITE CPF-RELAT-REG FROM RPT-SEPARADOR
           PERFORM 890-VERIFICAR-GRAVACAO
           WRITE CPF-RELAT-REG FROM RPT-COLUNAS
           PERFORM 890-VERIFICAR-GRAVACAO
           WRITE CPF-RELAT-REG FROM RPT-SEPARADOR
           PERFORM 890-VERIFICAR-GRAVACAO.

       100-LER-ENTRADA.
           READ CPF-ENTRADA-FILE INTO WS-CPF-ENTRADA
              AT END
                 SET FIM-ARQUIVO TO TRUE
           END-READ
           IF NOT WS-IN-OK AND NOT WS-IN-EOF
              DISPLAY 'ERRO LEITURA CPFIN. FILE-STATUS: '
                      WS-IN-STATUS
              SET ERRO-IO TO TRUE
           END-IF.

       150-PROCESSAR-CPF.
           IF WS-CPF-ENTRADA NOT = SPACES
              ADD 1 TO WS-QTD-LIDOS
              SET FORMATO-OK TO TRUE
              SET DV-OK TO TRUE
              MOVE SPACES TO WS-CPF
              PERFORM 200-NORMALIZAR-CPF
              IF FORMATO-OK
                 PERFORM 300-VALIDAR-DIGITOS
              END-IF
              PERFORM 900-RESULTADO
           END-IF.

       200-NORMALIZAR-CPF.
           MOVE 0 TO WS-QTD-DIG
           PERFORM VARYING WS-I FROM 1 BY 1
              UNTIL WS-I > 14
              EVALUATE TRUE
                 WHEN WS-CPF-ENTRADA(WS-I:1) IS NUMERIC
                    ADD 1 TO WS-QTD-DIG
                    IF WS-QTD-DIG NOT > 11
                       MOVE WS-CPF-ENTRADA(WS-I:1)
                          TO WS-CPF(WS-QTD-DIG:1)
                    END-IF
                 WHEN WS-CPF-ENTRADA(WS-I:1) = '.' OR '-' OR SPACE
                    CONTINUE
                 WHEN OTHER
                    SET FORMATO-INVALIDO TO TRUE
              END-EVALUATE
           END-PERFORM
           IF WS-QTD-DIG NOT = 11
              SET FORMATO-INVALIDO TO TRUE
           END-IF.

       300-VALIDAR-DIGITOS.
           MOVE 0 TO WS-QTD-IGUAIS
           INSPECT WS-CPF TALLYING WS-QTD-IGUAIS
              FOR ALL WS-CPF(1:1)
           IF WS-QTD-IGUAIS = 11
              SET DV-INVALIDO TO TRUE
           ELSE
              PERFORM 310-CALCULAR-DV1
              PERFORM 320-CALCULAR-DV2
              IF WS-DV1 NOT = WS-DIG(10)
              OR WS-DV2 NOT = WS-DIG(11)
                 SET DV-INVALIDO TO TRUE
              END-IF
           END-IF.

       310-CALCULAR-DV1.
           MOVE 0 TO WS-SOMA
           PERFORM VARYING WS-I FROM 1 BY 1
              UNTIL WS-I > 9
              COMPUTE WS-SOMA = WS-SOMA
                 + WS-DIG(WS-I) * (11 - WS-I)
           END-PERFORM
           PERFORM 330-OBTER-DV
           MOVE WS-RESTO TO WS-DV1.

       320-CALCULAR-DV2.
           MOVE 0 TO WS-SOMA
           PERFORM VARYING WS-I FROM 1 BY 1
              UNTIL WS-I > 10
              COMPUTE WS-SOMA = WS-SOMA
                 + WS-DIG(WS-I) * (12 - WS-I)
           END-PERFORM
           PERFORM 330-OBTER-DV
           MOVE WS-RESTO TO WS-DV2.

      * Converte WS-SOMA no digito verificador, devolvido em WS-RESTO
       330-OBTER-DV.
           DIVIDE WS-SOMA BY 11
              GIVING WS-QUOCIENTE REMAINDER WS-RESTO
           IF WS-RESTO < 2
              MOVE 0 TO WS-RESTO
           ELSE
              COMPUTE WS-RESTO = 11 - WS-RESTO
           END-IF.

       800-GRAVAR-TOTAIS.
           WRITE CPF-RELAT-REG FROM RPT-SEPARADOR
           PERFORM 890-VERIFICAR-GRAVACAO
           MOVE 'TOTAL DE CPFS LIDOS:' TO RPT-TOT-ROTULO
           MOVE WS-QTD-LIDOS TO RPT-TOT-VALOR
           WRITE CPF-RELAT-REG FROM RPT-TOTAL
           PERFORM 890-VERIFICAR-GRAVACAO
           MOVE 'CPFS VALIDOS:' TO RPT-TOT-ROTULO
           MOVE WS-QTD-VALIDOS TO RPT-TOT-VALOR
           WRITE CPF-RELAT-REG FROM RPT-TOTAL
           PERFORM 890-VERIFICAR-GRAVACAO
           MOVE 'CPFS COM FORMATO INVALIDO:' TO RPT-TOT-ROTULO
           MOVE WS-QTD-FMT-INV TO RPT-TOT-VALOR
           WRITE CPF-RELAT-REG FROM RPT-TOTAL
           PERFORM 890-VERIFICAR-GRAVACAO
           MOVE 'CPFS COM DIGITO INVALIDO:' TO RPT-TOT-ROTULO
           MOVE WS-QTD-DV-INV TO RPT-TOT-VALOR
           WRITE CPF-RELAT-REG FROM RPT-TOTAL
           PERFORM 890-VERIFICAR-GRAVACAO.

       850-FECHAR-ARQUIVOS.
           IF ARQUIVOS-ABERTOS
              CLOSE CPF-ENTRADA-FILE
              CLOSE CPF-RELAT-FILE
              IF NOT WS-OUT-OK
                 DISPLAY 'ERRO FECHAMENTO CPFRPT. FILE-STATUS: '
                         WS-OUT-STATUS
                 SET ERRO-IO TO TRUE
              END-IF
           END-IF.

       890-VERIFICAR-GRAVACAO.
           IF NOT WS-OUT-OK
              DISPLAY 'ERRO GRAVACAO CPFRPT. FILE-STATUS: '
                      WS-OUT-STATUS
              SET ERRO-IO TO TRUE
           END-IF.

       900-RESULTADO.
           MOVE WS-CPF-ENTRADA TO RPT-CPF
           EVALUATE TRUE
              WHEN FORMATO-INVALIDO
                 MOVE 'FORMATO INVALIDO' TO RPT-STATUS
                 ADD 1 TO WS-QTD-FMT-INV
              WHEN DV-INVALIDO
                 MOVE 'DIGITO VERIFICADOR INVALIDO' TO RPT-STATUS
                 ADD 1 TO WS-QTD-DV-INV
              WHEN OTHER
                 MOVE 'VALIDO' TO RPT-STATUS
                 ADD 1 TO WS-QTD-VALIDOS
           END-EVALUATE
           WRITE CPF-RELAT-REG FROM RPT-DETALHE
           PERFORM 890-VERIFICAR-GRAVACAO.

       950-DEFINIR-RETURN-CODE.
           EVALUATE TRUE
              WHEN ERRO-IO
                 MOVE 8 TO RETURN-CODE
              WHEN WS-QTD-FMT-INV > 0 OR WS-QTD-DV-INV > 0
                 MOVE 4 TO RETURN-CODE
              WHEN OTHER
                 MOVE 0 TO RETURN-CODE
           END-EVALUATE.
