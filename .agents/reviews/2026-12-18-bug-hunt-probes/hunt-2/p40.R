source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
T <- function(expr) { e <- substitute(expr); cat(">> ", paste(deparse(e, width.cutoff = 200L), collapse = " "), "\n", sep = ""); r <- Q(eval(e, parent.frame())); if (!is.null(r$error)) cat("   ERROR<", class(r$error)[1], "> ", conditionMessage(r$error), "\n", sep = ""); for (w in r$warnings) cat("   WARN<", class(w)[1], "> ", conditionMessage(w), "\n", sep = ""); if (is.null(r$error)) { print(r$value) }; invisible(r$value) }
nan <- function() mk(nanoarrow::na_double(), 3, writeBin(c(1, NaN, 3), raw()))
T(nanoarrow:::nanoarrow_array_proxy_safe(nan())$null_count)
T(zuarrow::arrow_to_r(nan()))
for (l in c("error", "warn", "character", "allow")) { cat(l, "\n"); T(zuarrow::arrow_to_r(nan(), to = int64(), lossy = l)) }
T(zuarrow::arrow_to_r(nan(), to = uint128()))
# DuckDB: a DOUBLE column holding NaN, read as int64
con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE))
T(zuarrow::arrow_to_r(DBI::dbGetQueryArrow(con, "SELECT x FROM (VALUES (1.0::DOUBLE), ('NaN'::DOUBLE), ('Infinity'::DOUBLE)) t(x) LIMIT 2"), to = list(x = int64()))$x)
T(zuarrow::arrow_to_r(DBI::dbGetQueryArrow(con, "SELECT x FROM (VALUES ('1'), (''), ('NA'), (' ')) t(x)"), to = list(x = int64()))$x)
DBI::dbDisconnect(con, shutdown = TRUE)
