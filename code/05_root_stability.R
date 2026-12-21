# The original stability script uses the CSV values read as doubles.
fixed <- bind_rows(train,validation)
out <- output
set.seed(123L)
samples <- replicate(100L, sample(pool, 878L, replace = FALSE), simplify = FALSE)
boxes <- c("MLP")
roots <- list()
for (k in seq_along(boxes)) {
  box <- boxes[k]
  y <- fixed[[box]]
  for (i in seq_along(samples)) {
    tr <- samples[[i]]
    if (i %% 10L==0L) message("Root replication ",i,"/100")
    gst <- rpart::rpart(target ~ ., data = data.frame(target = y[tr], X[tr, ]), method = "anova",
                        control = rpart::rpart.control(minsplit = 20, minbucket = 7, cp = 0.01, maxdepth = 1L, xval = 0))
    cst <- fit_consensus_tree(X[tr, ], y[tr], X[va, ], y[va],
                              maxdepth = 1L, seed = 123L + k * 10000L)
    roots[[length(roots) + 1L]] <- tibble(black_box = box, repetition = i, method = c("GST", "CST"),
      split_variable = c(na_if(as.character(gst$frame$var[1]), "<leaf>"),
                         if (any(cst$split_log$node_id == 1L))
                           cst$split_log$selected_variable[cst$split_log$node_id == 1L] else NA_character_))
  }
  message(box, ": 100 repetitions complete")
}
roots <- bind_rows(roots)
ij <- combn(seq_along(samples), 2L)
pairs <- roots |> group_by(black_box, method) |> group_modify(function(d, key) {
  v <- d$split_variable[match(seq_along(samples), d$repetition)]
  a <- v[ij[1, ]]; b <- v[ij[2, ]]
  # Same empty-set convention as 04: both unsplit = 1, just one unsplit = 0.
  tibble(repetition_i = ij[1, ], repetition_j = ij[2, ],
         jaccard = as.integer(ifelse(is.na(a) | is.na(b), is.na(a) & is.na(b), a == b)))
}) |> ungroup()
summary <- pairs |> group_by(black_box, method) |>
  summarise(n_pairs = n(), mean_jaccard = mean(jaccard), .groups = "drop")
stopifnot(nrow(roots) == 200L, nrow(pairs) == 9900L)
write_csv(roots, file.path(out, "root_split_variables.csv"))
write_csv(pairs, file.path(out, "root_jaccard_all_pairs.csv"))
write_csv(summary, file.path(out, "Table4.csv"))
print(summary)

writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
