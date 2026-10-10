# aa.annotation

Annotate a reviewed yeast assembly with the LRSDAY 08–15 workflow, using
EviAnn for nuclear genes. Successful runs retain the same final file types as
module 15, plus the whole-assembly `PREFIX.annotation.gff3` and a run log,
and remove their intermediate files.

Run from `aa.annotation` in a copied LRSDAY project. Start with `make help`; the
Make wrapper supports a single assembly or a selected batch. Direct Bash
execution is also available below.

The input is an uncompressed, reviewed assembly FASTA. The prefix must match
`^[A-Za-z0-9_][A-Za-z0-9_.]*$`: dots are allowed after the first character;
hyphens are not allowed. Defaults are `chrMT`, eight threads, and one EviAnn
round; multiple mitochondrial contig names use `';'` separators.
The assembly can come from Module 04 or Module 07; this module performs no
assembly editing or manual-review steps.

## CRAQ correction before annotation

Run CRAQ through Module 04's reads-guided correction script. Its installed
launcher uses the existing Perl selected during dependency installation;
`CRAQ_PERL_BIN=/absolute/path/to/perl` selects that interpreter when running
`install_dependencies.sh`. CRAQ does not require `craq_conda_env/bin/perl`.
Its conda environment supplies the external tools, while the selected Perl
uses its compatible LRSDAY libraries.

From the copied project's `04.Reference-guided_Assembly_Scaffolding` directory:

```bash
bash LRSDAY.04.Reads-guided_Assembly_Correcting.sh SAMPLE READ_PREFIX 8 SAMPLE true
```

This corrects `SAMPLE.Final.fasta.raw.fa` using
`READ_PREFIX.trimmed.fastq.gz`, then rescaffolds the corrected FASTA to
`SAMPLE.assembly.final.fa`. Review the final assembly and dotplot before
annotating it. From the sibling `aa.annotation` directory:

```bash
make -n run PREFIX=SAMPLE ASSEMBLY=../04.Reference-guided_Assembly_Scaffolding/SAMPLE.assembly.final.fa THREADS=8
make run PREFIX=SAMPLE ASSEMBLY=../04.Reference-guided_Assembly_Scaffolding/SAMPLE.assembly.final.fa THREADS=8
```

Use the reviewed final assembly, which is the batch wrapper's default input,
rather than CRAQ's intermediate `SAMPLE/runAQI_out/out_correct.fa`.
`PERL_BIN` selects annotation's Perl separately; it must match annotation's
installed CPAN modules. Setting `CRAQ_PERL_BIN` during annotation does not
change the interpreter embedded in the CRAQ launcher.

## Quick start with Make

From this module directory, preview a single assembly, then remove `-n` to run:

```bash
make -n run PREFIX=SAMPLE ASSEMBLY=/absolute/path/assembly.fa THREADS=8
make run PREFIX=SAMPLE ASSEMBLY=/absolute/path/assembly.fa THREADS=8

# Two EviAnn rounds (use EVIANN_ROUNDS=3 for three).
make -n run PREFIX=SAMPLE ASSEMBLY=/absolute/path/assembly.fa EVIANN_ROUNDS=2
make run PREFIX=SAMPLE ASSEMBLY=/absolute/path/assembly.fa EVIANN_ROUNDS=2
```

### Batch annotation

For a batch, use a headerless TSV with unique prefixes in column 1; any other
columns are ignored, matching the reference annotation workflow. Blank rows
are rejected. Each input is `ASSEMBLY_DIR/PREFIX.assembly.final.fa`; the default
assembly directory is the sibling `04.Reference-guided_Assembly_Scaffolding`.

For example, a three-sample table can be created with:

```bash
printf 'SAMPLE_A\nSAMPLE_B\nSAMPLE_C\n' > prefixes.tsv
```

```bash
make -n all TABLE=/absolute/path/prefixes.tsv ROWS=1,2
make -j2 -k all TABLE=/absolute/path/prefixes.tsv ROWS=1,2 THREADS=8

# Select one row, or run all rows.
make all TABLE=/absolute/path/prefixes.tsv ROW=3
make -j2 -k all TABLE=/absolute/path/prefixes.tsv THREADS=8

# Preview assemblies from Module 07 instead.
make -n all TABLE=/absolute/path/prefixes.tsv ASSEMBLY_DIR=../07.Supervised_Final_Assembly
```

`ROW=1` selects one row; omit both selectors to run all rows. Supply at most
one of `ROW` and `ROWS`; `ROWS` must contain distinct existing row numbers.
Use either `TABLE` or `PREFIX`/`ASSEMBLY`. Both `run` and `all` support either
input mode. `make -j2` runs
two samples concurrently, each using `THREADS` threads. `-k` continues other
samples after a failure. For example, `-j2 THREADS=8` requests approximately
16 threads in total. With the default `RESUME=yes`, completed samples are skipped
when their `.annotation.done` marker matches the current inputs/settings and
all required retained outputs are present (genome FASTAs, GFF3s and run log
are nonempty; coding FASTAs and translation reports can legitimately be empty).
Use `RESUME=no` to force a fresh annotation, for example:

```bash
make all TABLE=/absolute/path/prefixes.tsv ROW=3 RESUME=no
```

The marker records the assembly/script paths and configuration, including
`EVIANN_ROUNDS`, threads, mitochondrial settings, cutoffs, and explicit reference
overrides. A changed assembly path or setting, newer assembly/module script or
explicit reference file, missing/empty output, or missing/invalid marker causes
a rerun. Adding samples, reordering table rows, or changing unused table columns
does not invalidate completed samples.
Bundled reference contents, `env.sh`, and installed shared helpers/tools are not
tracked by the marker; use `RESUME=no` after changing these dependencies.

Failures write `LOG_DIR/PREFIX.annotation.error` with captured output and
exit status; a successful retry removes that error report. The module manages
its final exports, run log, locks, scratch cleanup, and preservation on failure.

Use `make help` for defaults. Module configuration and reference overrides can
be supplied as Make variables, for example `INCLUDE_MITO=no` or
`TRANSCRIPT_EVIDENCE=/absolute/path/transcripts.fa`. `MODULE_DIR`,
`MODULE_SCRIPT`, `ASSEMBLY_DIR`, `OUTPUT_DIR`, and `LOG_DIR` are also configurable.
With Make, `LOG_DIR` defaults to `OUTPUT_DIR/logs`; override it to use another
log directory.
Quote command-line path assignments containing spaces. The Makefile's own
location must have no whitespace or Make metacharacters.

## Integrated workflow

This module integrates the stages from yeast1k's
`src/run_proj_kits/run_lrsday_annotation.mk` directly into one script:

1. Centromere annotation with Exonerate.
2. One to three EviAnn Case 2 nuclear annotation rounds (default one), including
   tRNAscan-SE, LRSDAY pseudogene checks, and PoFF preparation in each round.
   Round 1 uses configured transcript/protein evidence. Subsequent rounds match
   Module 09's reuse strategy: snapshot the preceding round's `.PoFF.ffn` as
   transcript evidence and its full `.pep.fa` as previous protein evidence.
   PoFF transcripts select the longest eligible transcript per gene and exclude
   pseudogenic models; proteins remain the full EviAnn output, not `.PoFF.faa`.
   Prefix previous protein IDs with `PREFIX_previous_` and bundled protein IDs
   with `DB_`, concatenate previous proteins first with
   `data/Proteome_DB_for_annotation.CDhit_I95.fa`, and run CD-HIT with
   `-c 0.95 -n 5 -aS 0.90 -aL 0.90 -d 0 -T THREADS -M CDHIT_MEMORY_MB`.
   The next round uses `proteins.CDhit_I95.fa`; custom Round 1 protein evidence
   does not replace the bundled database in this merge, matching Module 09.
   Only the last round supplies the nuclear annotation and PoFF/orthology inputs.
3. MFAnnot and tRNAscan-SE mitochondrial annotation, if enabled and present.
4. RepeatMasker/REannotate TE annotation, TY1/TY2 discrimination, and solo LTR
   refinement with the existing LRSDAY parameters.
5. HMMER X-element and BLAT Y′ annotation with the existing completeness cutoffs
   and Y′ overlap selection. Empty X/Y′ FASTAs skip MUSCLE.
6. ProteinOrtho/PoFF orthology mapping against the SGD reference.
7. Whole-assembly GFF3 integration in assembly sequence order, with parents
   before children. Preserve EviAnn pseudogene hierarchies, tRNAs, orthology
   names, repeat types, and attributes rather than passing nuclear features
   through the legacy gene-only integration sorter. The branch's existing Y′
   `Parent` query-cluster labels are retained as reference labels, exempt from
   feature-parent validation.

The implementation uses shared parsers and installed tools; it does not call
the old numbered module scripts or require the yeast1k Makefile at runtime.
Each annotation run starts at Round 1 with configured evidence. Evidence is reused
only between rounds within that invocation. Previous final GFF3 files are not
inputs for EviAnn reuse. Make can skip the complete sample using its marker;
direct Bash invocation always runs and does not maintain Make markers. Use
`RESUME=no` when returning to Make after running Bash with different settings.
Round outputs use separate directories inside the private work directory so the runner cannot
clean up the preceding round's evidence. Every round's GFF3, transcripts, and
proteins must exist and be nonempty before continuing. Reuse also requires valid,
nonempty PoFF transcripts and full proteins, and validated CD-HIT outputs. An
all-pseudogene final round is allowed, but cannot supply PoFF evidence to another
round. Failed rounds or evidence preparation stop the
invocation and preserve the previous final GFF3 and diagnostic work.

## Outputs, cleanup, and retries

Successful runs retain the module-15 final outputs in `OUTPUT_DIR`:

- `SAMPLE.assembly.chrMT.list`: configured mitochondrial contig names.
- `SAMPLE.nuclear_genome.tidy.fa` and `.tidy.gff3`: nuclear assembly and integrated annotation.
- `SAMPLE.nuclear_genome.tidy.cds.fa`, `.tidy.trimmed_cds.fa`, and `.tidy.pep.fa`: coding mRNA sequences and translated proteins.
- `SAMPLE.nuclear_genome.tidy.trimmed_cds.log` and `.tidy.manual_check.list`: translation trimming and manual-check reports.
- The same seven `SAMPLE.mitochondrial_genome.tidy.*` files when mitochondrial annotation is enabled and matching contigs exist. With `INCLUDE_MITO=no`, matching contigs still produce `.tidy.fa`, as in module 15 with no mitochondrial gene input. No mitochondrial files are retained when no matching contigs exist.

The existing combined output and Make logs are also retained:

- `SAMPLE.annotation.gff3`: combined nuclear and mitochondrial annotations.
- `logs/SAMPLE.annotation.log`: appended stage/tool output across Make invocations.
- `logs/SAMPLE.annotation.done`: completion marker created by Make only after
  successful annotation and validation of every required retained output.

The Make wrapper also writes `logs/SAMPLE.annotation.error` on failure, containing
captured command output and the exit status. A failed annotation has no completion
marker; a successful retry publishes the marker atomically and removes the error.
These log/error paths are relative to `OUTPUT_DIR` with the default Make
settings; both follow `LOG_DIR` when overridden. Direct Bash execution defaults
to keeping the run log in `OUTPUT_DIR`, unless `LOG_DIR` is supplied.

Compartment GFF3 exports use the same full-record integrator as the combined
GFF3, preserving EviAnn pseudogenes, IDs, attributes and hierarchy. Coding FASTAs
include `gene`/`mRNA` models with CDS features and use module-15
`gene|mRNA|Name` headers (missing `Name` falls back to `ID`). Pseudogenic and
noncoding models remain in GFF3 and do not produce coding sequences. CDS pieces
are concatenated by genomic coordinate and reverse-complemented on the minus
strand, matching module 15's extraction convention. The existing
`cds2protein.pl` generates trimmed CDS, proteins and reports with table 1 for
nuclear genes and `MITO_GENETIC_CODE` for mitochondrial genes. Coding FASTAs may
be empty when no coding models remain; reports may be empty when no issues occur.

All exports and intermediate files are generated in a new
`.SAMPLE.aa.annotation.work.XXXXXX` directory under `OUTPUT_DIR` (the module
directory by default). Every required export is validated before publication.
Each file atomically replaces its previous output; the combined GFF3 is published
last, and Make writes its completion marker only after the full set is checked.
Publication of the set is not a single filesystem transaction. Successful reruns
remove obsolete mitochondrial exports for this prefix when contigs disappear or
mitochondrial annotation is disabled. The work directory is then removed. Inputs,
references, old numbered-module outputs, and unrelated files are preserved. On failure, the
work directory remains for diagnosis; annotation/export failures preserve
the previous final files before publication.
Inspect the log, the Make error report when present, and the diagnostic work
path printed on failure. Fix the cause and repeat the same command to retry.
Failed-run work is retained until a successful retry. After publishing its final
outputs, a successful run removes its own work directory and earlier failed-work
directories for the same exact prefix while still holding the prefix lock.
Other prefixes, unrelated directories and directory symlinks are preserved.

The `.SAMPLE.aa.annotation.lock` directory prevents concurrent annotation runs of
one prefix into the same output directory. Make additionally holds
`.SAMPLE.annotation.make.lock` in `OUTPUT_DIR` while checking completion and
running/publishing the marker. Different prefixes can run concurrently.
After an untrappable termination, remove a stale lock only after confirming
that no corresponding run remains active.

## Configuration

Use Make variables with the wrapper, or environment variables for direct Bash
execution. Paths can be absolute or relative to the invocation directory;
absolute paths are recommended.

| Setting | Default | Purpose |
| --- | --- | --- |
| `THREADS` | `8` | Threads per sample; positional argument in Bash mode |
| `EVIANN_ROUNDS` | `1` | Number of nuclear EviAnn rounds: `1`, `2`, or `3`; optional fifth Bash argument overrides the environment |
| `RESUME` | `yes` | Make only: skip current completed samples; `no` forces annotation |
| `CHRMT_TAG` | `chrMT` | Mitochondrial sequence names; positional argument in Bash mode |
| `INCLUDE_MITO` | `yes` | Annotate matching mitochondrial contigs; `no` disables it |
| `MITO_GENETIC_CODE` | `3` | Mitochondrial translation table |
| `PROTEINORTHO_SEARCH` | `diamond` | Orthology backend: `diamond` or `blastp` |
| `X_COMPLETENESS_CUTOFF` | `300` | X-element completeness cutoff, bp |
| `Y_COMPLETENESS_CUTOFF` | `3500` | Y′ completeness cutoff, bp |
| `OUTPUT_DIR` | Module directory | Final exports, locks, and scratch |
| `LOG_DIR` | `OUTPUT_DIR/logs` with Make; `OUTPUT_DIR` with Bash | Run logs and Make failure reports |
| `LRSDAY_HOME` | Two levels above the module script | Installed LRSDAY root |
| `PERL_BIN` | `perl` on `PATH` after loading `env.sh` | Interpreter matching the installed CPAN XS modules |
| `CDHIT_BIN` | `cd-hit` on `PATH` | Protein clustering executable for later rounds |
| `CDHIT_MEMORY_MB` | `16000` | CD-HIT memory limit in MB; nonnegative integer |

For example:

```bash
make run PREFIX=SAMPLE ASSEMBLY=/absolute/path/assembly.fa \
    INCLUDE_MITO=no OUTPUT_DIR=/absolute/path/results

make run PREFIX=SAMPLE ASSEMBLY=/absolute/path/assembly.fa \
    'CHRMT_TAG=chrMT_1;chrMT_2' THREADS=8
```

### Direct Bash execution

```bash
bash LRSDAY.aa.annotation.sh SAMPLE /absolute/path/assembly.fa chrMT 8

# Two rounds; omit the fifth argument for one round by default.
bash LRSDAY.aa.annotation.sh SAMPLE /absolute/path/assembly.fa chrMT 8 2
```

Omit all three optional arguments to use `chrMT`, eight threads, and one round.
`EVIANN_ROUNDS` can also be set through the environment when the fifth argument
is omitted. Other overrides are supplied through the environment:

```bash
INCLUDE_MITO=no OUTPUT_DIR=/absolute/path/results \
    bash LRSDAY.aa.annotation.sh SAMPLE /absolute/path/assembly.fa chrMT 8
```

### Reference overrides

These defaults are under `$LRSDAY_HOME/data/` and match the reference workflow:

| Override | Bundled file |
| --- | --- |
| `CENTROMERE_QUERY` | `S288C.centromere.fa` |
| `TRANSCRIPT_EVIDENCE` | `SGDref.PoFF.ffn` |
| `PROTEIN_EVIDENCE` | `Proteome_DB_for_annotation.CDhit_I95.fa` |
| `TE_LIBRARY` | `TE_lib.v20221221.tidy.fa` |
| `LTR_LIBRARY` | `TE_lib.v20221221.LTRonly.tidy.fa` |
| `X_HMM_QUERY` | `S288C.X_element.hmm` |
| `Y_QUERY` | `Yprime12clusters_header-renamed.fasta` |
| `REF_POFF_FAA` | `SGDref.PoFF.faa` |
| `REF_POFF_GFF` | `SGDref.PoFF.gff` |

Add `TRANSCRIPT_EVIDENCE=/absolute/path/transcripts.fa` to a Make command to
use custom Round 1 transcript evidence, for example. `PROTEIN_EVIDENCE` likewise
affects only Round 1; subsequent rounds use the immediately preceding outputs.

## Perl loader errors on the server

An error such as `Encode.so: undefined symbol: Perl_xs_apiversion_bootcheck`
strongly indicates a mismatch between the running Perl and a compiled XS module.
LRSDAY's generated `env.sh` adds `build/cpanm/perlmods/lib/perl5` to `PERL5LIB`;
those binaries must match the Perl interpreter used to build them. Activating
another Conda/module environment or copying the installation between servers
can change that pairing.

The integrated module checks `Config`, `Encode`, and `Getopt::Long` before
annotation starts. The log records the selected executable, Perl version,
architecture, and loaded `Encode.pm` path. A failed probe preserves the old
final GFF3 and reports the incompatibility before launching annotation tools.
This probe does not validate every external tool's Perl dependencies.

From the remote LRSDAY installation root, inspect the active runtime:

```bash
source ./env.sh
type -a perl
perl -V:version -V:archname
perl -MEncode -e 'print "$^X\n$INC{q(Encode.pm)}\n"'

# Test the system Perl against the same LRSDAY libraries.
/usr/bin/perl -MEncode -e 'print "$^X\n$INC{q(Encode.pm)}\n"'
```

Select the interpreter used for the existing CPAN build. For example, if the
system-Perl probe succeeds and it is the matching installed runtime:

```bash
make run PREFIX=SAMPLE ASSEMBLY=/absolute/path/assembly.fa PERL_BIN=/usr/bin/perl
```

`PERL_BIN` controls the module's shared-helper calls; its installation directory
is also preferred on child processes' `PATH`. External scripts with an absolute
Perl shebang retain their own interpreter. Use a consistent installed runtime
for their dependencies as well.

If no available interpreter matches the compiled tree, rebuild the CPAN
modules for the chosen Perl in a separate environment/tree and update its
configuration. Do not delete `Encode.so` or globally clear `PERL5LIB` to bypass
this error: other LRSDAY annotation tools need those installed dependencies.
Deploy the updated module script and Makefile to the copied remote project;
local template edits do not change an existing server copy.

## Deployment and checks

The copied project should be directly under the LRSDAY installation, with its
generated `env.sh` two directories above this script. Set `LRSDAY_HOME` for a
different layout. Deploy `Makefile` and `LRSDAY.aa.annotation.sh` into the copied project's
`aa.annotation/` directory, and `scripts/integrate_annotation_gff3.py` into the
installation's `scripts/` directory. Existing copied projects do not update
automatically. A real run needs
the configured x86-64 Linux LRSDAY dependencies and Python 3. Local mocked
fixtures verify orchestration and cleanup, not biological tool behavior.

Checks from the LRSDAY repository root:

```bash
bash -n pipelines/LRSDAY.aa.annotation.sh
bash Project_Template/aa.annotation/LRSDAY.aa.annotation.sh --help
make -f Project_Template/aa.annotation/Makefile help
python3 checks/test_aa_annotation.py
python3 checks/test_aa_annotation_make.py
```
