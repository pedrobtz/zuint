source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
# DECODE: offset/length/null_count/validity at non-byte-aligned offsets, every format zuint reads
set.seed(1)
N <- 40L
fails <- 0L
chk <- function(ok, ...) if (!isTRUE(ok)) { fails <<- fails + 1L; cat("FAIL:", ..., "\n") }
big <- function(n, w, signed) { # random values as bigz, avoiding sentinels
  v <- lapply(seq_len(n), function(i) from_le(as.raw(sample(0:255, w, TRUE)), signed))
  v
}
ext <- function(storage, type) nanoarrow::nanoarrow_schema_modify(storage, list(metadata = list("ARROW:extension:name" = "arrow.opaque", "ARROW:extension:metadata" = sprintf('{"type_name":"%s","vendor_name":"DuckDB"}', type))))
specs <- list(
  list(nm = "l", sch = nanoarrow::na_int64(), w = 8L, signed = TRUE, to = NULL, ctor = int64),
  list(nm = "L", sch = nanoarrow::na_uint64(), w = 8L, signed = FALSE, to = NULL, ctor = uint64),
  list(nm = "hugeint", sch = ext(nanoarrow::na_fixed_size_binary(16L), "hugeint"), w = 16L, signed = TRUE, to = NULL, ctor = int128),
  list(nm = "uhugeint", sch = ext(nanoarrow::na_fixed_size_binary(16L), "uhugeint"), w = 16L, signed = FALSE, to = NULL, ctor = uint128),
  list(nm = "d:38,0->int128", sch = nanoarrow::na_decimal128(38L, 0L), w = 16L, signed = TRUE, to = int128(), ctor = int128),
  list(nm = "d:38,0+uhugeint", sch = ext(nanoarrow::na_decimal128(38L, 0L), "uhugeint"), w = 16L, signed = FALSE, to = NULL, ctor = uint128),
  list(nm = "l->int128", sch = nanoarrow::na_int64(), w = 8L, signed = TRUE, to = int128(), ctor = int128),
  list(nm = "L->uint128", sch = nanoarrow::na_uint64(), w = 8L, signed = FALSE, to = uint128(), ctor = uint128),
  list(nm = "L->int128", sch = nanoarrow::na_uint64(), w = 8L, signed = FALSE, to = int128(), ctor = int128),
  list(nm = "i->int64", sch = nanoarrow::na_int32(), w = 4L, signed = TRUE, to = int64(), ctor = int64),
  list(nm = "I->uint64", sch = nanoarrow::na_uint32(), w = 4L, signed = FALSE, to = uint64(), ctor = uint64),
  list(nm = "c->int128", sch = nanoarrow::na_int8(), w = 1L, signed = TRUE, to = int128(), ctor = int128),
  list(nm = "C->uint128", sch = nanoarrow::na_uint8(), w = 1L, signed = FALSE, to = uint128(), ctor = uint128),
  list(nm = "s->int64", sch = nanoarrow::na_int16(), w = 2L, signed = TRUE, to = int64(), ctor = int64),
  list(nm = "S->uint64", sch = nanoarrow::na_uint16(), w = 2L, signed = FALSE, to = uint64(), ctor = uint64)
)
for (sp in specs) {
  vals <- big(N, sp$w, sp$signed)
  data <- unlist(lapply(vals, le_bytes, w = sp$w))
  valid <- sample(c(TRUE, FALSE), N, TRUE, prob = c(.7, .3))
  strs <- vapply(vals, as.character, "")
  for (off in c(0L, 1L, 3L, 7L, 8L, 9L, 15L, 16L, 17L)) for (len in c(0L, 1L, 7L, 8L, 9L, 16L, 17L)) for (mode in c("bitmap-1", "bitmap-exact", "nobitmap", "bitmap-count0", "allset")) {
    v <- switch(mode, nobitmap = NULL, allset = bitmap(rep(TRUE, N)), bitmap(valid))
    isna <- if (mode %in% c("nobitmap", "allset", "bitmap-count0")) rep(FALSE, len) else !valid[off + seq_len(len)]
    nc <- switch(mode, `bitmap-1` = -1, `bitmap-exact` = sum(isna), 0)
    if (mode == "allset") nc <- -1
    a <- mk(sp$sch, len, data, v, nc, off)
    exp <- strs[off + seq_len(len)]; exp[isna] <- NA
    exp <- sp$ctor(exp)
    r <- Q(if (is.null(sp$to)) zuarrow::arrow_to_r(a) else zuarrow::arrow_to_r(a, to = sp$to))
    chk(is.null(r$error) && length(r$warnings) == 0L && identical(r$value, exp), sp$nm, off, len, mode,
        if (!is.null(r$error)) conditionMessage(r$error) else paste(class(r$value), collapse = "/"))
  }
}
cat("decode slice matrix fails:", fails, "\n")
