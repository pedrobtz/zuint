# An exact view of the zuint classes for waldo, so that expect_identical()
# and expect_equal() compare values, not payloads (#194). Many int64 values,
# the unsigned NAs and the 128-bit and decimal values whose words fall
# there are NaN patterns as doubles, and identical() and waldo treat every
# NaN as one value: without this, expect_identical(int64(-61), int64(-60))
# passed. The proxy keeps every attribute (class, names, a decimal's
# precision and scale) and replaces the payload with its exact text, so NA
# and a value are told apart as well.
#
# waldo asks identical() of the whole object before it looks inside, so a
# list or data frame holding a zuint vector gets the same view of each
# element; one holding none is compared as it is.

zu_proxy_classes <- c(
  "zu_int64",
  "zu_uint64",
  "zu_int128",
  "zu_uint128",
  "zu_decimal128"
)

zu_has_zuint <- function(x) {
  if (inherits(x, zu_proxy_classes)) {
    return(TRUE)
  }
  is.list(x) && any(vapply(x, zu_has_zuint, logical(1)))
}

zu_exact_view <- function(x) {
  if (inherits(x, zu_proxy_classes)) {
    a <- attributes(x)
    return(list(
      attributes = a[order(names(a))],
      text = as.character(unname(x))
    ))
  }
  if (!is.list(x) || !zu_has_zuint(x)) {
    return(x)
  }
  a <- attributes(x)
  out <- lapply(unclass(x), zu_exact_view)
  a$class <- NULL
  attributes(out) <- c(a, list(zuint_class = oldClass(x)))
  out
}

zu_compare_proxy <- function(x, path) {
  if (!zu_has_zuint(x)) {
    return(list(object = x, path = path))
  }
  list(object = zu_exact_view(x), path = sprintf("zuint_text(%s)", path))
}

local({
  for (cls in c(zu_proxy_classes, "list", "data.frame")) {
    registerS3method(
      "compare_proxy",
      cls,
      zu_compare_proxy,
      envir = asNamespace("waldo")
    )
  }
})
