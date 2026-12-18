source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
P(names(seq_zu(int64(c(a = 1)), 3))); P(names(seq_zu(int64(c(a = 1)), int64(c(b = 3)), length.out = 2)))
# cut differential vs base on small ints
set.seed(3); bad <- 0
q <- function(expr) tryCatch(suppressWarnings(expr), error = function(e) "ERR")
ctors <- list(int64 = int64, uint64 = uint64, int128 = int128, uint128 = uint128)
for (tn in names(ctors)) { f <- ctors[[tn]]; signed <- tn %in% c("int64", "int128")
  for (it in 1:400) {
    b <- if (signed) sample(c(-6:6, NA), 8, TRUE) else sample(c(0:12, NA), 8, TRUE)
    br <- sample(if (signed) -7:7 else 0:13, sample(2:5, 1))
    brd <- if (it %% 2) br else br + sample(c(0, 0.5), length(br), TRUE)
    for (il in c(FALSE, TRUE)) for (rt in c(FALSE, TRUE)) for (lab in list(NULL, FALSE)) for (ord in c(FALSE, TRUE)) {
      w <- q(cut(b, brd, labels = lab, include.lowest = il, right = rt, ordered_result = ord, dig.lab = 10))
      g <- q(cut(f(b), brd, labels = lab, include.lowest = il, right = rt, ordered_result = ord))
      if (!identical(g, w)) { bad <- bad + 1; if (bad < 15) { cat("MISMATCH", tn, deparse(b), "breaks", deparse(brd), il, rt, "\n"); print(g); print(w) } }
      if (signed || all(brd >= 0)) if (all(brd == round(brd))) { g2 <- q(cut(f(b), f(brd), labels = lab, include.lowest = il, right = rt, ordered_result = ord)); if (!identical(g2, w)) { bad <- bad + 1; if (bad < 15) { cat("MISMATCH zu breaks", tn, deparse(b), deparse(brd), il, rt, "\n"); print(g2); print(w) } } }
    }
  }
}
cat("cut mismatches:", bad, "\n")
x <- int64(c(a = 1, b = 5, c = 10, d = NA))
P(cut(x, c(-Inf, 3, Inf))); P(cut(x, c(0, 5, NA))); P(cut(x, c(0, 5, 5))); P(cut(x, 3)); P(cut(x, c(0, 20), labels = "all")); P(cut(x, c(0, 5, 20), labels = c("lo", "hi", "x"))); P(cut(x, c(0, 5, 20), labels = TRUE)); P(cut(x, c(0, 20), labels = TRUE)); P(cut(x, c(0, 5, 20), labels = NA)); P(cut(x, "a")); P(cut(x, factor(1:3))); P(cut(x, c(a = 0, b = 5, c = 20))); P(cut(x, c(0, 5, 20), right = NA)); P(cut(x, c(0, 5, 20), include.lowest = "yes")); P(cut(x, c(0, 5, 20), right = 0)); P(cut(x, numeric())); P(cut(x, c(TRUE, FALSE))); P(cut(x, c(0, 5, 20), labels = c("a", "a")))
P(cut(x, bit64::as.integer64(c(0, 5, 20)))); P(cut(x, uint128(c(0, 5, 20)))); P(cut(uint128(c(1, 5)), int64(c(-1, 3, 20)))); P(cut(x, decimal128(c("0.5", "5.5", "20"), 5, 1))); P(cut(decimal128(c("0.50", "5.55"), 5, 2), int64(c(0, 5, 20)))); P(cut(decimal128(c("0.50", "5.55"), 5, 2), c(0.5, 5.55, 6))); P(cut(decimal128(c("0.50", "5.55"), 5, 2), c(0.5, 5.55, 6), right = FALSE)); P(cut(decimal128(c("0.10", "0.30"), 5, 2), c(0, 0.1, 0.3))); P(cut(decimal128(c("0.10", "0.30"), 5, 2), c(0, 0.1, 0.1 + 0.2)))
P(cut(int64("9007199254740993"), c(9007199254740992, 9007199254740994))); P(cut(int64(c("9007199254740992", "9007199254740993")), int64(c("9007199254740992", "9007199254740993", "9007199254740994")), right = FALSE)); P(cut(int64(5), c(1e300, -1e300))); P(cut(int64(5), c(0, 1e-320, 10))); P(cut(int64(5), c(0.1, 0.30000000000000004, 10)));  P(cut(int64(5), c(1e22, 1e23, 0))); P(levels(cut(int64(5), c(0, 123456.7, 1e5 + 0.1, 2^53 + 2, 1e21))))
P(cut(uint64("18446744073709551614"), c(0, 2^64))); P(cut(uint64("18446744073709551614"), c(0, 18446744073709551614))); P(cut(int64(c(1, 2)), c(0, 1, 2), dig.lab = "x")); P(cut(x, c(0, 5, 20), ordered_result = TRUE)); P(cut(int64(), c(0, 1))); P(cut(x, list(0, 5)))
