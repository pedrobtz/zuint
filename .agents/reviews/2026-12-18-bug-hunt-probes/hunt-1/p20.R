source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
suppressPackageStartupMessages(library(gmp))
set.seed(4); bad <- 0
rb <- function(...) { bad <<- bad + 1; if (bad <= 40) cat("MISMATCH", ..., "\n") }
q <- function(expr) tryCatch(withCallingHandlers(expr, warning = function(w) invokeRestart("muffleWarning")), error = function(e) structure(paste("ERR", class(e)[1]), class = "err"))
# exact rational of a decimal: coefficient / 10^s
toq <- function(d) { s <- decimal_scale(d); ch <- as.character(d); out <- rep(as.bigq(NA), length(ch)); ok <- !is.na(ch); if (any(ok)) { coef <- as.bigz(sub("^(-?)0+(?=[0-9])", "\\1", sub("\\.", "", ch[ok]), perl = TRUE)); out[ok] <- as.bigq(coef, as.bigz(10)^s) }; out }
dbl2q <- function(v) as.bigq(v)  # exact
rnd_dec <- function(n, p, s) { digs <- sample(1:p, n, TRUE); co <- vapply(digs, function(k) paste0(sample(0:9, k, TRUE), collapse = ""), ""); co <- sub("^0+(?=.)", "", co, perl = TRUE); sg <- sample(c("", "-"), n, TRUE); z <- as.bigz(paste0(sg, co)); z[sample(n, 1)] <- 0; txt <- vapply(seq_len(n), function(i) { a <- abs(z[i]); t <- as.character(a); if (s > 0) { t <- formatC(t, width = s + 1, flag = "0"); t <- gsub(" ", "0", t); t <- paste0(substr(t, 1, nchar(t) - s), ".", substr(t, nchar(t) - s + 1, nchar(t))) }; if (z[i] < 0) paste0("-", t) else t }, ""); if (n > 3) txt[sample(n, 1)] <- NA; list(d = decimal128(txt, p, s), q = { o <- as.bigq(z, as.bigz(10)^s); o[is.na(txt)] <- NA; o }, txt = txt) }
eqq <- function(a, b) { na <- is.na(a); nb <- is.na(b); all(na == nb) && all(a[!na] == b[!nb]) }
for (it in 1:400) {
  p1 <- sample(1:38, 1); s1 <- sample(0:p1, 1); p2 <- sample(1:38, 1); s2 <- sample(0:p2, 1); n <- sample(1:6, 1)
  A <- rnd_dec(n, p1, s1); B <- rnd_dec(n, p2, s2)
  L <- sprintf("(%d,%d) vs (%d,%d) %s | %s", p1, s1, p2, s2, paste(A$txt, collapse = " "), paste(B$txt, collapse = " "))
  if (!eqq(toq(A$d), A$q)) rb("parse/format", L)
  # compare
  for (op in c("==", "<", "<=", ">", ">=", "!=")) { g <- q(get(op)(A$d, B$d)); w <- get(op)(A$q, B$q); if (!identical(as.logical(g), as.logical(w))) rb("cmp", op, L, deparse(g), deparse(w)) }
  # arithmetic: result exact or NA
  for (op in c("+", "-", "*")) { g <- q(get(op)(A$d, B$d)); if (inherits(g, "err")) { if (!(op == "*" && s1 + s2 > 38)) rb("arith ERR", op, L, g); next }
    w <- get(op)(A$q, B$q); gq <- toq(g); ok <- !is.na(gq); if (any(gq[ok] != w[ok])) rb("arith value", op, L)
    # an NA result must be a true overflow of the result type
    pr <- decimal_precision(g); sr <- decimal_scale(g); lim <- as.bigq(as.bigz(10)^pr, as.bigz(10)^sr)
    lostNA <- is.na(gq) & !is.na(w); if (any(abs(w[lostNA]) < lim)) rb("arith spurious NA", op, L, "type", pr, sr)
    if (any(!is.na(gq) & abs(gq) >= lim)) rb("arith beyond type", op, L)
    if (any(is.na(w) != (is.na(gq) & !lostNA))) rb("arith NA mismatch", op, L)
  }
  # rounding
  for (dg in c(-3:3, s1, s1 + 1)) { g <- q(round(A$d, dg)); if (inherits(g, "err")) { rb("round ERR", dg, L); next }; gq <- toq(g); sc <- as.bigq(as.bigz(10)^abs(dg)); if (dg < 0) sc <- 1 / sc
    x <- A$q; ok <- !is.na(x); t <- x[ok] * sc; fl <- as.bigq(as.bigz(numerator(abs(t)) %/% denominator(abs(t)))); fr <- abs(t) - fl; r <- (fl + as.bigq((fr >= as.bigq(1, 2)) * 1L)) * sign(t) / sc
    gg <- gq[ok]; lost <- is.na(gg); if (any(gg[!lost] != r[!lost])) rb("round value", dg, L, as.character(g)[1])
    if (any(lost)) { pr <- decimal_precision(g); sr <- decimal_scale(g); if (any(abs(r[lost]) < as.bigq(as.bigz(10)^pr, as.bigz(10)^sr))) rb("round spurious NA", dg, L) } }
  for (fn in c("floor", "ceiling", "trunc")) { g <- q(get(fn)(A$d)); gq <- toq(g); x <- A$q; ok <- !is.na(x); fl <- as.bigq(numerator(x[ok]) %/% denominator(x[ok])); # gmp %/% floors
    isint <- denominator(x[ok]) == 1; w <- switch(fn, floor = fl, ceiling = fl + as.bigq((!isint) * 1L), trunc = { tt <- fl; neg <- x[ok] < 0 & !isint; tt[neg] <- tt[neg] + 1; tt })
    if (!eqq(gq[ok], w)) rb(fn, L, paste(as.character(g), collapse = " ")) }
  # sum, min, max, sort, mean, median, as.double, cumsum
  x <- A$q; ok <- !is.na(x)
  g <- q(sum(A$d, na.rm = TRUE)); w <- if (any(ok)) sum(x[ok]) else as.bigq(0); gq <- toq(g); if (!is.na(gq) && gq != w) rb("sum", L); if (is.na(gq) && abs(w) < as.bigq(as.bigz(10)^38, as.bigz(10)^s1)) rb("sum spurious NA", L)
  if (any(ok)) { g <- q(max(A$d, na.rm = TRUE)); if (!isTRUE(toq(g) == max(x[ok]))) rb("max", L); g <- q(min(A$d, na.rm = TRUE)); if (!isTRUE(toq(g) == min(x[ok]))) rb("min", L)
    g <- q(sort(A$d)); if (!eqq(toq(g), x[ok][order(as.numeric(x[ok]), as.character(x[ok]))]) && !all(diff(as.numeric(toq(g))) >= 0)) rb("sort", L)
    srt <- toq(q(sort(A$d))); for (i in seq_len(length(srt) - 1)) if (srt[i] > srt[i + 1]) rb("sort order", L)
    m <- q(mean(A$d, na.rm = TRUE)); w <- sum(x[ok]) / sum(ok); if (!identical(m, as.numeric(w)) ) { # as.numeric(bigq) correctly rounded? check via neighbours
       e <- abs(as.bigq(m) - w); nb <- c(m - abs(m) * .Machine$double.eps, m + abs(m) * .Machine$double.eps); if (any(abs(as.bigq(nb) - w) < e)) rb("mean not nearest", L, format(m, digits = 17)) }
    md <- q(median(A$d, na.rm = TRUE)); k <- sum(ok); so <- srt; w <- (so[(k + 1) %/% 2] + so[(k + 2) %/% 2]) / 2; e <- abs(as.bigq(md) - w); nb <- c(md - abs(md) * .Machine$double.eps, md + abs(md) * .Machine$double.eps); if (any(abs(as.bigq(nb) - w) < e)) rb("median not nearest", L, format(md, digits = 17))
    ad <- as.double(A$d); for (i in which(ok)) { e <- abs(as.bigq(ad[i]) - x[i]); nb <- c(ad[i] - abs(ad[i]) * .Machine$double.eps, ad[i] + abs(ad[i]) * .Machine$double.eps, nextafter <- ad[i]); if (any(abs(as.bigq(nb[1:2]) - x[i]) < e)) rb("as.double not nearest", L, A$txt[i]) } }
  # mtfrm equality semantic
  mm <- match(A$d, B$d); wm <- vapply(seq_len(n), function(i) { if (is.na(A$q[i])) { j <- which(is.na(B$q)) } else j <- which(!is.na(B$q) & B$q == A$q[i]); if (length(j)) j[1] else NA_integer_ }, 1L); if (!identical(mm, wm)) rb("match", L, deparse(mm), deparse(wm))
  zm <- q(zu_match(A$d, B$d)); if (!identical(zm, wm)) rb("zu_match", L, deparse(zm), deparse(wm))
  # compare with doubles
  v <- c(as.numeric(A$q)[1], runif(1, -10, 10), round(runif(1, -100, 100), sample(0:3, 1)), sample(c(0, 0.5, 0.1, 1e38, -1e38, 2^70, 1e-20, 123456789.125), 1)); v <- rep_len(v, n)
  for (op in c("==", "<", ">")) { g <- q(get(op)(A$d, v)); w <- get(op)(A$q, as.bigq(v)); if (!identical(as.logical(g), as.logical(w))) rb("cmp dbl", op, L, deparse(v), deparse(g), deparse(w)); g2 <- q(get(op)(v, A$d)); w2 <- get(op)(as.bigq(v), A$q); if (!identical(as.logical(g2), as.logical(w2))) rb("cmp dbl flipped", op, L, deparse(v)) }
  zm <- q(zu_match(A$d, v)); wm <- vapply(seq_len(n), function(i) { if (is.na(A$q[i])) { j <- which(is.na(v)); return(if (length(j)) j[1] else NA_integer_) }; j <- which(!is.na(v) & as.bigq(v) == A$q[i]); if (length(j)) j[1] else NA_integer_ }, 1L); if (!identical(zm, wm)) rb("zu_match dbl", L, deparse(v), deparse(zm), deparse(wm))
}
cat("decimal mismatches:", bad, "\n")
