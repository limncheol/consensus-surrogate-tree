args <- commandArgs(trailingOnly=TRUE)
mode <- match.arg(if(length(args)) tolower(args[1]) else 'quick', c('quick','standard','full'))
output <- Sys.getenv('CST_OUTPUT','../results')
dir.create(output,recursive=TRUE,showWarnings=FALSE)
message('CST reproduction mode: ',mode)
library(readr)
library(dplyr)
library(tibble)
input <- function(name,dir='../data') read_csv(file.path(dir,name),show_col_types=FALSE)
save_table <- function(x,name) write_csv(x,file.path(output,name))
if (mode!='quick') {
  Sys.setenv(KERAS_BACKEND='tensorflow')
  library(keras3)
}
source('cst_and_metrics.R')
if(mode=='quick') features <- input('03_selected_features.csv')$feature else source('01_select_features.R')
source('02_tune_mlp.R')
source('03_predict_mlp.R')
source('04_fit_gst_cst.R')
source('05_root_stability.R')
check <- tibble(metric=c('R2 GST','R2 CST','QWK MLP','QWK GST','QWK CST','Jaccard GST','Jaccard CST'),
                manuscript=c(.815,.834,.709,.610,.650,.818,.904),
                computed=c(t2$test_fidelity_R2_to_original_model,t3$test_QWK,
                           summary$mean_jaccard[match(c('GST','CST'),summary$method)])) |>
         mutate(matches=round(computed,3)==manuscript)
save_table(check,'comparison.csv')
print(check)
writeLines(mode,file.path(output,'mode.txt'))
if (mode=='quick' && !all(check$matches)) warning('Inspect differences in comparison.csv')
