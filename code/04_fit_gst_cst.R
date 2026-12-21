fit_gst <- function(X, y) {
  rpart::rpart(target ~ ., data = data.frame(target = y, X), method = "anova",
               control = rpart::rpart.control(minsplit = 20, minbucket = 7, cp = 0.01, maxdepth = 5, xval = 0))
}

SCORE_MIN <- 0L
SCORE_MAX <- 24L
features <- names(train)[1:49]
stopifnot(nrow(train)==1098,nrow(validation)==235,nrow(test)==236,
          identical(names(validation),names(train)),identical(names(test),c(names(train),'human')))
X <- as.data.frame(bind_rows(train,validation,test)[features])
pool <- seq_len(nrow(train))
va <- length(pool)+seq_len(nrow(validation))
te <- max(va)+seq_len(nrow(test))
# Restore the single precision of the original in-memory neural predictions.
single <- function(x) readBin(writeBin(x,raw(),size=4),'double',length(x),size=4)
gst <- fit_gst(X[pool,],single(train$MLP))
cst <- fit_consensus_tree(X[pool,],single(train$MLP),X[va,],single(validation$MLP),seed=10123L)
preds <- list(MLP=single(test$MLP), GST=as.numeric(predict(gst,X[te,])), CST=predict_consensus_tree(cst,X[te,]))
t2 <- bind_rows(lapply(preds[-1],function(v)score_fidelity(preds$MLP,v)),.id='model')
t3 <- bind_rows(lapply(preds,function(v)score_against_human(test$human,v)),.id='model')
write_csv(t2,file.path(output,'Table2.csv'))
write_csv(t3,file.path(output,'Table3.csv'))
write_csv(cst$validation_path,file.path(output,'CST_path.csv'))
write_csv(cst$split_log,file.path(output,'CST_nodes.csv'))
write_csv(cst$variable_log,file.path(output,'CST_votes.csv'))
print(t2);print(t3)

save_table(tibble(essay_id=aes$essay_id[te0],human=test$human,MLP=preds$MLP,GST=preds$GST,CST=preds$CST),'test_predictions.csv')
save_table(as.data.frame(gst$frame) |> rownames_to_column('node_id'),'GST_nodes.csv')
