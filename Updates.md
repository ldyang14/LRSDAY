# LRSDAY updates

This guide covers the additions in this checkout. For the original workflow,
requirements, and citations, see the [LRSDAY README](README.md).

## Prepare a project

Run LRSDAY on x86-64 Linux with Bash 4+, GNU Make and utilities, and Python 3.
Run [the installer](install_dependencies.sh) to set up `build/` and `env.sh`.
Copy `Project_Template` to a new directory directly under the installation so
the numbered modules can find `../../env.sh`.

```bash
LRSDAY_ROOT=/absolute/path/to/LRSDAY
PROJECT_DIR="$LRSDAY_ROOT/project_new"
cp -a "$LRSDAY_ROOT/Project_Template" "$PROJECT_DIR"
```

Prepare the raw and noncore-masked reference FASTAs with
[Module 00](Project_Template/00.Reference_Genome/LRSDAY.00.Prepare_Sc_Reference_Genome.sh).
Install `cd-hit` separately or set `CDHIT_BIN` to its executable path for
repeated standalone EviAnn passes or multiple integrated EviAnn rounds.

## Module 04 reads-guided correction and rescaffolding

[Module 04](Project_Template/04.Reference-guided_Assembly_Scaffolding/LRSDAY.04.Reads-guided_Assembly_Correcting.sh)
takes `SAMPLE.Final.fasta.raw.fa` from its working directory and
`READ_PREFIX.trimmed.fastq.gz` from `READS_DIR`, which defaults to
`../00.Long_Reads/nanopore_basecalled_fast5_files`. CRAQ uses the Nanopore preset
`map-ont`. RagTag is the default scaffolder. Set `SCAFFOLDER=ragout` to use Ragout.

```bash
cd "$PROJECT_DIR/04.Reference-guided_Assembly_Scaffolding"
bash LRSDAY.04.Reads-guided_Assembly_Correcting.sh SAMPLE READ_PREFIX 8 SAMPLE true
```

Use `false` as the last argument for rescaffolding alone. Keep the read-prefix
argument in the command. This mode runs without reads or CRAQ. Use `--help` for
reference and scaffolding overrides. Review `SAMPLE.assembly.final.fa`, the
reference dotplot (`.filter.pdf`), and the candidates in
`.dotplots_summary_table.tsv` before annotation.

## Module 07 reference centromeres

Modules 07.0 and 07.2 add reference centromere guides to dotplots. Use
`REF_CENTROMERES_FASTA=none` to disable the guides or provide an absolute FASTA
path with sequences that match the reference uniquely. The plotted reference
coordinates are recorded in `.reference_centromeres.tsv`. Module 07.0 also
publishes `PREFIX.assembly.final.dotplots_summary_table.tsv` with candidates
for manual review. In the supervised workflow, review the assembly after
07.1 before running 07.2.

## Module 09 standalone EviAnn annotation

For the numbered annotation workflow, use the [EviAnn Module 09 script](Project_Template/09.Nuclear_Gene_Annotation_eviann/LRSDAY.09.Nuclear_Gene_Annotation_eviann.sh)
in place of the MAKER/EVM module. Edit `prefix`, `genome_assembly`,
`chrMT_tag`, `transcript_evidence`, `protein_evidence`, and `threads` at the top
of the project copy, then run it from its module directory.

```bash
cd "$PROJECT_DIR/09.Nuclear_Gene_Annotation_eviann"
bash LRSDAY.09.Nuclear_Gene_Annotation_eviann.sh
```

Each run produces a nuclear GFF3, CDS-check report, proteins, transcripts, and
PoFF files. On a repeat run, the module reuses the previous `.PoFF.ffn` and
clusters the previous `.pep.fa` with the bundled protein database for new
evidence. Use a fresh project copy to start from the configured evidence again.
In [Module 14](Project_Template/14.Gene_Orthology_Identification/LRSDAY.14.Gene_Orthology_Identification.sh),
point `input_nuclear_genome_gff`, `query_nuclear_genome_PoFF_faa`, and
`query_nuclear_genome_PoFF_gff` to the EviAnn module's outputs.

## Integrated annotation with `aa.annotation`

For complete annotation, run Module 04, review the assembly, then use
`aa.annotation` to run stages 08–15 on the reviewed FASTA. The module runs its
own EviAnn annotation and also accepts a reviewed FASTA from Module 07.

```bash
cd "$PROJECT_DIR/aa.annotation"
make -n run PREFIX=SAMPLE \
    ASSEMBLY=../04.Reference-guided_Assembly_Scaffolding/SAMPLE.assembly.final.fa
make -n all TABLE=/absolute/path/to/prefixes.tsv ROWS=1,2
```

Preview the single-sample or batch command, then remove `-n` to run it. The
batch table is a headerless TSV with unique prefixes in column 1 and no blank
rows. `ROWS` selects 1-based rows. Omit it to use the full table. Batch mode
looks for each `PREFIX.assembly.final.fa` in Module 04 by default. Use
`ASSEMBLY_DIR` to choose a different directory.

Set `EVIANN_ROUNDS=2` or `3` to reuse the preceding round's PoFF transcripts
and CD-HIT-clustered proteins within the same run. The default is one round.
The last round supplies the nuclear annotation for `PREFIX.annotation.gff3`
and the module-15 tidy exports. Make records successful runs in `logs/` and
skips current outputs by default. Set `RESUME=no` to force a rerun.
See the [module README](Project_Template/aa.annotation/README.md) for direct
Bash usage, output files, configuration, and troubleshooting.

## Update existing projects

Copy the changed module scripts and their shared helpers from the same LRSDAY
version into existing installations and project copies. The two EviAnn
workflows use `scripts/run_eviann_case2.sh` and `scripts/eviann_perl_env.sh`.
Integrated annotation also needs its Makefile and
`scripts/integrate_annotation_gff3.py`. For the Module 04 and 07 plot updates,
deploy `scripts/fine_tune_gnuplot.pl` and `scripts/summarize_dotplot_delta.py`
with the updated module scripts.

CRAQ uses the Perl interpreter chosen at installation with `CRAQ_PERL_BIN`.
Standalone Module 09 supports `PERL_BIN`. Integrated annotation selects Perl
from `PATH` after loading `env.sh`. If Perl fails to load `Encode.so`, check
that the interpreter and libraries come from compatible installations.
