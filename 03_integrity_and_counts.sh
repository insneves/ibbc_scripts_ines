#!/bin/bash
# =============================================================================
# 03_integrity_and_counts.sh
# Autora: Ines Neves (IBBC 2026/27)
#
# O QUE FAZ (script adicional, complementa o 02)
#   1. Integridade dos FASTQ brutos com md5sum:
#        - na 1.a execucao cria 2_metadata/md5_raw.txt (checksums de referencia);
#        - nas seguintes, verifica os ficheiros contra essa referencia e regista
#          no log se algum foi alterado ou corrompido.
#   2. Contagem de reads antes e depois do Trimmomatic, por amostra, com a
#      percentagem de pares mantidos -> 4_data_analysis/5_stats/RUN_NAME_read_counts.tsv
#
# USO
#   bash 03_integrity_and_counts.sh CONFIG
#   (usa o mesmo config do 02, para contar os resultados do mesmo RUN_NAME)
# =============================================================================

set -u -o pipefail

# ---- 1. Argumentos e configuracao -------------------------------------------
if [ $# -ne 1 ]; then
    echo "Uso: bash $0 CONFIG"
    exit 1
fi
config=$1
if [ ! -f "$config" ]; then
    echo "ERRO: ficheiro de configuracao '$config' nao encontrado."
    exit 1
fi
source "$config"

for d in "$RAW_DIR" "$PROJECT/2_metadata" "$PROJECT/6_logs"; do
    if [ ! -d "$d" ]; then
        echo "ERRO: $d nao existe. Corre primeiro: bash 01_create_structure.sh"
        exit 1
    fi
done

trim_dir=$PROJECT/4_data_analysis/2_trimmomatic/$RUN_NAME
stats_dir=$PROJECT/4_data_analysis/5_stats
mkdir -p "$stats_dir"

log_file=$PROJECT/6_logs/03_integrity_and_counts_$(date +%Y%m%d_%H%M%S).log
log() {
    echo "[$(date '+%F %T')] $1" | tee -a "$log_file"
}
log "===== INICIO ====="
log "Comando: bash $0 $*   (utilizador $USER, servidor $(hostname))"

# ---- 2. Integridade (md5sum) ------------------------------------------------
# md5sum calcula um valor de 32 caracteres a partir do conteudo do ficheiro.
# Se um unico byte mudar, o valor muda. Guardar os valores e comparar mais
# tarde mostra se os dados foram alterados ou corrompidos.
md5_ref=$PROJECT/2_metadata/md5_raw.txt

# Trabalhar dentro de RAW_DIR para o ficheiro .md5 ter so os nomes dos
# ficheiros (e nao caminhos absolutos), e continuar valido se o projeto mudar
# de sitio. O cd esta entre parenteses: corre numa subshell e nao altera o
# diretorio do resto do script.
if [ ! -f "$md5_ref" ]; then
    log "md5: a criar a referencia $md5_ref"
    ( cd "$RAW_DIR" && md5sum *"$SUFFIX_R1" *"$SUFFIX_R2" ) > "$md5_ref"
    log "md5: $(wc -l < "$md5_ref") ficheiros registados"
else
    log "md5: a verificar contra $md5_ref"
    if ( cd "$RAW_DIR" && md5sum -c "$md5_ref" ) >> "$log_file" 2>&1; then
        log "md5: todos os ficheiros OK"
    else
        log "md5: ATENCAO - ha ficheiros alterados ou em falta (ver linhas FAILED no log)"
    fi
fi

# ---- 3. Contagem de reads ---------------------------------------------------
# Num FASTQ cada read ocupa 4 linhas, por isso: reads = linhas / 4.
# zcat descomprime para o stdout sem criar ficheiros.
count_reads() {
    echo $(( $(zcat "$1" | wc -l) / 4 ))
}

if [ ! -d "$trim_dir" ]; then
    log "Sem resultados do Trimmomatic para $RUN_NAME; corre primeiro o 02."
    log "===== FIM ====="
    exit 0
fi

table=$stats_dir/${RUN_NAME}_read_counts.tsv
echo -e "amostra\tpares_brutos\tpares_limpos\tpercent_mantido" > "$table"

n=0
for r1 in "$RAW_DIR"/*"$SUFFIX_R1"; do
    [ -e "$r1" ] || continue
    f=$(basename "$r1")
    s=${f%$SUFFIX_R1}
    clean=$trim_dir/${s}_R1_paired.fastq.gz
    if [ ! -f "$clean" ]; then
        log "[$s] sem reads limpos em $RUN_NAME; nao contada."
        continue
    fi
    raw_n=$(count_reads "$r1")
    clean_n=$(count_reads "$clean")
    # o bash so faz contas com inteiros; o awk calcula a percentagem decimal
    pct=$(awk -v a="$clean_n" -v b="$raw_n" 'BEGIN { if (b > 0) printf "%.1f", 100 * a / b; else print "NA" }')
    echo -e "$s\t$raw_n\t$clean_n\t$pct" >> "$table"
    log "[$s] $raw_n pares brutos -> $clean_n limpos ($pct%)"
    n=$((n + 1))
done

log "Tabela com $n amostras: $table"
# column -t alinha as colunas para leitura no ecra (se existir no sistema)
if command -v column > /dev/null; then
    column -t "$table" | tee -a "$log_file"
else
    tee -a "$log_file" < "$table"
fi
log "===== FIM ====="
