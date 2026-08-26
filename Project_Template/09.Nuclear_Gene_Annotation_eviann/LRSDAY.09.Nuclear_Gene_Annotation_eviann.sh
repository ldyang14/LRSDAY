#!/usr/bin/env bash

set -euo pipefail

#######################################
# load environment variables for LRSDAY
source ./../../env.sh

#######################################
# set project-specific variables
prefix="CPG_1a" # Sample prefix: letters, numbers, and underscores only.
genome_assembly="./../07.Supervised_Final_Assembly/$prefix.assembly.final.fa" # Final assembly FASTA.
chrMT_tag="chrMT" # Mitochondrial sequence names separated by ';'.
transcript_evidence="$LRSDAY_HOME/data/SGDref.PoFF.ffn" # Combined related-species transcript FASTA.
protein_evidence="$LRSDAY_HOME/data/Proteome_DB_for_annotation.CDhit_I95.fa" # Combined related-species protein FASTA.
threads=8 # Number of EviAnn and tRNAscan-SE threads.
eviann_runner="$LRSDAY_HOME/scripts/run_eviann_case2.sh" # LRSDAY EviAnn Case 2 runner.
eviann_bin="$eviann_dir/eviann.sh" # EviAnn installed by install_dependencies.sh.
trnascan_bin="$trnascan_dir/tRNAscan-SE" # tRNAscan-SE installed by install_dependencies.sh.
debug="no" # Use "yes" to retain the runner output directory.

#######################################
# process the pipeline

die() {
    echo "LRSDAY error: $*" >&2
    exit 1
}

validate_file() {
    local label=$1 file=$2
    [[ -s $file ]] || die "$label is missing or empty: $file"
}

[[ $prefix =~ ^[[:alnum:]_]+$ ]] || die "invalid prefix: $prefix"
[[ $threads =~ ^[1-9][0-9]*$ ]] || die "threads must be a positive integer: $threads"
[[ $debug == yes || $debug == no ]] || die "debug must be 'yes' or 'no': $debug"
validate_file "genome assembly" "$genome_assembly"
validate_file "transcript evidence" "$transcript_evidence"
validate_file "protein evidence" "$protein_evidence"
[[ -x $eviann_runner ]] || die "EviAnn runner is not executable: $eviann_runner"

genome_tag=$prefix
chrmt_list="$genome_tag.assembly.chrMT.list"
nuclear_genome="$genome_tag.assembly.nuclear_genome.fa"
tidy_genome="$genome_tag.assembly.nuclear_genome.tidy.fa"
runner_output="$genome_tag.eviann_case2_output"

printf '%s\n' "$chrMT_tag" | tr ';' '\n' > "$chrmt_list"
perl "$LRSDAY_HOME/scripts/select_fasta_by_list.pl" \
    -i "$genome_assembly" \
    -l "$chrmt_list" \
    -m reverse \
    -o "$nuclear_genome"
perl "$LRSDAY_HOME/scripts/tidy_fasta.pl" \
    -i "$nuclear_genome" \
    -o "$tidy_genome"

EVIANN_BIN="$eviann_bin" \
TRNASCAN_BIN="$trnascan_bin" \
PATH="$eviann_dir:$trnascan_dir:$minimap2_dir:$hisat2_dir:$PATH" \
    "$eviann_runner" \
    "$tidy_genome" \
    "$transcript_evidence" \
    "$protein_evidence" \
    "$runner_output" \
    "$threads"

eviann_prefix=$(basename -- "$tidy_genome")
eviann_gff="$runner_output/$eviann_prefix.pseudo_label.gff"
eviann_proteins="$runner_output/$eviann_prefix.proteins.fasta"
eviann_transcripts="$runner_output/$eviann_prefix.transcripts.fasta"

validate_file "EviAnn GFF3" "$eviann_gff"
validate_file "EviAnn protein FASTA" "$eviann_proteins"
validate_file "EviAnn transcript FASTA" "$eviann_transcripts"

perl "$LRSDAY_HOME/scripts/annotate_pseudogenes_in_gff3.pl" \
    --genome "$tidy_genome" \
    --gff "$eviann_gff" \
    --output "$genome_tag.nuclear_genome.gff3" \
    --report "$genome_tag.nuclear_genome.manual_check.list"
cp -- "$eviann_proteins" "$genome_tag.nuclear_genome.pep.fa"
cp -- "$eviann_transcripts" "$genome_tag.nuclear_genome.transcripts.fa"

perl "$LRSDAY_HOME/scripts/prepare_eviann_poff.pl" \
    --gff "$genome_tag.nuclear_genome.gff3" \
    --proteins "$genome_tag.nuclear_genome.pep.fa" \
    --transcripts "$genome_tag.nuclear_genome.transcripts.fa" \
    --out-gff "$genome_tag.nuclear_genome.PoFF.gff" \
    --out-faa "$genome_tag.nuclear_genome.PoFF.faa" \
    --out-ffn "$genome_tag.nuclear_genome.PoFF.ffn"

if [[ $debug == no ]]; then
    rm -f -- "$chrmt_list" "$nuclear_genome"
    rm -rf -- "$runner_output"
fi

echo
echo "LRSDAY message: EviAnn nuclear gene annotation completed successfully! :)"
echo
