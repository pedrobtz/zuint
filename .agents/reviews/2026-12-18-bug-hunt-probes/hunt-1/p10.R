source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
set.seed(2)
bad <- 0
rep_bad <- function(...) { bad <<- bad + 1; if (bad <= 40) cat("MISMATCH", ..., "\n") }
q <- function(expr) tryCatch(suppressWarnings(expr), error = function(e) "ERR")
ctors <- list(int64 = int64, uint64 = uint64, int128 = int128, uint128 = uint128)
for (tn in names(ctors)) { f <- ctors[[tn]]; signed <- tn %in% c("int64","int128")
  rng <- if (signed) -12:12 else 0:24
  for (it in 1:1500) {
    a <- sample(rng, 1); b <- sample(rng, 1); by <- sample(c(-5:-1, 1:5), 1); n <- sample(0:7, 1)
    # from,to
    g <- q(as.integer(seq_zu(f(a), f(b)))); w <- seq(a, b); if (!identical(g, w)) rep_bad(tn, "from,to", a, b, deparse(g), deparse(w))
    g <- q(as.integer(seq(f(a), f(b)))); if (!identical(g, w)) rep_bad(tn, "seq from,to", a, b, deparse(g), deparse(w))
    # from,to,by
    w <- q(as.integer(seq(a, b, by = by))); g <- q(as.integer(seq_zu(f(a), f(b), by = by))); if (!identical(g, w)) rep_bad(tn, "from,to,by", a, b, by, deparse(g), deparse(w))
    g <- q(as.integer(seq(f(a), b, by = as.integer(by)))); if (!identical(g, w)) rep_bad(tn, "seq from,to,by int", a, b, by, deparse(g), deparse(w))
    if (signed) { g <- q(as.integer(seq_zu(f(a), f(b), by = f(by)))); if (!identical(g, w)) rep_bad(tn, "from,to,by zu", a, b, by, deparse(g), deparse(w)) }
    # from,by,length.out
    w <- q(as.integer(seq(a, by = by, length.out = n))); if (!signed && is.integer(w) && any(w < 0)) w <- "NEG"
    g <- q(as.integer(seq_zu(f(a), by = by, length.out = n))); if (!identical(w, "NEG") && !identical(g, w)) rep_bad(tn, "from,by,len", a, by, n, deparse(g), deparse(w))
    # from,to,length.out
    w0 <- q(seq(a, b, length.out = n)); w <- if (is.numeric(w0) && all(w0 == round(w0))) as.integer(w0) else "FRAC"
    g <- q(as.integer(seq_zu(f(a), f(b), length.out = n))); if (identical(w, "FRAC")) { if (!identical(g, "ERR")) rep_bad(tn, "from,to,len FRAC not refused", a, b, n, deparse(g)) } else if (!identical(g, w)) rep_bad(tn, "from,to,len", a, b, n, deparse(g), deparse(w))
    # from, length.out
    w <- q(as.integer(seq(a, length.out = n))); g <- q(as.integer(seq_zu(f(a), length.out = n))); if (!identical(g, w)) rep_bad(tn, "from,len", a, n, deparse(g), deparse(w))
    g <- q(as.integer(seq(f(a), length.out = n))); if (!identical(g, w)) rep_bad(tn, "seq from,len", a, n, deparse(g), deparse(w))
    # seq(n)
    w <- q(seq(a)); g <- q(as.integer(seq(f(a)))); if (!identical(g, w)) rep_bad(tn, "seq(n)", a, deparse(g), deparse(w))
    g <- q(as.integer(seq_zu(f(a)))); if (!identical(g, w)) rep_bad(tn, "seq_zu(n)", a, deparse(g), deparse(w))
  }
}
cat("mismatches:", bad, "\n")
