# Especificação Técnica — Programa Batch CPFVALID

**Versão:** 2.0  
**Data:** 2026-12-03  
**Autor:** Gerado via IBM Bob  
**Status:** Rascunho

---

## 1. Identificação do Programa

| Atributo         | Valor                                                              |
|------------------|--------------------------------------------------------------------|
| Nome do Programa | CPFVALID                                                           |
| Fonte            | [`CPFVALID.cbl`](../../src/base/batch/cobol/CPFVALID.cbl)          |
| JCL de execução  | [`CPFVALID.jcl`](../../src/base/batch/jcl/CPFVALID.jcl)            |
| Linguagem        | Enterprise COBOL for z/OS                                          |
| Tipo             | Batch — leitura sequencial em loop, sem DB2, CICS ou IMS           |
| Entrada          | DD `CPFIN` — `HLQ.BANK.CPFVALID.INPUT` (FB, LRECL=80)              |
| Saída            | DD `CPFRPT` — `HLQ.BANK.CPFVALID.REPORT` (FB, LRECL=80)            |

---

## 2. Objetivo

Ler um arquivo sequencial com vários CPFs (um por registro), validar os dois dígitos verificadores de cada um pelo algoritmo módulo 11 e gerar um relatório com o status de cada CPF e totalizadores.

---

## 3. Arquivos

### 3.1 Entrada — `CPFIN`

- Um CPF por registro, nas colunas 1-14, no formato `999.999.999-99` ou `99999999999`.
- Apenas `.`, `-` e espaço são aceitos como separadores; qualquer outro caractere não numérico invalida o formato.
- Registros totalmente em branco são ignorados (não contam como lidos).

### 3.2 Saída — `CPFRPT`

| Linha            | Conteúdo                                                        |
|------------------|-----------------------------------------------------------------|
| Cabeçalho        | Título, separador, colunas `CPF` / `STATUS`, separador          |
| Detalhe (1 por CPF) | CPF como informado (14 posições) e status (30 posições)      |
| Totais           | Lidos, válidos, formato inválido, dígito inválido               |

Status possíveis: `VALIDO`, `FORMATO INVALIDO`, `DIGITO VERIFICADOR INVALIDO`.

---

## 4. Regras de Negócio

1. O CPF deve conter exatamente **11 dígitos** (após remover separadores).
2. CPF com os 11 dígitos iguais (ex.: `111.111.111-11`) é **inválido**.
3. **DV1** — soma dos 9 primeiros dígitos com pesos 10 a 2.
4. **DV2** — soma dos 10 primeiros dígitos com pesos 11 a 2.
5. Para cada soma: `resto = soma MOD 11`; `DV = 0` se `resto < 2`, senão `DV = 11 - resto`.
6. O CPF é válido se DV1 e DV2 calculados coincidem com as posições 10 e 11 informadas.

---

## 5. Fluxo (parágrafos)

| Parágrafo               | Função                                                         |
|-------------------------|----------------------------------------------------------------|
| `000-MAIN`              | Orquestra abertura, loop de leitura até EOF, totais e `GOBACK` |
| `010-ABRIR-ARQUIVOS`    | `OPEN` de `CPFIN` e `CPFRPT` com verificação de FILE STATUS    |
| `020-GRAVAR-CABECALHO`  | Grava o cabeçalho do relatório                                 |
| `100-LER-ENTRADA`       | `READ ... INTO`; `AT END` liga `FIM-ARQUIVO`                   |
| `150-PROCESSAR-CPF`     | Reinicia flags, valida um CPF e grava o detalhe                |
| `200-NORMALIZAR-CPF`    | Extrai os dígitos, ignora separadores, valida formato          |
| `300-VALIDAR-DIGITOS`   | Rejeita dígitos repetidos e compara DV1/DV2                    |
| `310`/`320-CALCULAR-DV` | Soma ponderada (pesos 10..2 e 11..2)                           |
| `330-OBTER-DV`          | Converte a soma no dígito verificador (devolvido em `WS-RESTO`)|
| `800-GRAVAR-TOTAIS`     | Grava os totalizadores                                         |
| `850-FECHAR-ARQUIVOS`   | `CLOSE` dos arquivos                                           |
| `890-VERIFICAR-GRAVACAO`| Verifica FILE STATUS após cada `WRITE`                         |
| `900-RESULTADO`         | Define o status, atualiza contadores e grava o detalhe         |
| `950-DEFINIR-RETURN-CODE` | Define o `RETURN-CODE` final                                 |

---

## 6. Códigos de Retorno

| RC | Significado                                         |
|----|-----------------------------------------------------|
| 0  | Todos os CPFs válidos                               |
| 4  | Pelo menos um CPF inválido (formato ou dígito)      |
| 8  | Erro de I/O nos arquivos de entrada ou saída        |

---

## 7. JCL

| Step     | Programa   | Função                                                          |
|----------|------------|-----------------------------------------------------------------|
| `DELETE` | IEFBR14    | Remove datasets de entrada e relatório de execuções anteriores  |
| `LOADIN` | IEBGENER   | Carrega CPFs de exemplo em `HLQ.BANK.CPFVALID.INPUT`            |
| `RUNCPF` | CPFVALID   | Valida os CPFs e grava `HLQ.BANK.CPFVALID.REPORT`               |

Para usar arquivo próprio, remova o step `LOADIN` e aponte a DD `CPFIN` para o dataset desejado.

---

## 8. Dados de Teste do JCL

| Entrada           | Status esperado               |
|-------------------|-------------------------------|
| `529.982.247-25`  | VALIDO                        |
| `52998224725`     | VALIDO                        |
| `111.444.777-35`  | VALIDO                        |
| `123.456.789-09`  | VALIDO                        |
| `529.982.247-26`  | DIGITO VERIFICADOR INVALIDO   |
| `111.111.111-11`  | DIGITO VERIFICADOR INVALIDO   |
| `529.982.247-2`   | FORMATO INVALIDO              |
| `529.982.24A-25`  | FORMATO INVALIDO              |

Resultado esperado: 8 lidos, 4 válidos, 2 com formato inválido, 2 com dígito inválido; `RC=4`.

---

## 9. Build

Programa batch: compilar via **IBM User Build** (não faz parte da task `Cobol` do DBB). Opções padrão: `LIB,MAP,NODYN`, RC máximo 4.
