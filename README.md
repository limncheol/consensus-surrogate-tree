# A Consensus Surrogate Tree for Explainable Automated Essay Scoring

Jincheol Lim¹ and Baicheng Lin² (corresponding author)  
¹ School of Liberal Studies, Sejong University · ² Department of Education, Sejong University

[Run the analysis](#run-the-analysis) · [Tables 1–4](#tables-14) · [CST algorithm](code/cst_and_metrics.R) · [Data and provenance](data/README.md) · [Capsule guide](code/README.md)

How closely can a single regression tree reproduce the scores of a multilayer perceptron (MLP)? This study compares a global surrogate tree (GST) with a consensus surrogate tree (CST) on ASAP Essay Set 7. The CST uses bootstrap votes to select each splitting variable, then estimates the cut point on the observations in that node.

## Run the analysis

Download the repository and extract it, or clone it with Git. From the repository root, run the following commands with R 4.5.x. The first command installs the five R packages needed for the default analysis.

```sh
Rscript --vanilla -e "install.packages(c('readr','dplyr','tibble','rpart','Metrics'), repos='https://cloud.r-project.org')"
Rscript --vanilla reproduce.R quick
```

Quick mode uses the archived cross-validation losses and MLP predictions. It selects the MLP configuration, fits both trees, evaluates them on 236 test essays and repeats the root selection experiment 100 times. All seven input files are included. Quick mode runs offline after package installation.

The last line should report `35/35`. Open `results/quick/table_checks.csv` to see each comparison at the precision reported in the paper. The [reference files](reference/) remain unchanged. The capsule's [comparison.csv](reference/comparison.csv) covers seven metrics. The [GitHub runner](reproduce.R) adds the 35-entry check across all four tables.

## Tables 1–4

| Table | Reference results | What was measured |
| --- | --- | --- |
| 1 | [MLP configuration](reference/Table1.csv) · [Fold losses](reference/best_hyperparameters.csv) | Candidate 74, architecture 49–128–48–32–1, mean loss 9.998 (SD 0.6884). |
| 2 | [Fidelity](reference/Table2.csv) | Agreement between continuous surrogate predictions and MLP predictions. |
| 3 | [Human scores](reference/Table3.csv) | MSE, quadratic weighted kappa (QWK), exact and adjacent agreement, and Pearson’s r. |
| 4 | [Root stability](reference/Table4.csv) · [Replication data](reference/root_split_variables.csv) | Exploratory comparison of the first split across 4,950 pairs of subsamples per method. |

| Model | Fidelity R² | MSE | QWK | Exact agreement | Within 1 point | Within 2 points | Pearson’s r | Root Jaccard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| MLP | — | 10.61 | .709 | 10.6% | 31.8% | 54.7% | .794 | — |
| GST | .815 | 13.45 | .610 | 9.3% | 28.8% | 51.7% | .723 | .818 |
| CST | .834 | 12.98 | .650 | 8.1% | 32.2% | 53.8% | .740 | .904 |

The test measures use the same 236 essays. MSE and Pearson’s r use continuous scores. QWK and agreement rates use predictions rounded to integers and clipped to 0–24. The Jaccard values concern only the root variable. Pairs share subsamples, so the 4,950 comparisons are dependent.

## How the CST selects a split

At the root, 46 of 50 bootstrap stumps selected `DESSC` and 4 selected `LDVOCD`. Refitting a stump on `DESSC` alone placed the cut at 10.5. Of the 1,098 training essays, 577 fell on the left and 521 on the right. The same procedure continues at each eligible node. The final CST has 26 terminal nodes, selected by fidelity on 235 validation essays.

[Bootstrap votes](reference/CST_votes.csv) · [CST nodes](reference/CST_nodes.csv) · [Validation by tree size](reference/CST_path.csv) · [GST nodes](reference/GST_nodes.csv)

## Training options

| Command from the repository root | Select features | Tune the MLP | Obtain MLP predictions |
| --- | --- | --- | --- |
| `Rscript --vanilla reproduce.R quick` | Load 49 predictors | Rank archived losses | Load predictions |
| `Rscript --vanilla reproduce.R standard` | Repeat selection | Rank archived losses | Retrain |
| `Rscript --vanilla reproduce.R full` | Repeat selection | Repeat five-fold search | Retrain |

Standard and Full require the R packages `keras3` and `reticulate`. Use a Python 3.11 virtual environment, install [the pinned dependencies](code/requirements.txt) with `python -m pip install -r code/requirements.txt`, and set `RETICULATE_PYTHON` to that environment’s Python executable before starting R. Each mode writes to its own directory under `results/`.

Full mode samples 200 of 48,000 configurations and fits each on five folds for 350 epochs per fit. In the archived search, 151 candidates had finite validation losses on all five folds. The selection criterion includes MSE and the L1 and L2 penalties. Retraining can vary across platforms. The full 1,000-fit search was not repeated during repository verification.

## Code and environment

| Stage | Source |
| --- | --- |
| Entry point | [Capsule driver](code/00_run_analysis.R) · [Shell script](code/run.sh) |
| 1. Feature selection | [Variance and correlation filters](code/01_select_features.R) |
| 2. Model selection | [Data split, training folds and random search](code/02_tune_mlp.R) |
| 3. MLP predictions | [Training, checkpoint selection and inference](code/03_predict_mlp.R) |
| 4. Surrogate trees | [GST and CST fitting](code/04_fit_gst_cst.R) · [CST functions and metrics](code/cst_and_metrics.R) |
| 5. Root stability | [Paired subsampling and Jaccard similarity](code/05_root_stability.R) |

The [Code Ocean guide](code/README.md) documents the original capsule layout. The capsule used R 4.5.1, readr 2.2.0, dplyr 1.2.1, tibble 3.3.1, rpart 4.1.27 and Metrics 0.1.4. The [postInstall script](environment/postInstall) is for building the Code Ocean image. Local runs use the instructions above.

## Data and licensing

The analysis begins with Coh-Metrix features derived from [ASAP Essay Set 7](https://www.kaggle.com/competitions/asap-aes/data). Original student essays are excluded under the [competition rules](https://www.kaggle.com/competitions/asap-aes/rules). See the [input file guide](data/README.md) for sample sizes, identifiers and data handling.

Code is distributed under the [MIT License](LICENSE). The supplied data and reference tables are covered by [CC BY 4.0](data/LICENSE). Please credit the authors and the original ASAP source and indicate any changes. [Citation metadata](CITATION.cff) is provided for the software.
