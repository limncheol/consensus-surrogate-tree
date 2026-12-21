# Preserve input order. Compare every retained variance-filter column with
# all preceding variance-filter columns, even those flagged by correlation.
w <- input('01_unscored_features.csv')
stopifnot(nrow(w)==895, ncol(w)==109)
raw_x <- as.matrix(w[,setdiff(names(w),'TextID')])
stopifnot(is.numeric(raw_x), all(is.finite(raw_x)))
z <- sweep(raw_x,2,apply(raw_x,2,min),'-')
rng <- apply(z,2,max)
scaled <- sweep(z,2,ifelse(rng==0,1,rng),'/')
v <- colMeans(sweep(scaled,2,colMeans(scaled),'-')^2)
r <- cor(scaled[,v>0.01,drop=FALSE])
r[lower.tri(r,diag=TRUE)] <- 0
features <- colnames(r)[colSums(abs(r)>0.70)==0]
stopifnot(ncol(r)==92L, length(features)==49L, identical(features,input('03_selected_features.csv')$feature))
save_table(tibble(feature=names(v),scaled_variance=unname(v),selected=names(v) %in% features),'feature_filter.csv')
message('Feature selection: 108 -> 92 -> 49')
