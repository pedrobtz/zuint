source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
library(testthat); local_edition(3)
ok <- function(expr) tryCatch({ force(expr); "PASSES" }, error = function(e) "fails")
# lines modelled on the suite: tests/testthat/test-reduce.R:46, :302; test-arith.R:280, :283; test-arrow.R:83
P(ok(expect_identical(int64(-61), int64(-60))))                      # test-reduce.R:46 would accept a wrong product
P(ok(expect_identical(int64("-12884901892"), int64("-12884901891")))) # test-reduce.R:302
P(ok(expect_identical(uint64("18446744073709551614"), NA_uint64_)))   # test-arith.R:280 would accept a value for NA
P(ok(expect_identical(uint128("340282366920938463463374607431768211454"), uint128(NA)))) # test-arith.R:283
P(ok(expect_identical(int128("-170141183460469231731687303715884105726"), int128("-170141183460469231731687303715884105727")))) # test-arrow.R:83
P(ok(expect_identical(int128(c(1, -3)), int128(c(1, -2)))))           # test-arrow.R:409
P(ok(expect_equal(int64(-61), int64(-60))))
P(ok(expect_identical(decimal128("-1.23", 5, 2), decimal128("-1.24", 5, 2))))
P(ok(expect_identical(int64(61), int64(60))))
P(ok(expect_identical(as.character(int64(-61)), as.character(int64(-60)))))
