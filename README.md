# LRSDAY

<p align="center">
  <img src="https://github.com/yjx1217/LRSDAY/blob/master/LRSDAY.logo.png" alt="LRSDAY logo" width="627" height="242"/>
</p>

**LRSDAY: Long-read Sequencing Data Analysis for Yeasts**

A highly transparent, automated and powerful computational framework for high-quality genome assembly and annotation.

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

## Description
Long-read sequencing technologies have become increasingly popular in genome projects due to their strengths in resolving complex genomic regions. As a leading model organism with small genome size and great biotechnological importance, the budding yeast, *Saccharomyces cerevisiae*, has many isolates currently being sequenced with long reads. However, analyzing long-read sequencing data to produce high-quality genome assembly and annotation remains challenging. Here we present LRSDAY, the first one-stop solution to streamline this process. LRSDAY can produce chromosome-level end-to-end genome assembly and comprehensive annotations for various genomic features (including centromeres, protein-coding genes, tRNAs, transposable elements and telomere-associated elements) that are ready for downstream analysis. Although tailored for *S. cerevisiae*, we designed LRSDAY to be highly modular and customizable, making it adaptable for virtually any eukaryotic organisms. 

![LRSDAY_flowchart](https://github.com/yjx1217/LRSDAY/blob/master/LRSDAY_flowchart.png)

## Integrated annotation module

[`Project_Template/aa.annotation`](Project_Template/aa.annotation/README.md)
combines annotation stages 08–15 in one module using EviAnn for nuclear genes.
It annotates centromeres, nuclear genes/tRNAs, mitochondria, TEs, X and Y′
elements, maps SGD orthology, and retains module-15 tidy genome/GFF3/CDS/protein
files, translation reports and the chrMT list, plus `PREFIX.annotation.gff3`
and a run log. Successful runs remove intermediate work; annotation/export
failures preserve previous final files and retain diagnostic work.

Set `EVIANN_ROUNDS=1`, `2`, or `3` with the module's Makefile (default `1`), or
pass the round count as the fifth Bash argument. Round 1 uses configured evidence;
each subsequent round follows Module 09's evidence strategy: use the preceding
round's PoFF transcripts and merge its full proteins with the bundled database,
then cluster with CD-HIT. Only the last round supplies the integrated nuclear
annotation. Each invocation starts fresh at Round 1.

The module's Makefile writes `LOG_DIR/PREFIX.annotation.done` after success and
skips current completed samples by default. Use `RESUME=no` to force annotation;
direct Bash invocation always runs. See the module documentation for marker
invalidation and reference-change handling.

```bash
cd Project_Template/aa.annotation
bash LRSDAY.aa.annotation.sh SAMPLE /absolute/path/SAMPLE.assembly.final.fa chrMT 8
```

See the module documentation for reference overrides, mitochondrial settings,
deployment, and cleanup behavior. Existing copied projects need the new module
and `scripts/integrate_annotation_gff3.py` installed together.

## Alternative EviAnn nuclear-gene module

`Project_Template/09.Nuclear_Gene_Annotation_eviann` is an alternative to the
MAKER/EVM-based `09.Nuclear_Gene_Annotation` module. Configure the prefix,
assembly, mitochondrial sequence names, transcript evidence, protein evidence,
and thread count at the top of its script, then run it from that module
directory. It runs EviAnn Case 2, adds tRNAscan-SE features, and writes the
standard LRSDAY nuclear-gene GFF3 plus protein, transcript, and PoFF files.
It also applies LRSDAY's CDS-integrity checks (start codon, stop codon, reading
frame, and internal stops), writes failed models as `pseudogene` and
`pseudogenic_transcript` in GFF3 column 3, and records the reasons in
`*.nuclear_genome.manual_check.list`. Pre-existing EviAnn pseudogene labels in
column 9 are canonicalized to the same column-3 feature types.
`install_dependencies.sh` downloads the official EviAnn GitHub release tarball
and installs its external minimap2 and HISAT2 dependencies. The module obtains
their paths and the tRNAscan-SE path from the generated `env.sh`. The runner
supports both LRSDAY's legacy tRNAscan-SE output and newer tRNAscan-SE versions
with native GFF3 output.

Each invocation performs **one annotation pass**. When neither
`<prefix>.nuclear_genome.PoFF.ffn` nor `<prefix>.nuclear_genome.pep.fa` exists in
the module directory, it uses the configured transcript and protein evidence.
When both exist, their contents take precedence over configured evidence:

1. Save both previous FASTAs in a new `<prefix>.eviann_evidence.XXXXXX` directory.
2. Use the saved `.PoFF.ffn` as transcript evidence.
3. Combine the saved `.pep.fa` with the uncompressed
   `$LRSDAY_HOME/data/Proteome_DB_for_annotation.CDhit_I95.fa`. Prefix their
   protein IDs with `<prefix>_previous_` and `DB_`, respectively, without
   changing the input sequences or descriptions.
4. Run `cd-hit -c 0.95 -n 5 -aS 0.90 -aL 0.90 -d 0`, using the module's
   thread count, and use `proteins.CDhit_I95.fa` as protein evidence.

CD-HIT therefore clusters the combined proteins at 95% identity with at least
90% alignment coverage of both sequences. Its representatives may come from
either input. The protein input is the raw `.pep.fa`, not the pseudogene-filtered
`.PoFF.faa`; no additional biological filtering is applied. Transcript and
protein evidence are prepared independently.

Install `cd-hit` on `PATH`, or set `CDHIT_BIN=/absolute/path/to/cd-hit`.
`CDHIT_MEMORY_MB` defaults to `16000` (MB); `0` requests unlimited memory.
These settings are needed only when previous outputs are reused; the LRSDAY
installer does not currently install CD-HIT. If one previous FASTA is missing,
empty, malformed, or has duplicate IDs, the module stops before annotation.
CD-HIT failure or empty output also stops the module without replacing the
previous annotation outputs.

The evidence directory retains both input snapshots, the combined protein FASTA,
the clustered FASTA and `.clstr` assignments, and `cd-hit.log`, including when
`debug=no`. Standard module-09 output names are unchanged and receive the new
annotation. A per-prefix `.LRSDAY.09.lock` directory excludes concurrent runs
of the same prefix; after an untrappable termination such as `SIGKILL`, remove
the stale lock only after confirming that no such run remains active.

For two rounds, run this module once with the initial evidence, then invoke it
again to reuse the generated FASTAs. Further invocations reuse the latest pair.
When using the yeast1k Make runner, preview target `09` with `make -n` and set
`RESUME=no` to force each pass; the default `RESUME=yes` skips a completed
module without examining evidence changes. After the desired final pass, use
`all RESUME=yes` to update downstream modules. Existing project copies need the
updated module script; changing `Project_Template` does not update them.

Module 09 and `scripts/run_eviann_case2.sh` isolate their Perl environment from
the legacy CPAN tree exported by `env.sh`. Inherited `PERL5LIB`, `PERLLIB`, and
`PERL5OPT` can make a different Perl load an incompatible `Encode.so` (for
example, `undefined symbol: Perl_xs_apiversion_bootcheck`). The EviAnn workflow
uses Perl's core libraries plus tRNAscan-SE's own `bin` and
`lib/tRNAscan-SE` directories, and checks `Encode` before preparing evidence or
removing runner results. Other LRSDAY modules keep their CPAN environment.

Set `PERL_BIN=/absolute/path/to/perl` to select an interpreter. Module 09's
helpers and Perl-based tRNAscan-SE use it explicitly; its directory is also
prepended to `PATH` for EviAnn's child commands. If a custom installation needs
extra Perl modules, set `EVIANN_PERL5LIB` to compatible library directories
(absolute paths separated by `:`). Those libraries must match the selected
Perl; an incompatible override fails the preflight and preserves old outputs.
Do not delete the shared CPAN tree to repair EviAnn.

For an existing server/project installation, deploy the updated Module 09
script, `scripts/run_eviann_case2.sh`, and **`scripts/eviann_perl_env.sh`**
together. Updating this local repository alone does not repair a server copy.

To use its results in module 14, change the three nuclear annotation paths in
`14.Gene_Orthology_Identification/LRSDAY.14.Gene_Orthology_Identification.sh`
from `09.Nuclear_Gene_Annotation` to `09.Nuclear_Gene_Annotation_eviann`.

## Module 07 reference centromeres

The 07.0 rescaffolding and 07.2 final-assembly dotplots now mark reference
centromeres with labelled red vertical guides. By default, the plot helper
finds each sequence in `data/S288C.centromere.fa` exactly once in the actual
reference FASTA (either strand). These mark reference positions, not query
centromere annotations. All 16 sequences match the bundled S288C ASM205763v1
reference uniquely.

Run the modules as usual. To disable the overlay, set
`REF_CENTROMERES_FASTA=none` before the module command. For a different reference,
set `REF_CENTROMERES_FASTA=/absolute/path/to/reference_centromeres.fa`; sequences
must be nonempty A/C/G/T and match uniquely, and FASTA IDs become plot labels.
Missing/ambiguous matches fail explicitly. No approximate annotation is inferred.
Use an absolute custom path because 07.0 changes its working directory.

The overlay uses the generated MUMmer chromosome offsets and orientations, not
assumed FASTA cumulative lengths. Enabled plots pass explicit `-R`/`-Q` FASTAs
so chromosome axes remain separate across MUMmer versions. Alignment parameters
and assembly sequences are unchanged. `none` retains the old plotting command.
The coordinate audit is `PREFIX.assembly.final.reference_centromeres.tsv` for
07.2, or `PREFIX.assembly.rescaffolded.reference_centromeres.tsv` inside the
07.0 work directory. Coordinates are 1-based inclusive; `plot_x` is the midpoint
in plot coordinates. This table remains after normal intermediate cleanup.

For existing retained plot inputs, regenerate only the PDF and audit table:

```bash
perl "$LRSDAY_HOME/scripts/fine_tune_gnuplot.pl" \
    -i PREFIX.assembly.final.filter.gp \
    -o PREFIX.assembly.final.filter_adjust.gp \
    -r /absolute/path/to/reference.fa -q PREFIX.assembly.final.fa \
    --centromeres "$LRSDAY_HOME/data/S288C.centromere.fa" \
    --centromere-table PREFIX.assembly.final.reference_centromeres.tsv
"$gnuplot_dir/gnuplot" < PREFIX.assembly.final.filter_adjust.gp
```

Run from the directory containing the `.fplot`/`.rplot` files referenced by the
`.gp`. The original `.gp` must contain a resolved reference axis; otherwise
regenerate it with `mummerplot --large --postscript -R reference.fa -Q query.fa
PREFIX.assembly.final.delta_filter -p PREFIX.assembly.final.filter`. If module
07.2 already cleaned the alignment/plot files (`debug="no"`), the PDF alone
cannot be replotted this way. Keep intermediates when later replotting is needed.

Module 07.0 also exports `PREFIX.assembly.final.dotplots_summary_table.tsv`
beside its final FASTA and PDF. It comes from the
`PREFIX.assembly.rescaffolded.delta_filter` file passed to `mummerplot`; that
source remains in the 07.0 work directory. The table has one row per sample
with the same `sample_id, Y, TRA, INS, DUP, complex, uncertain` columns as the
manual dotplot review table. Its entries are **automatic candidates**: a group
needs at least 10 kb covered on both axes, a 5 kb individual alignment, and
12% coverage of one local sequence band. Multiple large off-diagonal pairs
become `complex`;
single pairs use source-interval retention to distinguish relocation from
possible insertion/duplication. `Y` means no candidate reached these thresholds
and no reference ID seen in the filtered delta was absent on the assembly side.
Always review the PDF and alignment coordinates; these calls do not validate
junctions or distinguish biological variation from assembly errors.
Successful reruns remove older published `dotplot_alignments.tsv` and
`dotplot_summary.tsv` files for the same prefix.

Existing project copies need the updated 07.0/07.2 scripts and shared
`scripts/fine_tune_gnuplot.pl` and `scripts/summarize_dotplot_delta.py`. The
pipeline, Project_Template, and local proj_template_arg copies are synchronized
without changing their other settings.
Update 07.0 and `summarize_dotplot_delta.py` together in deployed copies;
older helper versions still require the removed auxiliary TSV arguments.

## Citations
Jia-Xing Yue & Gianni Liti. (2018) Long-read sequencing data analysis for yeasts. *Nature Protocols*, 13:1213–1231. 

Jia-Xing Yue, Jing Li, Louise Aigrain, Johan Hallin, Karl Persson, Karen Oliver, Anders Bergström, Paul Coupland, Jonas Warringer, Marco Cosentino Lagomarsino, Gilles Fischer, Richard Durbin, Gianni Liti. (2017) Contrasting evolutionary genome dynamics between domesticated and wild yeasts. *Nature Genetics*, 49:913-924.

## Release history
* v1.7.2 Released on 2023/03/20
* v1.7.1 Released on 2023/01/28
* v1.7.0 Released on 2022/12/31
* v1.6.0 Released on 2019/10/03
* v1.5.0 Released on 2019/05/13
* v1.4.0 Released on 2019/03/21
* v1.3.1 Released on 2019/01/22
* v1.3.0 Released on 2018/11/13
* v1.2.0 Released on 2018/10/15
* v1.1.0 Released on 2018/07/11
* v1.0.0 Released on 2018/02/04

## License
LRSDAY itself is distributed under the MIT license. A number of LRSDAY's dependencies (e.g. CAP3, MAKER, GATK, blat, RepBase, etc) are under more restricted licenses, for which commerical use of the software needs to be discussed with the corresponding developers.


## Requirements
### Hardware, operating system and network
This protocol is designed for a desktop or computing server running an x86-64-bit Linux operating system. Multithreaded processors are preferred to speed up the process since many steps can be configured to use multiple threads in parallel. For assembling and analyzing the budding yeast genomes (genome size = ~12.5 Mb), at least 16 Gb of RAM and 100 Gb of free disk space are recomended. More disk space is needed if you want to use LRSDAY to do Nanopore basecalling. When adapted for other eukaryotic organisms with larger genome sizes, the RAM and disk space consumption will scale up, majorly during *de novo* genome assembly (performed by [Canu](https://github.com/marbl/canu) by default. Plese refer to [Canu’s manual](http://canu.readthedocs.io/en/latest/) for suggested RAM and disk space consumption for assembling large genomes. Stable Internet connection is required for the installation and configuration of LRSDAY as well as for retrieving the test data.


### Software or library requirements
* bash (https://www.gnu.org/software/bash/)
* bzip2 and libbz2-dev (http://www.bzip.org/)
* cmake v3.2 or newer (https://cmake.org/)
* gcc and g++ v4.9.1 or newer (https://gcc.gnu.org/)
* ghostscript (https://www.ghostscript.com)
* git (https://git-scm.com/)
* gnu make (https://www.gnu.org/software/make/)
* gzip (https://www.gnu.org/software/gzip/)
* java runtime environment (JRE) v1.8.0 (https://www.java.com)
* perl v5.12 or newer (https://www.perl.org/)
* python v2.7.9 or newer (https://www.python.org/)
* python-devel
* python v3.7 or newer (https://www.python.org/)
* python3-devel
* tar (https://www.gnu.org/software/tar/)
* unzip (http://infozip.sourceforge.net/UnZip.html)
* virtualenv v15.1.0 or newer (https://virtualenv.pypa.io)
* wget (https://www.gnu.org/software/wget/)
* zlib and zlib-devel (https://zlib.net/)
