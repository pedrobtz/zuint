# dump JSON documents and their truncations / single-byte mutations as corpus files
out <- commandArgs(TRUE)[1]
H <- '"type_name":"hugeint"'; V <- '"vendor_name":"DuckDB"'
docs <- c(sprintf('{%s,%s}', H, V), sprintf('{"s":"\\ud83d\\ude00\\u00e9\\n",%s ,"n":[-0.5e+10,{"a":null,"b":[true,false]}], %s}', H, V),
  sprintf('{"type_name":"uhuge\\u0069nt","vendor_name":"Duck\\u0044B","type_name":1}'), paste0('{"d":', strrep("[", 1023), strrep("]", 1023), sprintf(',%s,%s}', H, V)),
  paste0('{"d":', strrep('{"a":', 1023), "1", strrep("}", 1023), sprintf(',%s,%s}', H, V)))
k <- 0L
w <- function(b) { k <<- k + 1L; writeBin(b, file.path(out, sprintf("c%06d", k))) }
set.seed(7)
for (d in docs) {
  b <- charToRaw(enc2utf8(d)); n <- length(b)
  w(b)
  cut <- if (n > 400) c(1:60, (n - 60):n, sample(n, 60)) else seq_len(n)
  for (i in cut) w(b[seq_len(i - 1L)])
  for (i in cut) for (v in as.raw(c(0x00, 0x22, 0x5c, 0x7b, 0x7d, 0x5b, 0x5d, 0x2c, 0x3a, 0x80, 0xc2, 0xe0, 0xed, 0xf4, 0xff, 0x20, 0x75, 0x64))) { m <- b; m[i] <- v; w(m) }
  for (i in cut) w(b[-i])
}
cat(k, "files\n")
