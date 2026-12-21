tr <- which(partition=='train')
va0 <- which(partition=='validation')
te0 <- which(partition=='test')
x <- as.matrix(aes[,features])
y <- aes$domain1_score
stopifnot(all(is.finite(x)),all(is.finite(y)),length(tr)==1098,length(va0)==235,length(te0)==236)
if (mode=='quick') {
  ref <- input('07_mlp_predictions.csv')
  i <- match(aes$essay_id,ref$essay_id)
  stopifnot(!anyDuplicated(ref$essay_id),length(i)==nrow(ref),identical(ref$partition[i],partition))
  teacher <- ref$MLP[i]
} else {
  clear_session()
  va <- va0
  set_random_seed(seed)
  mlp <- build_mlp(hp)
  checkpoint <- file.path(output, "best_mlp.keras")
  mlp |> fit(x[tr, ], y[tr], validation_data = list(x[va, ], y[va]), epochs = 1000L,
             batch_size = 128L, verbose = 2, callbacks = list(
               callback_model_checkpoint(checkpoint, monitor = "val_loss", save_best_only = TRUE),
               callback_early_stopping(monitor = "val_loss", patience = 100L, min_delta = 0.01)))
  mlp <- load_model(checkpoint, compile = FALSE)
  teacher <- numeric(nrow(x))
  for (ix in list(tr,va0,te0)) {
    teacher[ix] <- as.numeric(predict(mlp,x[ix,,drop=FALSE],batch_size=128L,verbose=0))
  }
  save_table(tibble(essay_id=aes$essay_id,partition,MLP=teacher),'refit_predictions.csv')
  teacher <- input('refit_predictions.csv',output)$MLP
}
stopifnot(all(is.finite(teacher)))
make_part <- function(ix) mutate(aes[ix,features],MLP=teacher[ix])
train <- make_part(tr)
validation <- make_part(va0)
test <- mutate(make_part(te0),human=y[te0])
