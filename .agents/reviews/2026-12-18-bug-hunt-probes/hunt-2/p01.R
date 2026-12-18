.libPaths(c(Sys.getenv("ZLIB"), .libPaths()))
library(zuint); library(zuarrow)
print(find.package("zuarrow"))
print(zuarrow::arrow_registry())
ns <- asNamespace("zuarrow")
fs <- ls(ns, all.names = TRUE)
hit <- fs[vapply(fs, function(f) { o <- get(f, ns); is.function(o) && any(grepl("registry|handler|\\$to\\b|lossy", deparse(o))) }, NA)]
print(hit)
