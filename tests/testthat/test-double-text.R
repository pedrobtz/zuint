# A double's text must not come from R's formatter: R for Windows formats
# through trio, which loses digits from about the 16th significant one
# where long double is a double (Windows arm64, #236). The doubles here are
# built from their bits, and every expected string was computed offline
# with Python's decimal.Decimal, which writes a double's exact value.

test_that("zu_double_text() writes a double's exact digits (#236)", {
  bits <- function(hex) {
    raw <- as.raw(strtoi(substring(hex, seq(1, 15, 2), seq(2, 16, 2)), 16L))
    readBin(raw, "double", size = 8L, endian = "big")
  }
  trim <- function(s) sub("0+$", "", s)
  p1 <- bits("3fb999999999999a") # 0.1
  third <- bits("3fd5555555555555") # 1/3
  b30 <- bits("3e10000000000000") # 2^-30
  b30_up <- bits("3e10000000000001") # the next double up
  big <- bits("43300c671b1fffff") # 4517236603617279, above 2^52
  b53 <- bits("433fffffffffffff") # 2^53 - 1
  sub1 <- bits("0000000000000001") # 2^-1074, the smallest subnormal
  expect_identical(zu_double_text(p1, "g17"), "0.10000000000000001")
  expect_identical(zu_double_text(third, "g17"), "0.33333333333333331")
  expect_identical(zu_double_text(sub1, "g17"), "4.9406564584124654e-324")
  expect_identical(
    zu_double_text(c(big, b53), "whole"),
    c("4517236603617279", "9007199254740991")
  )
  expect_identical(zu_double_text(-b53, "whole"), "-9007199254740991")
  expect_identical(
    trim(zu_double_text(p1, "exact")),
    "0.1000000000000000055511151231257827021181583404541015625"
  )
  expect_identical(
    trim(zu_double_text(b30, "exact")),
    "0.000000000931322574615478515625"
  )
  expect_identical(
    trim(zu_double_text(b30_up, "exact")),
    paste0(
      "0.0000000009313225746154787224201531382569187178521730174907133914",
      "530277252197265625"
    )
  )
  # 2^-1074 is 5^1074 / 10^1074: 323 zeros, then 751 digits ending in 5.
  s <- zu_double_text(sub1, "exact")
  frac <- substring(s, 3L)
  expect_identical(substr(s, 1L, 2L), "0.")
  expect_identical(nchar(frac), 1080L)
  expect_identical(nchar(trim(frac)), 1074L)
  expect_identical(regexpr("[1-9]", frac)[[1L]], 324L)
  expect_identical(
    substr(frac, 324L, 367L),
    "49406564584124654417656879286822137236505980"
  )
  expect_identical(substr(frac, 1063L, 1074L), "533447265625")
  expect_identical(
    zu_double_text(c(third, 1.8, b30_up), "shortest"),
    c("0.3333333333333333", "1.8", "9.313225746154787e-10")
  )
  expect_identical(
    zu_double_text(c(NA, NaN, Inf, -Inf), "g17"),
    rep(NA_character_, 4)
  )
})

test_that("a decimal compares with and matches a double by its exact value (#236)", {
  bits <- function(hex) {
    raw <- as.raw(strtoi(substring(hex, seq(1, 15, 2), seq(2, 16, 2)), 16L))
    readBin(raw, "double", size = 8L, endian = "big")
  }
  b30 <- bits("3e10000000000000")
  b30_up <- bits("3e10000000000001")
  b30_down <- bits("3e0fffffffffffff")
  # 2^-30 is exactly this decimal; its neighbours differ in the 25th
  # significant digit.
  d <- decimal128("0.000000000931322574615478515625", 38, 30)
  expect_identical(d == b30, TRUE)
  expect_identical(d < b30_up, TRUE)
  expect_identical(d > b30_down, TRUE)
  expect_identical(d == b30_up, FALSE)
  expect_identical(zu_match(d, c(b30_up, b30_down, b30)), 3L)
  expect_identical(zu_match(c(b30_up, b30), d), c(NA, 1L))
  # 0.1 is 0.10000000000000000555111..., between these two at scale 20.
  p1 <- bits("3fb999999999999a")
  lo <- decimal128("0.10000000000000000555", 38, 20)
  hi <- decimal128("0.10000000000000000556", 38, 20)
  expect_identical(
    c(lo < p1, hi > p1, lo == p1, hi == p1),
    c(TRUE, TRUE, FALSE, FALSE)
  )
})

test_that("cut()'s break text and Arrow's lost value keep every digit (#236)", {
  third <- readBin(
    as.raw(c(0x3f, 0xd5, rep(0x55, 6))),
    "double",
    size = 8L,
    endian = "big"
  )
  expect_identical(
    zu_break_text(c(2^53 - 1, 2^52 + 1, third, 1.8)),
    c("9007199254740991", "4503599627370497", "0.3333333333333333", "1.8")
  )
  expect_identical(zu_arrow_value(0.1), "0.10000000000000001")
  expect_identical(zu_arrow_value(2^53 - 1), "9007199254740991")
})
