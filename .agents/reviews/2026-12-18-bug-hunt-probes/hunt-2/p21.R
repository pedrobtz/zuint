source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
# JSON battery: zuint's classification vs arrow -> DuckDB (the documented oracle)
H <- '"type_name":"hugeint"'; V <- '"vendor_name":"DuckDB"'
nest <- function(k, open = "[", close = "]") paste0(strrep(open, k), strrep(close, k))
nesto <- function(k) paste0(strrep('{"a":', k), "1", strrep("}", k))
cases <- list(
  base = sprintf('{%s,%s}', H, V),
  reorder = sprintf('{%s,%s}', V, H),
  ws = sprintf(' \t\r\n{ \n%s \t, %s \r} \n', sub(":", " : ", H), sub(":", "\t:\n", V)),
  ws_ff = sprintf('{%s,\f%s}', H, V),
  ws_vt = sprintf('{%s,\v%s}', H, V),
  bom = paste0("\ufeff", sprintf('{%s,%s}', H, V)),
  nbsp = sprintf('{%s,\u00a0%s}', H, V),
  esc_val = sprintf('{"type_name":"huge\\u0069nt",%s}', V),
  esc_val2 = sprintf('{"type_name":"hugeint","vendor_name":"Duck\\u0044B"}'),
  esc_slash = sprintf('{"type_name":"hugeint","vendor_name":"Duck\\/DB"}'),
  esc_key_t = sprintf('{"type\\u005fname":"hugeint",%s}', V),
  esc_key_v = sprintf('{%s,"vendor\\u005fname":"DuckDB"}', H),
  esc_key_t_then_plain = sprintf('{"type\\u005fname":"uhugeint",%s,%s}', H, V),
  plain_then_esc_key = sprintf('{%s,"type\\u005fname":"uhugeint",%s}', H, V),
  dup_t = sprintf('{%s,"type_name":"uhugeint",%s}', H, V),
  dup_t_rev = sprintf('{"type_name":"uhugeint",%s,%s}', H, V),
  dup_t_nonstr_first = sprintf('{"type_name":1,%s,%s}', H, V),
  dup_t_nonstr_second = sprintf('{%s,"type_name":1,%s}', H, V),
  dup_v = sprintf('{%s,"vendor_name":"Other",%s}', H, V),
  dup_v2 = sprintf('{%s,%s,"vendor_name":"Other"}', H, V),
  nested_only = sprintf('{"x":{%s,%s}}', H, V),
  nested_plus = sprintf('{"x":{"type_name":"uhugeint","vendor_name":"X"},%s,%s}', H, V),
  extra = sprintf('{%s,%s,"extra":[1,2,{"a":null,"b":[true,false]},"s",-0.5e+10]}', H, V),
  extra_first = sprintf('{"extra":{"type_name":"x"},%s,%s}', H, V),
  trailing_comma = sprintf('{%s,%s,}', H, V),
  trailing_garbage = sprintf('{%s,%s}x', H, V),
  trailing_obj = sprintf('{%s,%s}{}', H, V),
  trailing_comma2 = sprintf('{%s,%s},', H, V),
  leading_comma = sprintf('{,%s,%s}', H, V),
  double_comma = sprintf('{%s,,%s}', H, V),
  missing_colon = sprintf('{"type_name" "hugeint",%s}', V),
  single_quotes = "{'type_name':'hugeint','vendor_name':'DuckDB'}",
  unquoted_key = sprintf('{type_name:"hugeint",%s}', V),
  comment = sprintf('{%s,/*c*/%s}', H, V),
  arr_top = sprintf('[{%s,%s}]', H, V),
  empty = "", obj_empty = "{}", null = "null", space = " ",
  case_key = sprintf('{"Type_name":"hugeint",%s}', V),
  case_vendor = sprintf('{%s,"vendor_name":"duckdb"}', H),
  case_type = sprintf('{"type_name":"HUGEINT",%s}', V),
  type_space = sprintf('{"type_name":"hugeint ",%s}', V),
  type_nul = sprintf('{"type_name":"hugeint\\u0000",%s}', V),
  type_long = sprintf('{"type_name":"hugeinthugeint",%s}', V),
  type_null = sprintf('{"type_name":null,%s}', V),
  vendor_num = sprintf('{%s,"vendor_name":1}', H),
  vendor_missing = sprintf('{%s}', H),
  type_missing = sprintf('{%s}', V),
  num_lead0 = sprintf('{%s,%s,"n":01}', H, V),
  num_dot = sprintf('{%s,%s,"n":1.}', H, V),
  num_plus = sprintf('{%s,%s,"n":+1}', H, V),
  num_dot5 = sprintf('{%s,%s,"n":.5}', H, V),
  num_minus = sprintf('{%s,%s,"n":-}', H, V),
  num_exp = sprintf('{%s,%s,"n":1e}', H, V),
  num_ok = sprintf('{%s,%s,"n":-0.0e-0}', H, V),
  num_big = sprintf('{%s,%s,"n":123456789012345678901234567890}', H, V),
  num_big_first = sprintf('{"n":123456789012345678901234567890,%s,%s}', H, V),
  num_1e400 = sprintf('{%s,%s,"n":1e400}', H, V),
  num_1e400_first = sprintf('{"n":1e400,%s,%s}', H, V),
  num_neg1e400 = sprintf('{"n":-1e400,%s,%s}', H, V),
  num_tiny = sprintf('{"n":1e-400,%s,%s}', H, V),
  num_nan = sprintf('{%s,%s,"n":NaN}', H, V),
  num_inf = sprintf('{%s,%s,"n":Infinity}', H, V),
  num_hex = sprintf('{%s,%s,"n":0x10}', H, V),
  bad_escape_other = sprintf('{%s,%s,"s":"\\q"}', H, V),
  bad_escape_first = sprintf('{"s":"\\q",%s,%s}', H, V),
  bad_u = sprintf('{"s":"\\u12g4",%s,%s}', H, V),
  lone_hi = sprintf('{"s":"\\ud800",%s,%s}', H, V),
  lone_lo = sprintf('{"s":"\\udc00",%s,%s}', H, V),
  pair = sprintf('{"s":"\\ud83d\\ude00",%s,%s}', H, V),
  hi_hi = sprintf('{"s":"\\ud800\\ud800",%s,%s}', H, V),
  hi_then_char = sprintf('{"s":"\\ud800x",%s,%s}', H, V),
  ctl_in_str = sprintf('{"s":"a\nb",%s,%s}', H, V),
  tab_in_str = sprintf('{"s":"a\tb",%s,%s}', H, V),
  del_in_str = sprintf('{"s":"a\x7fb",%s,%s}', H, V),
  u0000 = sprintf('{"s":"\\u0000",%s,%s}', H, V),
  utf8_ok = sprintf('{"s":"\u00e9\u20ac\U0001F600",%s,%s}', H, V),
  utf8_key = sprintf('{"\u00e9":1,%s,%s}', H, V),
  true_cap = sprintf('{"s":True,%s,%s}', H, V),
  truex = sprintf('{"s":truex,%s,%s}', H, V),
  nul_word = sprintf('{"s":nul,%s,%s}', H, V),
  empty_key = sprintf('{"":1,%s,%s}', H, V),
  depth_1022 = sprintf('{"d":%s,%s,%s}', nest(1022), H, V),
  depth_1023 = sprintf('{"d":%s,%s,%s}', nest(1023), H, V),
  depth_1024 = sprintf('{"d":%s,%s,%s}', nest(1024), H, V),
  depth_1025 = sprintf('{"d":%s,%s,%s}', nest(1025), H, V),
  depth_5000 = sprintf('{"d":%s,%s,%s}', nest(5000), H, V),
  odepth_1022 = sprintf('{"d":%s,%s,%s}', nesto(1022), H, V),
  odepth_1023 = sprintf('{"d":%s,%s,%s}', nesto(1023), H, V),
  odepth_1024 = sprintf('{"d":%s,%s,%s}', nesto(1024), H, V),
  depth_after = sprintf('{%s,%s,"d":%s}', H, V, nest(1024)),
  unbalanced = sprintf('{%s,%s,"d":[1,2}', H, V),
  unbalanced2 = sprintf('{%s,%s,"d":{"a":1]}', H, V),
  unterminated = sprintf('{%s,%s', H, V),
  unterminated_str = sprintf('{%s,"vendor_name":"DuckDB', H)
)
rawcases <- list(
  bad_utf8_other = c(charToRaw(sprintf('{"s":"')), as.raw(0xff), charToRaw(sprintf('",%s,%s}', H, V))),
  overlong = c(charToRaw(sprintf('{"s":"')), as.raw(c(0xc0, 0xaf)), charToRaw(sprintf('",%s,%s}', H, V))),
  surrogate_utf8 = c(charToRaw(sprintf('{"s":"')), as.raw(c(0xed, 0xa0, 0x80)), charToRaw(sprintf('",%s,%s}', H, V))),
  trunc_utf8 = c(charToRaw(sprintf('{"s":"')), as.raw(c(0xe2, 0x82)), charToRaw(sprintf('",%s,%s}', H, V))),
  past_max = c(charToRaw(sprintf('{"s":"')), as.raw(c(0xf4, 0x90, 0x80, 0x80)), charToRaw(sprintf('",%s,%s}', H, V))),
  nul_trailing = c(charToRaw(sprintf('{%s,%s}', H, V)), as.raw(0)),
  nul_ws = c(charToRaw(sprintf('{%s,', H)), as.raw(0), charToRaw(sprintf('%s}', V))),
  bad_utf8_outside = c(charToRaw(sprintf('{%s,%s}', H, V)), as.raw(0xff))
)
cases <- c(lapply(cases, function(s) { s <- enc2utf8(s); charToRaw(s) }), rawcases)
zu <- vapply(cases, function(j) { r <- ftype("w:16", opaque_md(j)); if (is.integer(r)) c("?", "?", "HUGEINT", "UHUGEINT")[r] else "other" }, "")
# oracle: arrow reads an IPC stream carrying the metadata, DuckDB reports the type
base <- zuarrow::arrow_array(data.frame(x = int128(c("1", "-1"))))
bsch <- nanoarrow::infer_nanoarrow_schema(base)
con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE))
oracle <- function(j, nm) {
  child <- nanoarrow::nanoarrow_schema_modify(bsch$children$x, list(metadata = list("ARROW:extension:name" = "arrow.opaque", "ARROW:extension:metadata" = j)))
  sch <- nanoarrow::nanoarrow_schema_modify(bsch, list(children = list(x = child)))
  arr <- nanoarrow::nanoarrow_array_set_schema(nanoarrow::nanoarrow_array_modify(base, list()), sch, validate = FALSE)
  f <- tempfile(); on.exit(unlink(f))
  nanoarrow::write_nanoarrow(arr, f)
  tab <- tryCatch(arrow::read_ipc_stream(f, as_data_frame = FALSE), error = function(e) e)
  if (inherits(tab, "error")) return(paste("arrow-error:", substr(gsub("\n", " ", conditionMessage(tab)), 1, 60)))
  tn <- paste0("t_", nm)
  r <- tryCatch({ duckdb::duckdb_register_arrow(con, tn, tab); DBI::dbGetQuery(con, sprintf("SELECT typeof(x) t FROM %s LIMIT 1", tn))$t }, error = function(e) paste("duckdb-error:", substr(gsub("\n", " ", conditionMessage(e)), 1, 60)))
  r
}
for (nm in names(cases)) {
  o <- oracle(cases[[nm]], nm)
  same <- (zu[[nm]] %in% c("HUGEINT", "UHUGEINT")) == (o %in% c("HUGEINT", "UHUGEINT")) && (zu[[nm]] == o || !(o %in% c("HUGEINT", "UHUGEINT")))
  cat(sprintf("%-22s zuint=%-9s oracle=%-40s %s\n", nm, zu[[nm]], o, if (same) "" else "<<< DIFFER"))
}
DBI::dbDisconnect(con, shutdown = TRUE)
