=============================================================================
 IBBC 2026/27 - Scripts de controlo de qualidade e limpeza de FASTQ paired-end
 Autora: Ines Neves
=============================================================================

OBJETIVO
  Processar amostras de sequenciacao paired-end (qualquer numero de amostras)
  de forma reprodutivel e portavel:
    controlo de qualidade (FastQC) -> limpeza (Trimmomatic) ->
    controlo de qualidade dos reads limpos (FastQC) -> relatorio (MultiQC)
  Tudo o que e feito fica registado em ficheiros de log.

FICHEIROS
  01_create_structure.sh     cria a estrutura de pastas do projeto e liga os FASTQ indicados
  config.sh                  TODOS os parametros (caminhos, sufixos, Trimmomatic)
  02_qc_trimming.sh          FastQC + Trimmomatic + FastQC + MultiQC
  03_integrity_and_counts.sh md5sum dos dados brutos + contagem de reads
                             antes/depois da limpeza
  README.txt                 este ficheiro

REQUISITOS
  - bash, num servidor Linux (testado para os servidores da FCUL)
  - conda com um ambiente (por omissao "tools_qc") que tenha:
        fastqc, trimmomatic, multiqc
    Criacao, se ainda nao existir:
        conda create -n tools_qc -c conda-forge -c bioconda fastqc trimmomatic multiqc
  - FASTQ paired-end comprimidos, com o mesmo sufixo em todas as amostras
    (ex.: AMOSTRA_R1.fastq.gz e AMOSTRA_R2.fastq.gz)

ESTRUTURA CRIADA (em $HOME/Project_ibbc_ines)
  1_raw_data/                    ligacoes simbolicas para os FASTQ originais
  2_metadata/                    md5_raw.txt (checksums de referencia)
  3_reference_genomes/           (para fases seguintes)
  4_data_analysis/
      1_fastqc_raw/              FastQC dos dados brutos
      2_trimmomatic/RUN_NAME/    reads limpos (_paired / _unpaired) e
                                 resumo do Trimmomatic por amostra
      3_fastqc_trimmed/RUN_NAME/ FastQC dos reads limpos
      4_multiqc/RUN_NAME/        multiqc_raw.html e multiqc_trimmed.html
      5_stats/                   RUN_NAME_read_counts.tsv
  5_scripts/                     estes scripts (repositorio git)
  6_logs/                        um log por execucao, com data e hora no nome

  RUN_NAME identifica o conjunto de parametros do Trimmomatic
  (ex.: SW4-20_L3_T3_M36) e e construido automaticamente no config.sh.

COMO CORRER (a partir de 5_scripts)
  1. Criar a estrutura e ligar os FASTQ (ficheiros ou diretorios):
        bash 01_create_structure.sh Project_ibbc_ines ~/aula_tp5/PTn1_R?.fastq.gz ~/aula_tp5/SCw13_R?.fastq.gz
  2. Ver/ajustar config.sh (SUFFIX_R1, SUFFIX_R2, CONDA_ENV, parametros).
  3. Processar todas as amostras:
        bash 02_qc_trimming.sh config.sh
     Para muitas amostras, correr dentro de um screen:
        screen -S qc
        bash 02_qc_trimming.sh config.sh
        (Ctrl+A, D para sair; screen -r qc para voltar)
  4. Integridade e contagens:
        bash 03_integrity_and_counts.sh config.sh
  5. Ver os resultados: abrir os HTML de 4_data_analysis/4_multiqc/RUN_NAME/
     (por exemplo, copiando-os para o computador com scp).

REPETIR AMOSTRAS / MUDAR PARAMETROS
  - Correr de novo o mesmo comando: as amostras ja feitas sao saltadas
    (marcador AMOSTRA.done), so as novas ou as que falharam sao processadas.
  - Repetir algumas amostras: criar um ficheiro com um nome por linha e usar
    FORCE=1 no config:
        bash 02_qc_trimming.sh config.sh repetir.txt
    As amostras que falharam numa execucao ficam listadas em
    6_logs/falhadas_RUN_NAME.txt, pronto a usar como lista.
  - Testar outros parametros: copiar o config, mudar os valores e correr com
    a copia. O RUN_NAME muda, por isso os resultados vao para pastas novas e
    os anteriores mantem-se:
        cp config.sh config_minlen50.sh   (editar MINLEN=50)
        bash 02_qc_trimming.sh config_minlen50.sh

OUTRO CONJUNTO DE DADOS
  Alterar apenas o config.sh: PROJECT/RAW_DIR, SUFFIX_R1/SUFFIX_R2 (ex.: _1.fq.gz),
  ADAPTERS (ex.: NexteraPE-PE.fa) e os parametros. Os scripts nao mudam.

O QUE FICA NO LOG (6_logs/)
  comando executado, utilizador, servidor, data e hora; todos os parametros;
  versoes do FastQC, Trimmomatic e MultiQC; ficheiro de adaptadores usado;
  para cada amostra: cada passo, OK ou erro, e o resumo do Trimmomatic;
  resumo final (processadas / saltadas / com problemas).

VERIFICACOES FEITAS PELOS SCRIPTS
  numero de argumentos; existencia do config, das pastas e do ambiente conda;
  existencia dos programas; existencia do ficheiro de adaptadores; que cada
  amostra tem R1 e R2; sucesso de cada programa (uma amostra que falha e
  registada e o script continua com as outras).
