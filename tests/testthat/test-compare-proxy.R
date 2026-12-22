# The helper's exact view of the zuint classes (#194): each comparison is
# seen to fail on a planted difference, NaN-pattern payloads included.

test_that("expect_identical() and expect_equal() tell NaN-pattern values apart (#194)", {
  pairs <- list(
    list(int64(-61), int64(-60)),
    list(int64(-1), int64(-2)),
    list(uint64("18446744073709551614"), NA_uint64_),
    list(uint64("18446744073709551613"), uint64("18446744073709551612")),
    list(int128(-1), int128(-2)),
    list(
      uint128("340282366920938463463374607431768211453"),
      uint128("340282366920938463463374607431768211452")
    ),
    list(decimal128("-1.23", 5, 2), decimal128("-1.24", 5, 2)),
    list(decimal128("1.23", 5, 2), decimal128("1.23", 6, 2)),
    list(c(a = int64(-1)), c(b = int64(-1)))
  )
  for (p in pairs) {
    expect_failure(expect_identical(p[[1L]], p[[2L]]))
    expect_failure(expect_equal(p[[1L]], p[[2L]]))
    expect_success(expect_identical(p[[1L]], p[[1L]]))
  }
  # inside a data frame and a list too
  expect_failure(expect_identical(
    data.frame(k = int64(c(-1, -2))),
    data.frame(k = int64(c(-1, -3)))
  ))
  expect_failure(expect_identical(list(int64(-1)), list(int64(-2))))
})
