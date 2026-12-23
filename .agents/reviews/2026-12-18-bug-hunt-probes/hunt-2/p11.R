source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
# EMIT through arrow IPC and DuckDB; and back
lim <- list(
  a = c("-9223372036854775807", "9223372036854775807", "0", "-1", NA, "1", "2147483648", "-2147483648", "5"),
  b = c("0", "18446744073709551614", "9223372036854775808", NA, "1", "9223372036854775807", "7", "8", "9"),
  c = c("-170141183460469231731687303715884105727", "170141183460469231731687303715884105727", "0", "-1", "-9223372036854775808", "18446744073709551615", NA, "18446744073709551616", "-18446744073709551616"),
  d = c("0", "340282366920938463463374607431768211454", "170141183460469231731687303715884105728", "18446744073709551615", "18446744073709551616", "1", "2", "3", NA)
)
df <- data.frame(i = seq_along(lim$a))
df$a <- int64(lim$a); df$b <- uint64(lim$b); df$c <- int128(lim$c); df$d <- uint128(lim$d)
raw <- zuarrow::arrow_write(df, NULL, format = "stream")
tab <- arrow::read_ipc_stream(raw, as_data_frame = FALSE)
cat(tab$schema$ToString(), "\n")
con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE))
duckdb::duckdb_register_arrow(con, "t", tab)
r <- DBI::dbGetQuery(con, "SELECT i, typeof(a) ta, typeof(b) tb, typeof(c) tc, typeof(d) td, a::VARCHAR a, b::VARCHAR b, c::VARCHAR c, d::VARCHAR d FROM t ORDER BY i")
print(r[1, 2:5])
for (k in c("a", "b", "c", "d")) cat(k, identical(r[[k]], lim[[k]]), "\n")
DBI::dbExecute(con, "SET arrow_lossless_conversion = true")
back <- zuarrow::arrow_to_r(DBI::dbGetQueryArrow(con, "SELECT i, a, b, c, d FROM t ORDER BY i"))
cat("back identical:", identical(back, df), "\n")
if (!identical(back, df)) { print(str(back)); print(all.equal(back, df)) }
# zero rows, all NA
df0 <- df[0, ]; rownames(df0) <- NULL
raw0 <- zuarrow::arrow_write(df0, NULL, format = "stream")
t0 <- arrow::read_ipc_stream(raw0, as_data_frame = FALSE)
cat(t0$num_rows, t0$schema$ToString(), "\n")
dfn <- data.frame(i = 1:9); dfn$c <- int128(rep(NA, 9)); dfn$d <- uint128(rep(NA, 9)); dfn$a <- int64(rep(NA, 9)); dfn$b <- uint64(rep(NA, 9))
tn <- arrow::read_ipc_stream(zuarrow::arrow_write(dfn, NULL, format = "stream"), as_data_frame = FALSE)
duckdb::duckdb_register_arrow(con, "tn", tn)
print(DBI::dbGetQuery(con, "SELECT count(*) n, count(a) a, count(b) b, count(c) c, count(d) d, typeof(any_value(c)) tc FROM tn"))
backn <- zuarrow::arrow_to_r(DBI::dbGetQueryArrow(con, "SELECT * FROM tn ORDER BY i"))
cat("all-NA back identical:", identical(backn, dfn), "\n")
# default (lossy) export: decimal
DBI::dbExecute(con, "SET arrow_lossless_conversion = false")
P(nanoarrow::infer_nanoarrow_schema(DBI::dbGetQueryArrow(con, "SELECT c, d FROM t ORDER BY i"))$children$c$format)
r2 <- Q(zuarrow::arrow_to_r(DBI::dbGetQueryArrow(con, "SELECT c, d FROM t ORDER BY i"), to = list(c = int128(), d = int128())))
print(r2$error); print(identical(r2$value$c, df$c)); print(r2$value$d)
r3 <- Q(zuarrow::arrow_to_r(DBI::dbGetQueryArrow(con, "SELECT c, d FROM t ORDER BY i"), to = list(c = int128(), d = uint128())))
print(conditionMessage(r3$error)); print(class(r3$error))
r4 <- Q(zuarrow::arrow_to_r(DBI::dbGetQueryArrow(con, "SELECT c, d FROM t ORDER BY i"), to = list(c = int128(), d = uint128()), lossy = "warn"))
print(lapply(r4$warnings, conditionMessage)); print(r4$value$d)
# no prototype: decimal default
r5 <- Q(zuarrow::arrow_to_r(DBI::dbGetQueryArrow(con, "SELECT c, d FROM t ORDER BY i")))
print(r5$error); str(r5$value)
# parquet via arrow
f <- tempfile(fileext = ".parquet")
arrow::write_parquet(tab, f)
t2 <- arrow::read_parquet(f, as_data_frame = FALSE)
cat(t2$schema$ToString(), "\n")
b2 <- zuarrow::arrow_read(arrow::write_to_raw(t2, "stream"))
cat("parquet back identical:", identical(as.data.frame(b2), df), "\n"); 
DBI::dbDisconnect(con, shutdown = TRUE)
