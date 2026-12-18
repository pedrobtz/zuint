.libPaths(c(Sys.getenv("ZLIB"), .libPaths()))
reg <- function() { r <- zuarrow::arrow_registry(); paste(sprintf("%s[%s]", r$key, r$class), collapse = " ") }
S <- function(label, expr) { cat("--", label, "\n"); r <- tryCatch(withCallingHandlers(expr, warning = function(w) { cat("   WARN:", conditionMessage(w), "\n"); invokeRestart("muffleWarning") }), error = function(e) cat("   ERROR<", class(e)[1], ">", conditionMessage(e), "\n")); invisible(r) }
# B: zuarrow first, then zuint
loadNamespace("zuarrow"); cat("zuarrow only:", reg(), "\n")
loadNamespace("zuint"); cat("then zuint:", reg(), "\n")
x <- zuint::int128(c("5", NA))
S("roundtrip", print(identical(zuarrow::arrow_to_r(zuarrow::arrow_array(x)), x)))
# E: unload zuint
a <- zuarrow::arrow_array(x)
S("unload zuint", unloadNamespace("zuint")); cat("after unload zuint:", reg(), "\n")
S("read exported array after unload", str(zuarrow::arrow_to_r(a)))
S("release after unload + gc", { rm(a); invisible(gc(full = TRUE)); cat("   ok\n") })
loadNamespace("zuint"); cat("reload zuint:", reg(), "\n")
# D: unload zuarrow, reload
S("unload zuarrow", unloadNamespace("zuarrow")); loadNamespace("zuarrow"); cat("reload zuarrow:", reg(), "\n")
S("unload zuarrow again", unloadNamespace("zuarrow")); loadNamespace("zuarrow"); cat("reload zuarrow 2:", reg(), "\n")
x <- zuint::uint128(c("340282366920938463463374607431768211454", NA))
S("roundtrip after reloads", print(identical(zuarrow::arrow_to_r(zuarrow::arrow_array(x)), x)))
# reload zuint twice more: hooks accumulate?
unloadNamespace("zuint"); loadNamespace("zuint"); unloadNamespace("zuint"); loadNamespace("zuint"); cat("zuint x3:", reg(), "\n")
S("unload zuarrow 3", unloadNamespace("zuarrow")); S("reload", loadNamespace("zuarrow")); cat("reload zuarrow 3:", reg(), "\n")
cat("hooks on zuarrow onLoad:", length(getHook(packageEvent("zuarrow", "onLoad"))), "\n")
# G: a user's own registration of `l`
S("user registers l", zuarrow::arrow_register("l", to = function(array, schema) "mine", class = "myint"))
cat(reg(), "\n")
S("read l", print(zuarrow::arrow_to_r(zuarrow::arrow_array(zuint::int64(1:2)))))
S("unregister l", zuarrow::arrow_unregister("l")); cat(reg(), "\n")
S("read l after unregister", str(zuarrow::arrow_to_r(zuarrow::arrow_array(zuint::int64(c("9007199254740993", NA))))))
S("write int64 after unregister", print(nanoarrow::infer_nanoarrow_schema(zuarrow::arrow_array(zuint::int64(c("9007199254740993", NA))))$format))
S("to = int64() after unregister", str(zuarrow::arrow_to_r(nanoarrow::as_nanoarrow_array(c(1.5, 2)), to = zuint::int64())))
