source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
hm <- opaque_md('{"type_name":"hugeint","vendor_name":"DuckDB"}')
um <- opaque_md('{"type_name":"uhugeint","vendor_name":"DuckDB"}')
fm <- c("l", "L", "w:16", "w:8", "w:17", "w:016", "w:16 ", "w:+16", "d:38,0", "d:1,0", "d:0,0", "d:39,0", "d:38,1", "d:38,0,128", "d:38,0,256", "d:38,0,64", "d:38,0,32", "d:38,0,0128",
  "d:038,0", "d:38,00", "d:38,-0", "d:38,-1", "d:+38,0", "d: 38,0", "d:38, 0", "d:38,0 ", "d:38,0,", "d:38", "d:38,", "d:,0", "d:", "d", "", "d:38,0,128,1", "d:99999999999999999999999,0", "d:38,99999999999999999999",
  "d:38,0,99999999999999999999128", "d:4294967334,0", "d:38,4294967296", "d:38,0,4294967424", "d:100000,0", "d:38,0,100000", "d:38.0,0", "D:38,0", "ll", "l ", " l", "i", "+s", "tts", "g", "u")
for (f in fm) cat(sprintf("%-34s none=%-70s huge=%-50s uhuge=%s\n", encodeString(f, quote = '"'), ftype(f), ftype(f, hm), ftype(f, um)))
