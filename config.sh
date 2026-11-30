# =============================================================================
# config.sh  -  parametros da analise
#
# Este ficheiro nao se executa: e lido pelos scripts 02 e 03 com o comando
# "source config.sh", que define estas variaveis na shell do script.
# Para analisar outro conjunto de dados, ou repetir com outros parametros,
# so e preciso alterar ESTE ficheiro (ou fazer uma copia com outro nome).
# =============================================================================

# ---- Projeto e dados --------------------------------------------------------
PROJECT=$HOME/Project_ibbc_ines          # pasta criada pelo 01_create_structure.sh
RAW_DIR=$PROJECT/1_raw_data              # onde estao os FASTQ

# Sufixos que distinguem os dois ficheiros de cada amostra paired-end.
# Ex.: PTn1_R1.fastq.gz e PTn1_R2.fastq.gz  ->  amostra "PTn1"
# Para dados com outro padrao (ex.: PTn1_1.fq.gz), muda so estas duas linhas.
SUFFIX_R1=_R1.fastq.gz
SUFFIX_R2=_R2.fastq.gz

# ---- Software ---------------------------------------------------------------
CONDA_ENV=tools_qc      # ambiente conda com fastqc, trimmomatic e multiqc
THREADS=4               # numero de nucleos de CPU a usar

# ---- Trimmomatic ------------------------------------------------------------
# ADAPTERS: ficheiro FASTA com as sequencias dos adaptadores (procurado dentro
#           do ambiente conda). TruSeq3-PE.fa serve para Illumina paired-end.
# ILLUMINACLIP  2:30:10 = erros permitidos na semente : limiar para pares
#               (palindromo) : limiar para alinhamento simples
# LEADING / TRAILING   remove bases do inicio/fim com qualidade abaixo de X
# SLIDINGWINDOW  janela:qualidade - corta o read quando a qualidade media de
#                uma janela de N bases desce abaixo do valor
# MINLEN         descarta reads mais curtos do que X bases depois do corte
ADAPTERS=TruSeq3-PE.fa
ILLUMINACLIP=2:30:10
LEADING=3
TRAILING=3
SLIDINGWINDOW=4:20
MINLEN=36

# ---- Repeticoes -------------------------------------------------------------
# Nome deste conjunto de parametros. E construido a partir dos valores acima,
# por isso, ao mudar um parametro, os resultados vao para uma pasta nova e os
# anteriores nao sao apagados. Ex.: SW4-20_L3_T3_M36
RUN_NAME=SW${SLIDINGWINDOW/:/-}_L${LEADING}_T${TRAILING}_M${MINLEN}

# FORCE=0 : salta as amostras que ja foram processadas com este RUN_NAME
# FORCE=1 : processa-as outra vez (substitui os resultados deste RUN_NAME)
FORCE=0
