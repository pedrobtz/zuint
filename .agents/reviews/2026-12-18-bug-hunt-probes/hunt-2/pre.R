.libPaths(c(Sys.getenv("ZLIB"), .libPaths()))
suppressPackageStartupMessages({library(zuint); library(zuarrow)})
zns <- asNamespace("zuint")
P <- function(expr) {
  e <- substitute(expr)
  cat(">> ", paste(deparse(e, width.cutoff = 200L), collapse = " "), "\n", sep = "")
  nw <- 0L
  r <- withCallingHandlers(
    tryCatch({ v <- eval(e, parent.frame()); print(v); invisible(v) },
      error = function(c) { cat("   ERROR<", paste(class(c), collapse="/"), ">: ", conditionMessage(c), "\n", sep = ""); invisible(NULL) }),
    warning = function(w) { nw <<- nw + 1L; cat("   WARNING<", paste(class(w), collapse="/"), ">: ", conditionMessage(w), "\n", sep = ""); invokeRestart("muffleWarning") })
  invisible(r)
}
# capture: value, classes of conditions
Q <- function(expr) {
  ws <- list(); err <- NULL
  v <- withCallingHandlers(
    tryCatch(expr, error = function(c) { err <<- c; NULL }),
    warning = function(w) { ws[[length(ws) + 1L]] <<- w; invokeRestart("muffleWarning") })
  list(value = v, warnings = ws, error = err)
}
# little-endian bytes of a big integer (gmp bigz, may be negative) in `w` bytes
le_bytes <- function(z, w) {
  z <- gmp::as.bigz(z)
  m <- gmp::as.bigz(2)^(8 * w)
  z <- gmp::mod.bigz(z, m)
  out <- raw(w)
  for (i in seq_len(w)) { out[i] <- as.raw(as.integer(gmp::mod.bigz(z, 256))); z <- gmp::divq.bigz(z, 256) }
  out
}
from_le <- function(b, signed) {
  z <- gmp::as.bigz(0)
  for (i in rev(seq_along(b))) z <- z * 256 + as.integer(b[i])
  if (signed && as.integer(b[length(b)]) >= 128L) z <- z - gmp::as.bigz(2)^(8 * length(b))
  z
}
# Arrow binary metadata from a named list / pairs (keys, values as raw or character)
md_bin <- function(keys, values) {
  i32 <- function(x) writeBin(as.integer(x), raw(), size = 4L, endian = "little")
  out <- i32(length(keys))
  for (i in seq_along(keys)) {
    k <- if (is.raw(keys[[i]])) keys[[i]] else charToRaw(keys[[i]])
    v <- if (is.raw(values[[i]])) values[[i]] else charToRaw(values[[i]])
    out <- c(out, i32(length(k)), k, i32(length(v)), v)
  }
  out
}
opaque_md <- function(json) md_bin(list("ARROW:extension:name", "ARROW:extension:metadata"), list("arrow.opaque", json))
ftype <- function(format, md = NULL) tryCatch(.Call(zns$zu_arrow_format_type_c, format, md), error = function(e) paste("ERR:", conditionMessage(e)))
# a nanoarrow array from raw buffers
mk <- function(schema, length, data, validity = NULL, null_count = if (is.null(validity)) 0 else -1, offset = 0) {
  a <- nanoarrow::nanoarrow_array_init(schema)
  nanoarrow::nanoarrow_array_modify(a, list(length = length, null_count = null_count, offset = offset,
    buffers = list(validity, data)), validate = FALSE)
}
bitmap <- function(valid) { n <- length(valid); out <- raw((n + 7) %/% 8); for (i in seq_len(n)) if (valid[i]) { b <- (i - 1) %/% 8 + 1; out[b] <- as.raw(bitwOr(as.integer(out[b]), bitwShiftL(1L, (i - 1) %% 8))) }; out }
