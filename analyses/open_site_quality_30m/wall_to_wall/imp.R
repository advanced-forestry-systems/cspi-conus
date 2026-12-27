# variable importance of the refitted GBI and GHI forests
library(data.table); M<-readRDS("model7_all.rds")
for(n in c("GBI2","GHI2")){ v<-M[[n]]$variable.importance; if(is.null(v)||!length(v)) stop("no importance stored"); d<-data.table(variable=names(v),importance=v/sum(v))[order(-importance)]; o<-sub("2$","",n); print(names(fread(paste0("out/importance_",o,".csv")))); print(head(fread(paste0("out/importance_",o,".csv")),3)); fwrite(d,paste0("out/importance_",o,".csv")); print(head(d,5)) }
cat("IMP_DONE\n")
