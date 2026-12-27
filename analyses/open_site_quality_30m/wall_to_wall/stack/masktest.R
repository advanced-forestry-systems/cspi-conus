s<-readLines("mask.R"); s<-gsub("mask/","maskt/",gsub('"mask"','"maskt"',s)); s<-sub('fl<-values.*fl\\[is.na\\(fl\\)\\]<-9;','fl<-rep(0,ncell(t));',s); writeLines(s,"maskt.R")
