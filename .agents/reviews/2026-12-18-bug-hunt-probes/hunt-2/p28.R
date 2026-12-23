source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
get <- function(raw, key) tryCatch(.Call(zns$zu_metadata_get_c, raw, key), error = function(e) paste("ERR:", conditionMessage(e)))
i32 <- function(x) writeBin(as.integer(x), raw(), size = 4L, endian = "little")
HJ <- '{"type_name":"hugeint","vendor_name":"DuckDB"}'
# entry cap straddle, the extension as the last entries
pad <- function(n) { k <- as.list(sprintf("k%04d", seq_len(n))); v <- as.list(rep("v", n)); list(k, v) }
for (n in c(4094L, 4095L, 4096L)) {
  p <- pad(n - 2L)
  md <- md_bin(c(p[[1]], list("ARROW:extension:name", "ARROW:extension:metadata")), c(p[[2]], list("arrow.opaque", HJ)))
  cat(n, "entries: w:16 ->", ftype("w:16", md), "; d:38,0 ->", ftype("d:38,0", md), "; l ->", ftype("l", md), "; get:", get(md, "ARROW:extension:name"), "\n")
}
p <- pad(4095L); md <- md_bin(c(p[[1]], list("ARROW:extension:name", "ARROW:extension:metadata")), c(p[[2]], list("arrow.opaque", HJ)))
cat("4097 entries: w:16 ->", ftype("w:16", md), "; d:38,0 ->", ftype("d:38,0", md), "; l ->", ftype("l", md), "; i ->", ftype("i", md), "; get:", get(md, "ARROW:extension:name"), "\n")
# name first, then 4095 pads (4097 total)
md <- md_bin(c(list("ARROW:extension:name", "ARROW:extension:metadata"), p[[1]]), c(list("arrow.opaque", HJ), p[[2]]))
cat("4097 entries, ext first: w:16 ->", ftype("w:16", md), "\n")
# counts
cat("count 0:", ftype("w:16", i32(0)), "|", ftype("d:38,0", i32(0)), "\n")
cat("count -1:", ftype("w:16", i32(-1)), "|", ftype("d:38,0", i32(-1)), "\n")
cat("count INT_MAX:", ftype("d:38,0", i32(.Machine$integer.max)), "\n")
cat("count INT_MIN:", ftype("d:38,0", writeBin(-2147483647L - 1L, raw(), size = 4L)), "\n") 
# negative key length / value length (unbounded mode stops)
cat("neg klen:", ftype("d:38,0", c(i32(1), i32(-1))), "\n")
cat("neg vlen:", ftype("d:38,0", c(i32(1), i32(1), charToRaw("k"), i32(-5))), "\n")
# bounded mode: truncations at every length
full <- opaque_md(HJ)
res <- vapply(0:length(full), function(k) { r <- get(full[seq_len(k)], "ARROW:extension:metadata"); if (is.null(r)) "NULL" else r }, "")
print(table(res)); cat("first full at", min(which(res == HJ)) - 1L, "of", length(full), "\n")
res <- vapply(0:length(full), function(k) { r <- get(full[seq_len(k)], "ARROW:extension:name"); if (is.null(r)) "NULL" else r }, "")
cat("name first found at", min(which(res == "arrow.opaque")) - 1L, "\n")
# duplicates: first wins?
md <- md_bin(list("ARROW:extension:name", "ARROW:extension:name", "ARROW:extension:metadata"), list("other.ext", "arrow.opaque", HJ))
cat("dup name (other first):", ftype("w:16", md), "|", ftype("d:38,0", md), "\n")
md <- md_bin(list("ARROW:extension:name", "ARROW:extension:name", "ARROW:extension:metadata"), list("arrow.opaque", "other.ext", HJ))
cat("dup name (opaque first):", ftype("w:16", md), "\n")
md <- md_bin(list("ARROW:extension:name", "ARROW:extension:metadata", "ARROW:extension:metadata"), list("arrow.opaque", '{"type_name":"uhugeint","vendor_name":"DuckDB"}', HJ))
cat("dup metadata:", ftype("w:16", md), "\n")
# key spelled with prefix / different case / embedded NUL / empty
for (k in list("ARROW:extension:name\001", "arrow:extension:name", "ARROW:extension:nam", "", c(charToRaw("ARROW:extension:name"), as.raw(0)))) {
  md <- md_bin(list(k, "ARROW:extension:metadata"), list("arrow.opaque", HJ)); cat("key variant ->", ftype("w:16", md), "\n") }
for (v in list("arrow.opaque ", "Arrow.opaque", "arrow.opaqu", "", c(charToRaw("arrow.opaque"), as.raw(0)))) {
  md <- md_bin(list("ARROW:extension:name", "ARROW:extension:metadata"), list(v, HJ)); cat("name variant ->", ftype("w:16", md), "|", ftype("d:38,0", md), "\n") }
# name is arrow.opaque, no metadata entry / empty metadata
cat("opaque no md:", ftype("w:16", md_bin(list("ARROW:extension:name"), list("arrow.opaque"))), "|", ftype("d:38,0", md_bin(list("ARROW:extension:name"), list("arrow.opaque"))), "\n")
cat("opaque empty md:", ftype("w:16", opaque_md("")), "\n")
# metadata without name
cat("md without name:", ftype("w:16", md_bin(list("ARROW:extension:metadata"), list(HJ))), "\n")
# zero-length key and value entries before
cat("empty entries first:", ftype("w:16", md_bin(list("", "", "ARROW:extension:name", "ARROW:extension:metadata"), list("", "", "arrow.opaque", HJ))), "\n")
# args to the test entry point
P(.Call(zns$zu_metadata_get_c, raw(0), "k")); P(.Call(zns$zu_metadata_get_c, i32(1), "k")); P(.Call(zns$zu_metadata_get_c, c(i32(1), i32(5)), "k")); P(.Call(zns$zu_metadata_get_c, c(i32(1), i32(1), charToRaw("k"), i32(5), charToRaw("abcd")), "k"))
P(.Call(zns$zu_metadata_get_c, c(i32(1), i32(1), charToRaw("k"), i32(4), charToRaw("abcd")), "k"))
P(.Call(zns$zu_metadata_get_c, c(i32(1), i32(1), charToRaw("k"), i32(0)), "k"))
P(.Call(zns$zu_metadata_get_c, c(i32(1), i32(0), i32(0)), ""))
P(.Call(zns$zu_metadata_get_c, c(i32(2), i32(1), charToRaw("k"), i32(.Machine$integer.max)), "z"))
