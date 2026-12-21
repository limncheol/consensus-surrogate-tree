# Input data

The inputs cover Grade 7 writing from [The Hewlett Foundation Automated Essay Scoring competition, Essay Set 7](https://www.kaggle.com/competitions/asap-aes/data). The 895 essays in the original validation and test files form the feature selection sample. The 1,569 essays in the original training file form the scored sample. The two samples play different roles in this study.

| File | Rows | Role |
| --- | ---: | --- |
| [01_unscored_features.csv](01_unscored_features.csv) | 895 | 108 Coh-Metrix measures for feature selection. |
| [02_scored_essays.csv](02_scored_essays.csv) | 1,569 | The same 108 measures and the human total score, `domain1_score`, on a 0–24 scale. |
| [03_selected_features.csv](03_selected_features.csv) | 49 | Ordered predictor names after filtering. |
| [04_essay_splits.csv](04_essay_splits.csv) | 1,569 | Assignment to training (1,098), validation (235) or test (236). |
| [05_training_folds.csv](05_training_folds.csv) | 1,098 | Five cross-validation folds within training. |
| [06_mlp_cv_losses.csv](06_mlp_cv_losses.csv) | 200 | Candidate configurations and five held-out losses per configuration. |
| [07_mlp_predictions.csv](07_mlp_predictions.csv) | 1,569 | Continuous MLP predictions for the scored sample. |

## Identifiers and processing

The files use local row numbers. Join the scored records by `essay_id`. The unscored sample has its own `TextID` sequence, which must never be joined to `essay_id`. Preserve row and feature order to reproduce the partitions and tie handling. Original essay identifiers, essay text and individual rater scores are excluded.

Both feature matrices contain finite values throughout. On the unscored sample, min–max scaling precedes variance filtering. Features with variance at most .01 are removed, leaving 92. The correlation filter removes a column if its absolute Pearson correlation exceeds .70 with any earlier column among those 92. Training uses the 49 selected features in their original units.

The split, folds and search plan use seed 123. The archived search contains 221 missing fold losses and one infinite loss. A candidate must have five finite losses to be eligible. The scripts preserve the excluded records and select the minimum mean loss among the 151 eligible candidates.

## Use and limits

These files support replication of a comparison on one prompt. The MLP predictions are fixed in the default analysis. They are the targets for the surrogate models. Evaluation against human scores uses the held-out test essays. The reference results do not establish generalization to other prompts or student populations.

The files are available under [CC BY 4.0](LICENSE). The original essays are subject to the separate [ASAP rules](https://www.kaggle.com/competitions/asap-aes/rules). Obtain the source corpus from the competition page.
