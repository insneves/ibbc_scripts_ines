#!/bin/bash
#
# 02_qc_trimming.sh
# Ines Neves (IBBC 2026/27)
#
# O QUE FAZ
#   Controlo de qualidade e limpeza de amostras FASTQ paired-end:
#     1. FastQC dos reads brutos           -> 4_data_analysis/1_fastqc_raw
#     2. Trimmomatic (adaptadores e bases
#        de baixa qualidade)               -> 4_data_analysis/2_trimmomatic/RUN_NAME
#     3. FastQC dos reads limpos           -> 4_data_analysis/3_fastqc_trimmed/RUN_NAME
#     4. MultiQC (antes e depois)          -> 4_data_analysis/4_multiqc/RUN_NAME
#   Tudo o que e feito fica registado num log em 6_logs/.
#
# USO
#   bash 02_qc_trimming.sh CONFIG [LISTA_DE_AMOSTRAS]
#
#   CONFIG             ficheiro de parametros (ex.: config.sh)
#   LISTA_DE_AMOSTRAS  opcional; ficheiro com um nome de amostra por linha.
#                      Sem lista, processa todas as amostras de RAW_DIR.
#
# EXEMPLOS
#   bash 02_qc_trimming.sh config.sh                  # todas as amostras
#   bash 02_qc_trimming.sh config.sh repetir.txt      # so as da lista
#
# REPETIR AMOSTRAS
#   - Mesmos parametros: as amostras ja feitas sao saltadas (ficheiro .done);
#     para as refazer, FORCE=1 no config ou uma lista so com essas amostras
#     e FORCE=1.
#   - Outros parametros: muda-os no config; o RUN_NAME muda e os resultados
#     vao para pastas novas, sem apagar os anteriores.
#
# REQUISITOS
#   Ambiente conda (CONDA_ENV no config) com fastqc, trimmomatic e multiqc,
#   e a estrutura criada pelo 01_create_structure.sh.
#

# -u : erro se se usar uma variavel que nao existe 
# -o pipefail : um pipe falha se qualquer comando do pipe falhar
set -u -o pipefail

#  1. Argumentos e configuracao 
if [ $# -lt 1 ] || [ $# -gt 2 ]; then
    echo "Uso: bash $0 CONFIG [LISTA_DE_AMOSTRAS]"
    exit 1
fi
config=$1
sample_list=${2:-}

if [ ! -f "$config" ]; then
    echo "ERRO: ficheiro de configuracao '$config' nao encontrado."
    exit 1
fi
source "$config"     # define PROJECT, RAW_DIR, SUFFIX_R1, ..., RUN_NAME, FORCE

#2. Verificar a estrutura do projeto 
for d in "$PROJECT" "$RAW_DIR" "$PROJECT/4_data_analysis" "$PROJECT/6_logs"; do
    if [ ! -d "$d" ]; then
        echo "ERRO: $d nao existe. Corre primeiro: bash 01_create_structure.sh"
        exit 1
    fi
done

# Diretorios de saida. Os que dependem dos parametros levam o RUN_NAME.
fastqc_raw_dir=$PROJECT/4_data_analysis/1_fastqc_raw
trim_dir=$PROJECT/4_data_analysis/2_trimmomatic/$RUN_NAME
fastqc_trim_dir=$PROJECT/4_data_analysis/3_fastqc_trimmed/$RUN_NAME
multiqc_dir=$PROJECT/4_data_analysis/4_multiqc/$RUN_NAME
mkdir -p "$fastqc_raw_dir" "$trim_dir" "$fastqc_trim_dir" "$multiqc_dir"

# 3. Log 
# Um ficheiro por execucao, com data e hora no nome: nenhuma execucao apaga o
# registo de outra.
log_file=$PROJECT/6_logs/02_qc_trimming_${RUN_NAME}_$(date +%Y%m%d_%H%M%S).log
log() {
    echo "[$(date '+%F %T')] $1" | tee -a "$log_file"
}

log "INICIO"
log "Comando:    bash $0 $*"
log "Utilizador: $USER   Servidor: $(hostname)   Diretorio: $(pwd)"
log "Parametros (conteudo de $config, sem comentarios):"
grep -v '^\s*#' "$config" | grep -v '^\s*$' | sed 's/^/        /' >> "$log_file"
log "RUN_NAME:   $RUN_NAME   FORCE=$FORCE"

# 4. Ativar o ambiente conda 
# Um script corrido com "bash" nao le o ~/.bashrc, onde o conda se configura;
# por isso carrega-se primeiro o conda.sh e so depois se faz "conda activate".
conda_base=$(conda info --base 2>/dev/null)
if [ -z "$conda_base" ]; then
    log "ERRO: conda nao encontrado."
    exit 1
fi
source "$conda_base/etc/profile.d/conda.sh"
if ! conda activate "$CONDA_ENV"; then
    log "ERRO: nao foi possivel ativar o ambiente '$CONDA_ENV'."
    exit 1
fi
log "Ambiente conda: $CONDA_ENV ($CONDA_PREFIX)"

# Confirmar que os tres programas existem no ambiente.
for prog in fastqc trimmomatic multiqc; do
    if ! command -v "$prog" > /dev/null; then
        log "ERRO: '$prog' nao esta instalado em $CONDA_ENV."
        exit 1
    fi
done

# Versoes do software (essenciais para a reprodutibilidade).
log "Versoes:"
{
    echo "        fastqc:      $(fastqc --version 2>&1 | head -n 1)"
    echo "        trimmomatic: $(trimmomatic -version 2>&1 | head -n 1)"
    echo "        multiqc:     $(multiqc --version 2>&1 | head -n 1)"
} >> "$log_file"

# Ficheiro de adaptadores: o bioconda instala-o dentro do ambiente; o find
# procura-o, para nao depender da versao do trimmomatic no caminho.
adapter_file=$(find "$CONDA_PREFIX/share" -name "$ADAPTERS" 2>/dev/null | head -n 1)
if [ ! -f "$adapter_file" ]; then
    log "ERRO: ficheiro de adaptadores $ADAPTERS nao encontrado em $CONDA_PREFIX/share"
    exit 1
fi
log "Adaptadores: $adapter_file"

#  5. Lista de amostras 
# O nome da amostra e o nome do ficheiro R1 sem o sufixo:
#   PTn1_R1.fastq.gz  ->  ${f%$SUFFIX_R1}  ->  PTn1
samples=()
if [ -n "$sample_list" ]; then
    if [ ! -f "$sample_list" ]; then
        log "ERRO: lista de amostras '$sample_list' nao encontrada."
        exit 1
    fi
    # uma amostra por linha; o grep tira comentarios (#) e linhas vazias.
    # Os parenteses exteriores transformam o resultado num array (como no
    # script33 da TP8b).
    samples=($(grep -v '^\s*#' "$sample_list" | grep -v '^\s*$'))
    log "Amostras lidas de $sample_list"
else
    for r1 in "$RAW_DIR"/*"$SUFFIX_R1"; do
        [ -e "$r1" ] || continue        # nenhum ficheiro com esse sufixo
        f=$(basename "$r1")
        samples+=("${f%$SUFFIX_R1}")
    done
    log "Amostras encontradas em $RAW_DIR"
fi

if [ ${#samples[@]} -eq 0 ]; then
    log "ERRO: nenhuma amostra encontrada (verifica RAW_DIR e SUFFIX_R1 no config)."
    exit 1
fi
log "Numero de amostras: ${#samples[@]}"

# 6. Processar cada amostra 
n_done=0; n_skipped=0; n_failed=0
failed=()

for s in "${samples[@]}"; do
    r1=$RAW_DIR/$s$SUFFIX_R1
    r2=$RAW_DIR/$s$SUFFIX_R2

    # 6.1 Os dois ficheiros do par tem de existir
    if [ ! -f "$r1" ] || [ ! -f "$r2" ]; then
        log "[$s] AVISO: falta o R1 ou o R2; amostra ignorada."
        n_failed=$((n_failed + 1)); failed+=("$s")
        continue
    fi

    # 6.2 Ja processada com estes parametros? (marcador .done)
    if [ -f "$trim_dir/$s.done" ] && [ "$FORCE" -ne 1 ]; then
        log "[$s] ja processada com $RUN_NAME; saltada (FORCE=1 para repetir)."
        n_skipped=$((n_skipped + 1))
        continue
    fi
    log "[$s] inicio"

    # 6.3 FastQC dos dados brutos. Nao depende dos parametros do Trimmomatic,
    #     por isso so se corre se ainda nao existir (ou com FORCE=1).
    if [ -f "$fastqc_raw_dir/$s.done" ] && [ "$FORCE" -ne 1 ]; then
        log "[$s] FastQC bruto ja existe; saltado."
    else
        if fastqc --threads "$THREADS" --outdir "$fastqc_raw_dir" "$r1" "$r2" >> "$log_file" 2>&1; then
            touch "$fastqc_raw_dir/$s.done"
            log "[$s] FastQC bruto: OK"
        else
            log "[$s] ERRO no FastQC bruto (ver log)."
            n_failed=$((n_failed + 1)); failed+=("$s")
            continue
        fi
    fi

    # 6.4 Trimmomatic em modo paired-end (PE). Produz 4 ficheiros:
    #     _paired:   reads cujo par tambem sobreviveu (usados a seguir)
    #     _unpaired: reads cujo par foi descartado
    out_r1p=$trim_dir/${s}_R1_paired.fastq.gz
    out_r1u=$trim_dir/${s}_R1_unpaired.fastq.gz
    out_r2p=$trim_dir/${s}_R2_paired.fastq.gz
    out_r2u=$trim_dir/${s}_R2_unpaired.fastq.gz
    trim_log=$trim_dir/${s}_trimmomatic.log     # resumo lido pelo MultiQC

    log "[$s] Trimmomatic: ILLUMINACLIP:$ADAPTERS:$ILLUMINACLIP LEADING:$LEADING TRAILING:$TRAILING SLIDINGWINDOW:$SLIDINGWINDOW MINLEN:$MINLEN"
    if trimmomatic PE -threads "$THREADS" -phred33 \
            "$r1" "$r2" \
            "$out_r1p" "$out_r1u" "$out_r2p" "$out_r2u" \
            ILLUMINACLIP:"$adapter_file":"$ILLUMINACLIP" \
            LEADING:"$LEADING" TRAILING:"$TRAILING" \
            SLIDINGWINDOW:"$SLIDINGWINDOW" MINLEN:"$MINLEN" \
            2> "$trim_log"; then
        # a linha "Input Read Pairs: ..." resume quantos pares sobreviveram
        log "[$s] Trimmomatic: OK - $(grep 'Input Read Pairs' "$trim_log")"
    else
        log "[$s] ERRO no Trimmomatic (ver $trim_log)."
        n_failed=$((n_failed + 1)); failed+=("$s")
        continue
    fi

    # 6.5 FastQC dos reads limpos (so os paired)
    if fastqc --threads "$THREADS" --outdir "$fastqc_trim_dir" "$out_r1p" "$out_r2p" >> "$log_file" 2>&1; then
        log "[$s] FastQC limpo: OK"
    else
        log "[$s] ERRO no FastQC dos reads limpos (ver log)."
        n_failed=$((n_failed + 1)); failed+=("$s")
        continue
    fi

    # 6.6 Marcar a amostra como concluida para este RUN_NAME
    touch "$trim_dir/$s.done"
    n_done=$((n_done + 1))
    log "[$s] concluida"
done

#  7. MultiQC 
# Junta os relatorios de todas as amostras num so HTML.
# -f substitui um relatorio anterior com o mesmo nome; -n da o nome.
log "MultiQC dos dados brutos"
multiqc -f -n multiqc_raw -o "$multiqc_dir" "$fastqc_raw_dir" >> "$log_file" 2>&1 \
    && log "MultiQC bruto: $multiqc_dir/multiqc_raw.html" \
    || log "ERRO no MultiQC bruto"

log "MultiQC dos dados limpos (FastQC + resumos do Trimmomatic)"
multiqc -f -n multiqc_trimmed -o "$multiqc_dir" "$trim_dir" "$fastqc_trim_dir" >> "$log_file" 2>&1 \
    && log "MultiQC limpo: $multiqc_dir/multiqc_trimmed.html" \
    || log "ERRO no MultiQC limpo"

# 8. Resumo 
log "Resumo: $n_done processadas, $n_skipped saltadas, $n_failed com problemas"
if [ $n_failed -gt 0 ]; then
    log "Amostras com problemas: ${failed[*]}"
    # guardar a lista, pronta a usar para as repetir:
    printf '%s\n' "${failed[@]}" > "$PROJECT/6_logs/falhadas_${RUN_NAME}.txt"
    log "Lista para repetir: $PROJECT/6_logs/falhadas_${RUN_NAME}.txt"
fi
log "Log completo: $log_file"
log "FIM "
