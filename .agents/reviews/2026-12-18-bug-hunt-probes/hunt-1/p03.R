source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
# differential: zuint vs base integer on small values
set.seed(1)
ctors <- list(int64 = int64, uint64 = uint64, int128 = int128, uint128 = uint128)
bad <- 0L
chk <- function(label, got, want) {
  if (!identical(got, want)) {
    bad <<- bad + 1L
    if (bad <= 60) { cat("MISMATCH ", label, "\n  got:  ", deparse(got, width.cutoff = 200)[1:min(3, length(deparse(got)))], "\n  want: ", deparse(want, width.cutoff=200)[1:min(3, length(deparse(want)))], "\n") }
  }
}
back <- function(z) { if (is.double(z) && !is.object(z)) return(z); o <- suppressWarnings(as.integer(z)); names(o) <- names(z); o }
q <- function(expr) tryCatch(suppressWarnings(expr), error = function(e) paste("ERR", class(e)[1]))
qb <- function(expr) tryCatch(suppressWarnings(expr), error = function(e) "ERR base")
for (tn in names(ctors)) {
  f <- ctors[[tn]]; signed <- tn %in% c("int64", "int128")
  for (it in 1:300) {
    n <- sample(0:8, 1)
    b <- if (signed) sample(c(-5:5, NA), n, TRUE) else sample(c(0:9, NA), n, TRUE)
    if (it %% 3 == 0 && n > 0) names(b) <- sample(c("a","b","a",""), n, TRUE)
    z <- f(b)
    L <- paste(tn, deparse(b))
    chk(paste("roundtrip", L), back(z), b)
    for (dec in c(FALSE, TRUE)) for (nl in list(NA, TRUE, FALSE)) {
      chk(paste("sort", dec, nl, L), back(q(sort(z, decreasing = dec, na.last = nl))), qb(sort(b, decreasing = dec, na.last = nl)))
      chk(paste("order", dec, nl, L), q(order(z, decreasing = dec, na.last = nl)), qb(order(b, decreasing = dec, na.last = nl)))
      if (n > 0) { r1 <- q(sort(z, decreasing = dec, na.last = nl, index.return = TRUE)); r2 <- qb(sort.int(b, decreasing = dec, na.last = nl, index.return = TRUE))
        if (is.list(r1) && is.list(r2)) { chk(paste("sort ix", dec, nl, L), r1$ix, r2$ix); chk(paste("sort ix x", dec, nl, L), unname(back(r1$x)), unname(r2$x)) } }
    }
    for (tm in c("average","first","last","min","max")) for (nl in list("keep", TRUE, FALSE)) chk(paste("rank", tm, nl, L), q(rank(z, ties.method = tm, na.last = nl)), qb(rank(b, ties.method = tm, na.last = nl)))
    chk(paste("unique", L), back(q(unique(z))), unique(b) |> unname())
    chk(paste("unique fromLast", L), back(q(unique(z, fromLast = TRUE))), unname(unique(b, fromLast = TRUE)))
    chk(paste("duplicated", L), q(duplicated(z)), duplicated(b))
    chk(paste("duplicated fl", L), q(duplicated(z, fromLast = TRUE)), duplicated(b, fromLast = TRUE))
    chk(paste("anyDup", L), q(anyDuplicated(z)), anyDuplicated(b))
    chk(paste("anyDup fl", L), q(anyDuplicated(z, fromLast = TRUE)), anyDuplicated(b, fromLast = TRUE))
    inc <- if (signed) c(1L, NA) else c(1L, 3L)
    chk(paste("dup inc", L), q(duplicated(z, incomparables = inc)), duplicated(b, incomparables = inc))
    chk(paste("unique inc", L), back(q(unique(z, incomparables = inc))), unname(unique(b, incomparables = inc)))
    chk(paste("anyDup inc", L), q(anyDuplicated(z, incomparables = inc)), anyDuplicated(b, incomparables = inc))
    chk(paste("rev", L), back(rev(z)), rev(b))
    chk(paste("is.na", L), is.na(z), is.na(b))
    chk(paste("anyNA", L), anyNA(z), anyNA(b))
    for (k in c(-10, -2, 0, 2, 3, 10)) { chk(paste("head", k, L), back(q(head(z, k))), head(b, k)); chk(paste("tail", k, L), back(q(tail(z, k))), tail(b, k)) }
    chk(paste("rep2", L), back(rep(z, 2)), rep(b, 2)); chk(paste("rep each", L), back(rep(z, each = 2)), rep(b, each = 2)); chk(paste("rep lo", L), back(rep(z, length.out = 5)), rep(b, length.out = 5))
    if (n > 0) chk(paste("rep times vec", L), back(rep(z, times = seq_len(n))), rep(b, times = seq_len(n)))
    if (signed) for (lg in 1:3) for (df in 1:2) chk(paste("diff", lg, df, L), back(q(diff(z, lag = lg, differences = df))), qb(diff(b, lag = lg, differences = df)))
    for (nr in c(FALSE, TRUE)) {
      if (signed || !anyNA(b) || nr) { chk(paste("sum", nr, L), unname(back(q(sum(z, na.rm = nr)))), sum(b, na.rm = nr)) }
      chk(paste("prod", nr, L), as.double(unname(back(q(prod(z, na.rm = nr))))), prod(b, na.rm = nr))
      chk(paste("min", nr, L), as.double(unname(back(q(min(z, na.rm = nr))))), as.double(qb(min(b, na.rm = nr))))
      chk(paste("max", nr, L), as.double(unname(back(q(max(z, na.rm = nr))))), as.double(qb(max(b, na.rm = nr))))
      chk(paste("range", nr, L), as.double(unname(back(q(range(z, na.rm = nr))))), as.double(qb(range(b, na.rm = nr))))
      chk(paste("mean", nr, L), q(mean(z, na.rm = nr)), { m <- mean(b, na.rm = nr); if (is.nan(m)) m else m })
      chk(paste("median", nr, L), q(median(z, na.rm = nr)), as.double(median(b, na.rm = nr)))
      chk(paste("any", nr, L), q(any(z, na.rm = nr)), any(as.logical(b), na.rm = nr)); chk(paste("all", nr, L), q(all(z, na.rm = nr)), all(as.logical(b), na.rm = nr))
    }
    if (signed) { chk(paste("cumsum", L), back(cumsum(z)), cumsum(b)); chk(paste("cumprod", L), {r <- back(cumprod(z)); storage.mode(r) <- "double"; r}, {r <- cumprod(b); r}) }
    chk(paste("cummax", L), back(cummax(z)), cummax(b)); chk(paste("cummin", L), back(cummin(z)), cummin(b))
    if (signed) { chk(paste("abs", L), back(abs(z)), abs(b)); chk(paste("sign", L), back(sign(z)), {s <- as.integer(sign(b)); names(s) <- names(b); s}); chk(paste("neg", L), back(-z), -b) }
    chk(paste("!", L), !z, !b); chk(paste("as.logical", L), as.logical(z), as.logical(b)); chk(paste("as.character", L), as.character(z), as.character(b)); chk(paste("as.double", L), as.double(z), as.double(b))
    chk(paste("format", L), format(z), format(b)); chk(paste("format w", L), format(z, width = 6), format(b, width = 6))
    # binary
    m <- sample(c(1L, n), 1); b2 <- if (signed) sample(c(-5:5, NA), m, TRUE) else sample(c(0:9, NA), m, TRUE)
    if (n > 0 && m > 0) { z2 <- f(b2); L2 <- paste(L, "|", deparse(b2))
      for (op in c("==", "!=", "<", "<=", ">", ">=", "&", "|")) { g <- get(op); chk(paste(op, L2), g(z, z2), g(b, b2)); chk(paste(op, "int", L2), g(z, b2), g(b, b2)); chk(paste(op, "intL", L2), g(b, z2), g(b, b2)); chk(paste(op, "dbl", L2), g(z, as.double(b2)), g(b, b2)) }
      for (op in c("+", "-", "*", "%/%", "%%")) { g <- get(op); want <- g(b, b2); if (!signed && any(want < 0, na.rm = TRUE)) next
        chk(paste(op, L2), back(q(g(z, z2))), want); chk(paste(op, "int", L2), back(q(g(z, b2))), want); chk(paste(op, "intL", L2), back(q(g(b, z2))), want); chk(paste(op, "dbl", L2), back(q(g(z, as.double(b2)))), want) }
      chk(paste("/", L2), z / z2, b / b2)
      chk(paste("match", L2), match(z, z2), match(b, b2)); chk(paste("zu_match", L2), zu_match(z, z2), match(b, b2)); chk(paste("zu_match int", L2), zu_match(z, b2), match(b, b2)); chk(paste("zu_match intL", L2), zu_match(b, z2), match(b, b2)); chk(paste("zu_match dbl", L2), zu_match(z, as.double(b2)), match(b, b2))
      chk(paste("%in%", L2), z %in% z2, b %in% b2); chk(paste("%zin%", L2), z %zin% z2, b %in% b2)
      chk(paste("table", L2), { t <- table(unname(z), useNA = "ifany"); setNames(as.integer(t), names(t)) }, { t <- table(unname(b), useNA = "ifany"); setNames(as.integer(t), names(t)) })
      e <- sample(0:3, m, TRUE); if (signed) { want <- b ^ e; chk(paste("^", L2, deparse(e)), {r <- back(q(z ^ e)); storage.mode(r) <- "double"; r}, want) }
    }
  }
}
cat("mismatches:", bad, "\n")
