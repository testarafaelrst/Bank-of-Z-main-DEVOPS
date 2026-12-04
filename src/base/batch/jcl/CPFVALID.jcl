//CPFVALID JOB 'Valida CPF',NOTIFY=&SYSUID,CLASS=A,
//          MSGCLASS=H,MSGLEVEL=(1,1),REGION=4M
//*=============================================================
//* JOB:  CPFVALID
//* DESC: VALIDACAO EM LOTE DOS DIGITOS VERIFICADORES DE CPFS
//* PROG: CPFVALID
//* ENTRADA: HLQ.BANK.CPFVALID.INPUT  (DD CPFIN)
//*          RECFM=FB  LRECL=80  - UM CPF POR REGISTRO (COL 1-14)
//*          999.999.999-99 OU 99999999999
//* SAIDA:   HLQ.BANK.CPFVALID.REPORT (DD CPFRPT)
//*          RECFM=FB  LRECL=80  BLKSIZE=27920
//*
//* PASSOS:
//*   DELETE - remove datasets de execucoes anteriores
//*   LOADIN - carrega CPFs de exemplo no dataset de entrada
//*            (para usar arquivo proprio, remova este passo e
//*             aponte DD CPFIN para o dataset desejado)
//*   RUNCPF - valida cada CPF e gera o relatorio
//*
//* CODIGOS DE RETORNO (RUNCPF):
//*   RC= 0  Todos os CPFs validos
//*   RC= 4  Pelo menos um CPF invalido (formato ou digito)
//*   RC= 8  Erro de I/O nos arquivos de entrada ou saida
//*
//* PRE-REQUISITOS:
//*   - Load module CPFVALID na biblioteca &HLQ..BOZ.UB.LOAD
//*=============================================================
//    SET HLQ='RAFAELT'                       *TSO USER ID
//*
//DELETE   EXEC PGM=IEFBR14
//DELIN    DD  DSN=&HLQ..BANK.CPFVALID.INPUT,
//             DISP=(MOD,DELETE,DELETE),SPACE=(TRK,0)
//DELRPT   DD  DSN=&HLQ..BANK.CPFVALID.REPORT,
//             DISP=(MOD,DELETE,DELETE),SPACE=(TRK,0)
//*
//LOADIN   EXEC PGM=IEBGENER
//SYSPRINT DD  SYSOUT=*
//SYSIN    DD  DUMMY
//SYSUT1   DD  *
529.982.247-25
52998224725
111.444.777-35
123.456.789-09
529.982.247-26
111.111.111-11
529.982.247-2
529.982.24A-25
/*
//SYSUT2   DD  DSN=&HLQ..BANK.CPFVALID.INPUT,
//             DISP=(NEW,CATLG,DELETE),
//             SPACE=(TRK,(1,1),RLSE),
//             DCB=(RECFM=FB,LRECL=80,BLKSIZE=27920)
//*
//RUNCPF   EXEC PGM=CPFVALID
//STEPLIB  DD  DISP=SHR,DSN=&HLQ..BOZ.UB.LOAD
//CPFIN    DD  DISP=SHR,DSN=&HLQ..BANK.CPFVALID.INPUT
//CPFRPT   DD  DSN=&HLQ..BANK.CPFVALID.REPORT,
//             DISP=(NEW,CATLG,DELETE),
//             SPACE=(TRK,(5,5),RLSE),
//             DCB=(RECFM=FB,LRECL=80,BLKSIZE=27920)
//SYSOUT   DD  SYSOUT=*
//SYSUDUMP DD  SYSOUT=*
//*
