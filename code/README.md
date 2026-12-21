# A Consensus Surrogate Tree for Explainable Automated Essay Scoring

Jincheol Lim¹ and Baicheng Lin² (corresponding author)

¹ School of Liberal Studies, Sejong University, Seoul, 05006 Republic of Korea  
² Department of Education, Sejong University, Seoul, 05006 Republic of Korea

## Reproduce Tables 1–4

Click Reproducible Run. The default Quick run uses the archived multilayer perceptron (MLP) predictions. It fits the global surrogate tree (GST) and the consensus surrogate tree (CST) from scratch, scores both on 236 held-out essays and repeats the root selection experiment 100 times.

Open comparison.csv in the latest run. Its seven rows compare the computed fidelity, quadratic weighted kappa (QWK) and root stability values with the manuscript at three decimal places. Use the four CSVs below to inspect every manuscript table.

| Manuscript | Output | What to check in Quick mode |
| --- | --- | --- |
| Table 1 | `Table1.csv` | Candidate 74 in `best_hyperparameters.csv`. Architecture 49–128–48–32–1, mean validation loss 9.998. |
| Table 2 | `Table2.csv` | Fidelity R² against MLP predictions. GST .815, CST .834. |
| Table 3 | `Table3.csv` | QWK against human scores. MLP .709, GST .610, CST .650. Multiply agreement fractions by 100 for percentages. |
| Table 4 | `Table4.csv` | Mean pairwise Jaccard similarity of the root variable. GST .818, CST .904. |

## Results file guide

Quick writes 18 files to `/results`. The four table files are listed above. The other 14 files are listed below. Code Ocean also displays the console log as `output` and may display a build log when it creates the environment.

| File | How to use it |
| --- | --- |
| `comparison.csv` | Check the seven headline metrics. This check covers R², QWK and root Jaccard only. |
| `04_essay_splits.csv`, `05_training_folds.csv` | Recreated split and training folds. The files with the same names in `/data` are the archived references. |
| `random_search_plan_200.csv`, `best_hyperparameters.csv` | Inspect the 200 candidate settings and the selected configuration. |
| `GST_nodes.csv`, `CST_nodes.csv` | Inspect GST node summaries and the selected CST split rules. |
| `CST_votes.csv`, `CST_path.csv` | Check bootstrap votes and validation fidelity for each candidate size. |
| `test_predictions.csv` | Recompute Tables 2–3 from human scores and predictions for the 236 test essays. |
| `root_split_variables.csv`, `root_jaccard_all_pairs.csv` | Recompute Table 4 from 100 root selections and 4,950 pairs per method. |
| `mode.txt`, `sessionInfo.txt` | Confirm the run mode, R version and loaded packages. |

Additional outputs. Standard and Full also write `feature_filter.csv`, `best_mlp.keras` and `refit_predictions.csv`. Full also writes `mlp_random_search_results.csv`.

The CSVs retain numerical precision and use model names as keys. Table 1 stores the settings in one row. In Table 3, round MSE to two decimals, QWK and Pearson r to three decimals, and agreement percentages to one decimal. In Table 4, match the rows by method because their order can differ from the manuscript.

## Choose a run mode

Set `CST_MODE` in the capsule environment or use the commands below from `/code`. Each mode uses the same train, validation and test assignments. The default is `quick`.

| Command | Feature selection | MLP configuration | MLP predictions |
| --- | --- | --- | --- |
| `bash run.sh quick` | Load feature list | Select from archived fold losses | Load archived predictions |
| `bash run.sh standard` | Recompute | Select from archived fold losses | Retrain |
| `bash run.sh full` | Recompute | Repeat the search | Retrain |

Full fits 200 configurations on five folds for 350 epochs each before final training. Allow time for 1,000 fits. Retrained scores can vary across platforms. In Quick and Standard, Table 1 uses the five recorded losses per configuration. Of the 200 archived configurations, 151 had finite losses on every fold. The model with the lowest mean loss among those 151 was selected.

## Follow the analysis

`run.sh` launches `00_run_analysis.R`. The numbered scripts share an R session. To inspect the proposed algorithm, start with `fit_consensus_tree()` in `cst_and_metrics.R`.

| Script in /code | Purpose |
| --- | --- |
| `01_select_features.R` | Filter 108 features to 92 by scaled variance and to 49 by absolute correlation. Use the original feature values for prediction. |
| `02_tune_mlp.R` | Recreate the split, folds and search plan with seed 123. Select the MLP configuration for Table 1. |
| `03_predict_mlp.R` | Load fixed MLP scores or train the network and retain the checkpoint with the lowest validation loss. |
| `04_fit_gst_cst.R` | Fit both trees on 1,098 essays. Select CST size on 235 validation essays and evaluate on the test set for Tables 2–3. |
| `05_root_stability.R` | Fit depth-one trees on 100 paired subsamples of 878 training essays for Table 4. |
| `cst_and_metrics.R` | Implement CST fitting, prediction, fidelity and human-score agreement. |

At each eligible node, the CST counts the splitting variables from 50 bootstrap stumps. Ties follow the feature order. The chosen variable is split on the original node sample. Inspect `CST_votes.csv` for the votes, `CST_nodes.csv` for the rules and `CST_path.csv` for validation scores by tree size. Individual test predictions are in `test_predictions.csv`.

For stability, both methods use the same subsamples. The MLP scores, validation set and sequence of internal bootstrap seeds stay fixed. The 4,950 pairs per method share subsamples. This analysis covers only the root split. See `root_split_variables.csv` and `root_jaccard_all_pairs.csv`.

## Input data

The inputs begin with Coh-Metrix features from ASAP Essay Set 7. Raw essays, original identifiers and individual rater scores are excluded. Preserve the row and column order. The local `essay_id` links scored essays across files. `TextID` belongs to the separate unscored sample.

| File in /data | Contents |
| --- | --- |
| `01_unscored_features.csv` | 895 unscored essays used for feature selection only. |
| `02_scored_essays.csv` | 1,569 rows of linguistic features and human scores (`domain1_score`). |
| `03_selected_features.csv` | Ordered list of 49 predictors. |
| `04_essay_splits.csv` | Training, validation or test assignment for each scored essay. |
| `05_training_folds.csv` | Five-fold assignment for the 1,098 training essays. |
| `06_mlp_cv_losses.csv` | Hyperparameters and held-out losses for all 200 candidates. |
| `07_mlp_predictions.csv` | Fixed continuous MLP predictions for all three partitions. |

The primary analysis restores archived predictions to the original float32 precision. The stability experiment uses the CSV values as read by readr.

## Source and licenses

The study uses Essay Set 7 from [The Hewlett Foundation Automated Essay Scoring competition](https://www.kaggle.com/competitions/asap-aes/data). The capsule contains derived features, essay scores and analysis files. It excludes the original essays, which remain subject to the [ASAP competition rules](https://www.kaggle.com/competitions/asap-aes/rules).

The code uses the MIT License. The data supplied in the capsule use [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). When reusing the data, credit Jincheol Lim and Baicheng Lin, cite this capsule and the original ASAP source, link to the license and indicate any changes.

## Environment

The capsule uses R 4.5.1. See `sessionInfo.txt` and `mode.txt` for each run. Quick requires readr, dplyr, tibble, rpart and Metrics. Standard and Full also use keras3 and reticulate with TensorFlow.

For local use, keep `code`, `data` and `results` as sibling directories. Use a fresh output directory per run. To retrain locally, install `requirements.txt` in a Python 3.11 environment and set `RETICULATE_PYTHON` to its interpreter before starting R. The reference backend uses Keras 3.15.1 and TensorFlow 2.21.0.
