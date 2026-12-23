source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
T <- function(expr) { e <- substitute(expr); cat(">> ", paste(deparse(e, width.cutoff = 200L), collapse = " "), "\n", sep = ""); r <- Q(eval(e, parent.frame())); if (!is.null(r$error)) cat("   ERROR<", class(r$error)[1], "> ", conditionMessage(r$error), "\n", sep = ""); for (w in r$warnings) cat("   WARN<", class(w)[1], "> ", conditionMessage(w), "\n", sep = ""); if (is.null(r$error)) { str(r$value) }; invisible(r$value) }
con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE))
DBI::dbExecute(con, "SET arrow_lossless_conversion = true")
q <- function(sql, ...) zuarrow::arrow_to_r(DBI::dbGetQueryArrow(con, sql), ...)
f <- function(sql) { s <- nanoarrow::infer_nanoarrow_schema(DBI::dbGetQueryArrow(con, sql)); vapply(s$children, function(c) paste0(c$format, if (length(c$metadata)) paste0(" {", paste(unlist(c$metadata), collapse = " | "), "}") else ""), "") }
# nested: list and struct of the four types
T(f("SELECT [9007199254740993::BIGINT, NULL] AS l, {'a': 9007199254740993::BIGINT, 'h': 170141183460469231731687303715884105727::HUGEINT, 'u': 340282366920938463463374607431768211454::UHUGEINT} AS s"))
T(q("SELECT [9007199254740993::BIGINT, NULL] AS l"))
T(q("SELECT {'a': 9007199254740993::BIGINT, 'h': 170141183460469231731687303715884105727::HUGEINT, 'u': 340282366920938463463374607431768211454::UHUGEINT, 'b': 18446744073709551614::UBIGINT} AS s"))
T(q("SELECT [170141183460469231731687303715884105727::HUGEINT] AS lh"))
T(q("SELECT [18446744073709551614::UBIGINT] AS lu"))
T(q("SELECT MAP {1::BIGINT: 9007199254740993::BIGINT} AS m"))
# struct with NULL rows
T(q("SELECT s FROM (VALUES ({'b': 18446744073709551615::UBIGINT}), (NULL), ({'b': 5::UBIGINT})) t(s) OFFSET 1"))
T(q("SELECT s FROM (VALUES ({'b': 1::UBIGINT}), (NULL), ({'b': 5::UBIGINT})) t(s)"))
# other DuckDB types under lossless conversion: zuint's opaque handler must leave them alone
T(f("SELECT '1'::BIT AS bit, TIMETZ '12:00:00+02' AS ttz, uuid() AS id, 1::VARINT AS v"))
r <- T(q("SELECT '101'::BIT AS bit, TIMETZ '12:00:00+02' AS ttz, '00000000-0000-0000-0000-000000000001'::UUID AS id"))
T(q("SELECT '00000000-0000-0000-0000-000000000001'::UUID AS id", to = list(id = uint128())))
T(q("SELECT TIMETZ '12:00:00+02' AS ttz", to = list(ttz = int64())))
# sentinels from DuckDB
T(q("SELECT (-9223372036854775808)::BIGINT AS a, 18446744073709551615::UBIGINT AS b, (-170141183460469231731687303715884105728)::HUGEINT AS c, 340282366920938463463374607431768211455::UHUGEINT AS d", lossy = "warn"))
T(q("SELECT (-9223372036854775808)::BIGINT AS a, 18446744073709551615::UBIGINT AS b", to = list(a = int128(), b = uint128())))
# emit: zuint vectors inside list columns and nested data frames
T({ a <- zuarrow::arrow_array(list(int64(c("9007199254740993", NA)), int64("-1"))); s <- nanoarrow::infer_nanoarrow_schema(a); print(s$children[[1]]$format); zuarrow::arrow_to_r(a) })
T({ a <- zuarrow::arrow_array(list(int128(c("170141183460469231731687303715884105727", NA)))); s <- nanoarrow::infer_nanoarrow_schema(a); print(s$children[[1]]$format); print(s$children[[1]]$metadata); zuarrow::arrow_to_r(a) })
T({ a <- zuarrow::arrow_array(list(uint64(c("18446744073709551614", NA)))); s <- nanoarrow::infer_nanoarrow_schema(a); print(s$children[[1]]$format); zuarrow::arrow_to_r(a) })
df <- data.frame(i = 1:2); df$n <- data.frame(h = int128(c("5", NA)), u = uint64(c("18446744073709551614", "1")))
T({ a <- zuarrow::arrow_array(df); s <- nanoarrow::infer_nanoarrow_schema(a); print(vapply(s$children$n$children, function(c) c$format, "")); identical(zuarrow::arrow_to_r(a), df) })
df2 <- data.frame(i = 1:2); df2$l <- list(int64(c("9007199254740993", NA)), int64("-1"))
T({ a <- zuarrow::arrow_array(df2); s <- nanoarrow::infer_nanoarrow_schema(a); print(s$children$l$children[[1]]$format); r <- zuarrow::arrow_to_r(a); print(r$l); identical(r, df2) })
# explicit schema on export: zuint vectors against a schema
T(zuarrow::arrow_to_r(zuarrow::arrow_array(int64(c("9007199254740993", NA, "-1")), schema = zuarrow::arrow_schema(zuarrow::arrow_array(int64(1))))))
T(zuarrow::arrow_to_r(zuarrow::arrow_array(uint64(c("18446744073709551614", NA)), schema = zuarrow::arrow_schema(zuarrow::arrow_array(uint64(1))))))
T(zuarrow::arrow_to_r(zuarrow::arrow_array(int128(c("170141183460469231731687303715884105727", NA)), schema = zuarrow::arrow_schema(zuarrow::arrow_array(int128(1))))))
T(nanoarrow::convert_array(zuarrow::arrow_array(uint64(c("18446744073709551614", NA)), schema = nanoarrow::na_int64())))
T(nanoarrow::convert_array(zuarrow::arrow_array(int64(c("9007199254740993", NA, "-1")), schema = nanoarrow::na_double())))
T(nanoarrow::convert_array(zuarrow::arrow_array(int64(c("9007199254740993", NA, "-1")), schema = nanoarrow::na_string())))
T(nanoarrow::convert_array(zuarrow::arrow_array(int128(c("9007199254740993", NA, "-1")), schema = nanoarrow::na_int64())))
T(nanoarrow::convert_array(zuarrow::arrow_array(uint64(c("9007199254740993", NA, "1")), schema = nanoarrow::na_uint64())))
DBI::dbDisconnect(con, shutdown = TRUE)
