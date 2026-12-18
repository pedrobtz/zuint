source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE))
DBI::dbExecute(con, "SET arrow_lossless_conversion = true")
DBI::dbExecute(con, "SELECT setseed(0.42)")
DBI::dbExecute(con, "CREATE TABLE r AS SELECT i,
  CASE WHEN random() < 0.1 THEN NULL ELSE (hash(i) >> 1)::BIGINT * (CASE WHEN i % 2 = 0 THEN -1 ELSE 1 END) END AS a,
  CASE WHEN random() < 0.1 THEN NULL ELSE hash(i + 1000000) END AS b,
  CASE WHEN random() < 0.1 THEN NULL ELSE ((hash(i)::HUGEINT << 63) + hash(i + 7)::HUGEINT) * (CASE WHEN i % 3 = 0 THEN -1 ELSE 1 END) END AS c,
  CASE WHEN random() < 0.1 THEN NULL ELSE (hash(i)::UHUGEINT << 64) + hash(i + 9)::UHUGEINT END AS d
  FROM range(0, 10000) t(i)")
txt <- DBI::dbGetQuery(con, "SELECT i, a::VARCHAR a, b::VARCHAR b, c::VARCHAR c, d::VARCHAR d FROM r ORDER BY i")
st <- DBI::dbGetQueryArrow(con, "SELECT i, a, b, c, d FROM r ORDER BY i")
z <- zuarrow::arrow_to_r(st)
cat("classes:", vapply(z, function(c) class(c)[1], ""), "\n")
for (k in c("a", "b", "c", "d")) cat(k, "DuckDB->zuint:", identical(as.character(z[[k]]), txt[[k]]), "NAs", sum(is.na(z[[k]])), "\n")
# back: zuint -> arrow -> DuckDB, in three unequal chunks
parts <- list(z[1:1, ], z[2:2049, ], z[2050:10000, ])
tabs <- lapply(parts, function(p) { rownames(p) <- NULL; arrow::read_ipc_stream(zuarrow::arrow_write(p, NULL, format = "stream"), as_data_frame = FALSE) })
tab <- do.call(arrow::concat_tables, tabs)
duckdb::duckdb_register_arrow(con, "back", tab)
txt2 <- DBI::dbGetQuery(con, "SELECT i, a::VARCHAR a, b::VARCHAR b, c::VARCHAR c, d::VARCHAR d, typeof(c) tc, typeof(d) td FROM back ORDER BY i")
for (k in c("a", "b", "c", "d")) cat(k, "zuint->DuckDB:", identical(txt2[[k]], txt[[k]]), "\n")
cat(unique(txt2$tc), unique(txt2$td), "\n")
print(DBI::dbGetQuery(con, "SELECT count(*) FROM back b JOIN r USING (i) WHERE b.a IS NOT DISTINCT FROM r.a AND b.b IS NOT DISTINCT FROM r.b AND b.c IS NOT DISTINCT FROM r.c AND b.d IS NOT DISTINCT FROM r.d"))
# default (decimal) export under prototypes, at scale
DBI::dbExecute(con, "SET arrow_lossless_conversion = false")
r <- Q(zuarrow::arrow_to_r(DBI::dbGetQueryArrow(con, "SELECT c FROM r ORDER BY i"), to = list(c = int128())))
cat("decimal bits -> int128:", is.null(r$error) && identical(as.character(r$value$c), txt$c), "\n")
r <- Q(zuarrow::arrow_to_r(DBI::dbGetQueryArrow(con, "SELECT d FROM r ORDER BY i"), to = list(d = uint128()), lossy = "warn"))
big <- !is.na(txt$d) & gmp::as.bigz(ifelse(is.na(txt$d), "0", txt$d)) >= gmp::as.bigz(2)^127
exp <- txt$d; exp[big] <- NA
cat("decimal -> uint128 (warn): values", identical(as.character(r$value$d), exp), "| warnings", length(r$warnings), "| lost", sum(big), "\n")
for (w in r$warnings) cat("   ", conditionMessage(w), "\n")
DBI::dbDisconnect(con, shutdown = TRUE)
