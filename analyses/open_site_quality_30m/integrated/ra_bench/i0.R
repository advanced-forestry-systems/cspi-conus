library(data.table); options(width=220)
s<-function(f){x<-readRDS(f);cat("\n==",f,class(x),"\n"); if(is.data.frame(x)){cat(nrow(x),"\n");str(x,give.attr=FALSE,vec.len=2,list.len=70)} else if(is.list(x)) for(n in names(x)){cat("--",n,"\n");str(x[[n]],give.attr=FALSE,vec.len=2,list.len=80)}}
for(f in c("sf/growth.rds","sf/yield_pairs.rds","sf/age.rds","sf/P_BX.rds","sf/gada/P_G0.rds","sf/prep.rds","cv.rds")) if(file.exists(f)) try(s(f))
