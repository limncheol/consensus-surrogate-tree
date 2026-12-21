# Run from the repository root with Rscript --vanilla reproduce.R [quick|standard|full]
args <- commandArgs(trailingOnly = TRUE)
mode <- if (length(args)) tolower(args[[1]]) else "quick"
if (length(args) > 1L || !mode %in% c("quick", "standard", "full")) {
  stop("Choose quick, standard or full.")
}
if (!file.exists("code/00_run_analysis.R")) stop("Run this script from the repository root.")
packages <- c("readr", "dplyr", "tibble", "rpart", "Metrics")
if (mode != "quick") packages <- c(packages, "keras3", "reticulate")
missing_pkgs <- packages[!vapply(packages, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing_pkgs)) stop("Install these R packages first: ", paste(missing_pkgs, collapse = ", "))

out_dir <- file.path(getwd(), "results", mode)
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
Sys.setenv(CST_OUTPUT = out_dir)
# The capsule scripts use source() to share objects in a single R session.
source("code/00_run_analysis.R", chdir = TRUE)

# Compare the 35 table entries at the precision used in the paper.
read_result <- function(path, name) read.csv(file.path(path, paste0(name, ".csv")), stringsAsFactors = FALSE)
by_key <- function(x, field, keys) {
  stopifnot(!anyDuplicated(x[[field]]), setequal(x[[field]], keys))
  x[match(keys, x[[field]]), , drop = FALSE]
}
entries <- function(path) {
  h <- read_result(path, "Table1")
  f <- by_key(read_result(path, "Table2"), "model", c("GST", "CST"))
  p <- by_key(read_result(path, "Table3"), "model", c("MLP", "GST", "CST"))
  j <- by_key(read_result(path, "Table4"), "method", c("GST", "CST"))
  r <- read_result(path, "root_split_variables")
  stopifnot(nrow(h) == 1, !anyDuplicated(r[c("method", "repetition")]))
  settings <- c(architecture = h$architecture, regularization = sprintf("%.4f / %.4f", h$L1, h$L2),
                optimizer = h$optimizer, loss = h$loss, activation = h$activation,
                search_epochs = h$search_epochs, final_epochs = paste(h$max_epochs, h$patience > 0),
                batch_size = h$batch_size, initializer = h$kernel_initializer)
  fidelity <- setNames(sprintf("%.3f", f$test_fidelity_R2_to_original_model), f$model)
  performance <- cbind(MSE = sprintf("%.2f", p$test_MSE), QWK = sprintf("%.3f", p$test_QWK),
                       exact_pct = sprintf("%.1f", 100 * p$exact_agreement_rate),
                       within_1_pct = sprintf("%.1f", 100 * p$adjacent_1_agreement_rate),
                       within_2_pct = sprintf("%.1f", 100 * p$adjacent_2_agreement_rate),
                       Pearson_r = sprintf("%.3f", p$test_Pearson_r))
  stability <- cbind(repetitions = as.integer(table(factor(r$method, levels = j$method))),
                     pairs = j$n_pairs, Jaccard = sprintf("%.3f", j$mean_jaccard))
  flatten <- function(m, models) setNames(as.vector(m), as.vector(outer(models, colnames(m), paste)))
  unlist(list(Table1 = settings, Table2 = fidelity, Table3 = flatten(performance, p$model),
              Table4 = flatten(stability, j$method)))
}
expected <- entries("reference")
computed <- entries(out_dir)
stopifnot(length(expected) == 35L, identical(names(expected), names(computed)))
audit <- data.frame(item = names(expected), reference = unname(expected), computed = unname(computed),
                    matches = unname(computed == expected))
write.csv(audit, file.path(out_dir, "table_checks.csv"), row.names = FALSE)
pass <- !is.na(audit$matches) & audit$matches
message(sprintf("Tables 1-4: %d/35 entries match. See results/%s/table_checks.csv", sum(pass), mode))
if (!all(pass)) {
  print(audit[!pass, ], row.names = FALSE)
  if (mode == "quick") stop("Quick results differ from the reference tables.")
}
