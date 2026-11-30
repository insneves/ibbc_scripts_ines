#!/bin/bash
# =============================================================================
# 01_create_structure.sh
# Ines Neves (IBBC 2026/27)
#
# O QUE FAZ
#   Cria, na home do utilizador, a estrutura de diretorios do projeto de
#   analise de dados. Opcionalmente, cria em 1_raw_data atalhos para os ficheiros FASTQ que estao noutro diretorio.
#
# USO
#   bash 01_create_structure.sh [NOME_DO_PROJETO] [FASTQ_OU_DIRETORIO ...]
#
#   NOME_DO_PROJETO      opcional; por omissao: Project_ibbc_ines
#   FASTQ_OU_DIRETORIO   opcional; um ou mais ficheiros FASTQ, ou diretorios
#                        (de um diretorio sao ligados todos os .fastq.gz/.fq.gz)
#
# EXEMPLOS
#   bash 01_create_structure.sh
#   bash 01_create_structure.sh Project_ibbc_ines ~/aula_tp5/PTn1_R?.fastq.gz ~/aula_tp5/SCw13_R?.fastq.gz
#  
#
# O script pode ser corrido varias vezes: so cria o que ainda nao existe,
# e nunca apaga nem substitui ficheiros.
#

# 1. Variaveis
# ${1:-valor} usa o 1.o argumento se existir; senao usa o valor por omissao.
project_name=${1:-Project_ibbc_ines}
project=$HOME/$project_name
# shift remove o 1.o argumento; o que sobra em "$@" sao os FASTQ/diretorios.
# (o if evita um erro do shift quando o script corre sem argumentos)
if [ $# -gt 0 ]; then shift; fi
fastq_inputs=("$@")

# Subdiretorios do projeto. Para mudar a estrutura, basta mudar esta lista.
subdirs=(
    1_raw_data                       # FASTQ originais 
    2_metadata                       # listas de amostras, checksums md5
    3_reference_genomes              # genomas de referencia 
    4_data_analysis/1_fastqc_raw     # FastQC dos dados brutos
    4_data_analysis/2_trimmomatic    # reads limpos (uma pasta por conjunto de parametros)
    4_data_analysis/3_fastqc_trimmed # FastQC dos reads limpos
    4_data_analysis/4_multiqc        # relatorios MultiQC
    4_data_analysis/5_stats          # tabelas de contagens (script 03)
    5_scripts                        # scripts, config e README (repositorio git)
    6_logs                           # registos de todas as execucoes
)

# 2. Funcao de registo 
# Escreve a mensagem no ecra e acrescenta-a ao log, com data e hora.
# O log so pode ser escrito depois de 6_logs existir
log_file=$project/6_logs/01_create_structure.log
log() {
    local msg="[$(date '+%F %T')] $1"
    echo "$msg"
    if [ -d "$project/6_logs" ]; then
        echo "$msg" >> "$log_file"
    fi
}

#  3. Criar a estrutura 
if [ -d "$project" ]; then
    echo "O projeto $project ja existe: so vao ser criadas as pastas em falta."
else
    echo "A criar o projeto $project"
fi

# mkdir -p cria tambem os diretorios intermedios (ex.: 4_data_analysis).
mkdir -p "$project/6_logs"
log "Execucao: $0 $* (utilizador $USER, servidor $(hostname))"

for d in "${subdirs[@]}"; do
    if [ -d "$project/$d" ]; then
        log "ja existe: $d"
    else
        mkdir -p "$project/$d" && log "criado:    $d"
    fi
done

#  4. Ligacoes para os FASTQ 
# Uma ligacao simbolica e um ficheiro pequeno que aponta para outro caminho.
# Evita duplicar os FASTQ (que ocupam GB): os programas leem o original.
link_fastq() {
    local f=$1
    local dest=$project/1_raw_data/$(basename "$f")
    if [ -e "$dest" ]; then
        log "ja existe a ligacao: $(basename "$f")"
    else
        # realpath da o caminho absoluto, para a ligacao funcionar
        # independentemente do diretorio de onde se corre o script.
        ln -s "$(realpath "$f")" "$dest" && log "ligacao:   $(basename "$f") -> $(realpath "$f")"
    fi
}

for item in "${fastq_inputs[@]}"; do
    if [ -f "$item" ]; then
        link_fastq "$item"
    elif [ -d "$item" ]; then
        for f in "$item"/*.fastq.gz "$item"/*.fq.gz; do
            [ -e "$f" ] || continue          # padrao sem correspondencias
            link_fastq "$f"
        done
    else
        log "AVISO: '$item' nao existe; ignorado."
    fi
done

log "Estrutura pronta em $project"
