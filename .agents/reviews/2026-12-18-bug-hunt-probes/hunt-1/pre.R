.libPaths(c(Sys.getenv("ZLIB"), .libPaths()))
suppressPackageStartupMessages(library(zuint))
# try-print: show value or condition class+message
P <- function(expr) {
  e <- substitute(expr)
  cat(">> ", paste(deparse(e, width.cutoff = 200L), collapse = " "), "\n", sep = "")
  r <- withCallingHandlers(
    tryCatch({ v <- eval(e, parent.frame()); print(v); invisible(v) },
      error = function(c) { cat("   ERROR<", class(c)[1], ">: ", conditionMessage(c), "\n", sep = ""); invisible(NULL) }),
    warning = function(w) { cat("   WARNING<", class(w)[1], ">: ", conditionMessage(w), "\n", sep = ""); invokeRestart("muffleWarning") })
  invisible(r)
}
