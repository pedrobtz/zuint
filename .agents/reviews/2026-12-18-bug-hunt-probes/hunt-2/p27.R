source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
arr <- function(sch, strs, w, valid = NULL) mk(sch, length(strs), unlist(lapply(strs, function(s) le_bytes(gmp::as.bigz(s), w))), if (!is.null(valid)) bitmap(valid))
show <- function(label, expr) {
  r <- Q(expr)
  cat("--", label, "\n")
  if (!is.null(r$error)) cat("   ERROR<", class(r$error)[1], "> ", conditionMessage(r$error), "\n", sep = "")
  for (w in r$warnings) cat("   WARN<", class(w)[1], "> ", conditionMessage(w), "\n", sep = "")
  if (is.null(r$error)) cat("   VALUE<", paste(class(r$value), collapse = "/"), "> ", paste(format(r$value), collapse = " "), "\n", sep = "")
  invisible(r)
}
d64 <- function() arr(nanoarrow::nanoarrow_schema_modify(nanoarrow::na_decimal128(18L, 0L), list(format = "d:18,0,64")), c("1", "-1", "900719925474099301"), 8L)
d256 <- function() arr(nanoarrow::na_decimal256(38L, 0L), c("1", "9007199254740993"), 32L)
d1282 <- function() arr(nanoarrow::na_decimal128(20L, 2L), c("100", "900719925474099300"), 16L)   # 1.00, 9007199254740993.00
for (l in c("error", "warn", "character", "allow")) {
  show(paste("decimal64(18,0) to=int64", l), zuarrow::arrow_to_r(d64(), to = int64(), lossy = l))
  show(paste("decimal256(38,0) to=int128", l), zuarrow::arrow_to_r(d256(), to = int128(), lossy = l))
  show(paste("decimal128(20,2) to=int64", l), zuarrow::arrow_to_r(d1282(), to = int64(), lossy = l))
}
show("no proto, decimal64 allow", zuarrow::arrow_to_r(d64(), lossy = "allow"))
show("no proto, decimal64 character", zuarrow::arrow_to_r(d64(), lossy = "character"))
# DuckDB: DECIMAL(18,2) holding integers
con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE))
q <- "SELECT CAST('9007199254740993' AS DECIMAL(18,2)) AS x UNION ALL SELECT 1"
cat(nanoarrow::infer_nanoarrow_schema(DBI::dbGetQueryArrow(con, q))$children$x$format, "\n")
for (l in c("error", "warn", "character", "allow")) show(paste("DuckDB DECIMAL(18,2) to=int64", l), zuarrow::arrow_to_r(DBI::dbGetQueryArrow(con, q), to = list(x = int64()), lossy = l)$x)
DBI::dbDisconnect(con, shutdown = TRUE)
