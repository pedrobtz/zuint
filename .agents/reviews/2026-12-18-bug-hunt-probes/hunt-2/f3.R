# F3: the sentinel's bits under a null struct row are counted as a lost value
source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
child <- mk(nanoarrow::na_uint64(), 3, c(le_bytes(1, 8), le_bytes("18446744073709551615", 8), le_bytes(3, 8)))
s <- nanoarrow::nanoarrow_array_modify(nanoarrow::nanoarrow_array_init(nanoarrow::na_struct(list(big = nanoarrow::na_uint64()))),
  list(length = 3, null_count = 1, buffers = list(bitmap(c(TRUE, FALSE, TRUE))), children = list(big = child)))
r <- Q(zuarrow::arrow_to_r(s)); cat(if (is.null(r$error)) "ok" else conditionMessage(r$error), "\n")
r <- Q(zuarrow::arrow_to_r(s, lossy = "allow")); print(r$value)
