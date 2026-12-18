# F2: a zuint prototype on a decimal zuint does not read itself goes through double
source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
d64 <- function() mk(nanoarrow::nanoarrow_schema_modify(nanoarrow::na_decimal128(18L, 0L), list(format = "d:18,0,64")), 2, c(le_bytes(1, 8), le_bytes("900719925474099301", 8)))
for (l in c("allow", "warn", "character", "error")) { r <- Q(zuarrow::arrow_to_r(d64(), to = int64(), lossy = l)); cat(sprintf("%-9s", l), if (is.null(r$error)) format(r$value) else paste("ERROR", class(r$error)[1]), "| warnings:", length(r$warnings), "\n") }
d2 <- function() mk(nanoarrow::na_decimal128(20L, 2L), 2, c(le_bytes(100, 16), le_bytes("900719925474099300", 16)))   # 1.00 and 9007199254740993.00
for (l in c("allow", "warn", "character", "error")) { r <- Q(zuarrow::arrow_to_r(d2(), to = int64(), lossy = l)); cat(sprintf("%-9s", l), if (is.null(r$error)) format(r$value) else paste("ERROR", class(r$error)[1], conditionMessage(r$error)), "| warnings:", length(r$warnings), "\n") }
