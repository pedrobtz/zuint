source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
d <- decimal128(c("0.50", "1.25", "3.00"), 5, 2); x <- int64(1:3)
run <- function() { P(zu_match(d, c(1.25, 3))); P(zu_match(c(0.5, 3), d)); P(d %zin% 1.25); P(zu_match(d, 3)); P(zu_match(decimal128("3", 5, 0), 3)); P(cut(d, c(0.25, 1.25, 5))); P(cut(x, c(0.5, 1.5, 3.25))); P(zu_cut(x, c(0.5, 1.5, 3.25))); P(cut(x, c(0, 2, 3))); P(unique(c(d, d))); P(d == 1.25); P(match(d, 1.25)); P(d %in% 1.25); P(zu_match(int64(3), 3.5)); P(zu_match(3.5, decimal128("3.5", 5, 1))); P(setdiff(d, 1.25)); P(decimal128(1.25, 5, 2)); P(d + 0.25); P(decimal128(0.1, 5, 2)); P(decimal128(1/3, 9, 6)) }
cat("--- C numeric locale\n"); run()
cat("--- de_DE numeric locale\n"); suppressWarnings(Sys.setlocale("LC_NUMERIC", "de_DE.UTF-8")); run()
