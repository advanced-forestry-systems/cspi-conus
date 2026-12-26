FN<-"F2N"; L<-readLines("sf/ra_age/ffit.R"); i<-grep("^TV<-list",L); eval(parse(text=L[1:i])); TV$F2N<-c(b1="bal_d",c1="lM"); GV$F2N<-GV$F2; eval(parse(text=L[(i+1):length(L)]))
