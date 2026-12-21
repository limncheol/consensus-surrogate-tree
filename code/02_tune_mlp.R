seed <- 123L
aes <- input('02_scored_essays.csv')
stopifnot(identical(aes$essay_id,as.numeric(seq_len(1569))),all(features %in% names(aes)))
out <- output
set.seed(seed)
n <- nrow(aes)
n_train <- round(0.70 * n)
n_val <- round(0.15 * n)
partition <- sample(rep(c("train", "validation", "test"), c(n_train, n_val, n - n_train - n_val)))
train <- which(partition == "train")
x <- as.matrix(aes[train, features])
y <- aes$domain1_score[train]
stopifnot(is.numeric(x), all(is.finite(x)), is.numeric(y), all(is.finite(y)))


write_csv(data.frame(essay_id = aes$essay_id, partition), file.path(out, "04_essay_splits.csv"))
fold <- sample(rep(1:5, length.out = length(train)))
write_csv(data.frame(essay_id = aes$essay_id[train], fold), file.path(out, "05_training_folds.csv"))

# Test 200 combinations on the same five training folds.
grid <- expand.grid(activation = c("selu", "elu", "relu", "tanh", "sigmoid", "exponential"),
                    optimizer = c("adam", "sgd", "adadelta", "adamax", "nadam"),
                    l1 = seq(0.0035, 0.0125, length.out = 10),
                    l2 = seq(0.0035, 0.0125, length.out = 10),
                    hidden_layers = 2:5, first_units = c(128, 256), last_units = c(16, 32),
                    stringsAsFactors = FALSE)
plan <- grid[sample.int(nrow(grid), 200L), ]
plan$search_id <- seq_len(nrow(plan))
write_csv(plan, file.path(out, "random_search_plan_200.csv"))


split_ref <- input('04_essay_splits.csv')
fold_ref <- input('05_training_folds.csv')
stopifnot(identical(split_ref$essay_id,aes$essay_id),identical(split_ref$partition,partition),
          identical(fold_ref$essay_id,aes$essay_id[train]), all(fold_ref$fold==fold))
build_mlp <- function(hp) {
  first <- hp$first_units
  last <- hp$last_units
  middle <- round((first / 2 + last) / 2)
  widths <- switch(as.character(hp$hidden_layers),
                   "2" = c(first, last), "3" = c(first, middle, last),
                   "4" = c(first, middle, last, last / 2),
                   "5" = c(first, first / 2, middle, last, last / 2))
  model <- keras_model_sequential(input_shape = c(ncol(x))) |> layer_batch_normalization()
  for (width in widths) {
    model <- model |> layer_dense(units = as.integer(width), activation = hp$activation,
      kernel_initializer = "glorot_normal",
      kernel_regularizer = regularizer_l1_l2(l1 = hp$l1, l2 = hp$l2))
  }
  model <- model |> layer_dense(units = 1L, activation = "linear", kernel_initializer = "glorot_normal")
  model |> compile(optimizer = hp$optimizer, loss = "mse")
  model
}


if (mode=='full') {
  scores <- matrix(NA_real_, nrow(plan), 5L, dimnames = list(NULL, paste0("fold", 1:5, "_loss")))
  for (i in seq_len(nrow(plan))) {
    for (k in 1:5) {
      clear_session()
      set_random_seed(seed + 10L * i + k)
      model <- build_mlp(plan[i, ])
      held_out <- fold == k
      model |> fit(x[!held_out, , drop = FALSE], y[!held_out], epochs = 350L, batch_size = 128L, verbose = 0)
      # Keras evaluation loss includes MSE and the hidden-layer L1/L2 penalties.
      evaluation <- keras3::evaluate(model, x[held_out, , drop = FALSE], y[held_out],
                                     batch_size = 128L, verbose = 0)
      scores[i, k] <- as.numeric(evaluation[["loss"]])
    }
    done <- seq_len(i)
    losses <- scores[done, , drop = FALSE]
    results <- data.frame(plan[done, ], CV_loss = rowMeans(losses), CV_loss_SD = apply(losses, 1, sd), losses)
    write_csv(results, file.path(out, "mlp_random_search_results.csv"))
    message(sprintf("Candidate %d/200: CV loss = %.4f", i, results$CV_loss[i]))
  }
} else {
  results <- input('06_mlp_cv_losses.csv')
  stopifnot(nrow(results)==200L)
  for (nm in names(plan)) stopifnot(isTRUE(all.equal(plan[[nm]],results[[nm]],tolerance=1e-12)))
}
# Recompute the selection criterion from the five held-out losses.
loss <- as.matrix(results[paste0('fold',1:5,'_loss')])
results$CV_loss <- rowMeans(loss)
results$CV_loss_SD <- apply(loss,1,sd)
valid <- which(is.finite(results$CV_loss))
stopifnot(length(valid)>0)
hp <- results[valid[which.min(results$CV_loss[valid])],,drop=FALSE]
if (mode!='full') stopifnot(hp$search_id==74, length(valid)==151)
save_table(hp,'best_hyperparameters.csv')
first <- hp$first_units
last <- hp$last_units
middle <- round((first/2+last)/2)
width <- switch(as.character(hp$hidden_layers),'2'=c(first,last),'3'=c(first,middle,last),
                '4'=c(first,middle,last,last/2),'5'=c(first,first/2,middle,last,last/2))
t1 <- tibble(architecture=paste(c(length(features),width,1),collapse='-'),
             activation=hp$activation,optimizer=hp$optimizer,L1=hp$l1,L2=hp$l2,
             loss='MSE',kernel_initializer='Glorot normal',batch_size=128,
             search_epochs=350,max_epochs=1000,patience=100,min_delta=.01,
             mean_cv_loss=hp$CV_loss,sd_cv_loss=hp$CV_loss_SD,valid_candidates=length(valid),
             cv_source=if(mode=='full') 'retrained' else 'archived folds')
save_table(t1,'Table1.csv')
print(t1)
