# The text parser against borrowed conformance tables: Go's strconv
# (atoi_test.go, go1.23.0, BSD-3-Clause) for int64 and uint64, and Rust's
# core integer tests (1.80.0, MIT OR Apache-2.0) for all four types. The
# fixture, its provenance and the script that builds it are named in
# fixtures/parse-corpus.PROVENANCE; the credit is in inst/COPYRIGHTS.
#
# Every case that zuint's grammar can express is parsed by the constructor of
# its type and must give what the source gives: the same value, or NA with a
# zuint_cast_warning for an error. Where zuint differs on purpose, the case is
# in `deviations` below with a reason, and the test asserts zuint's documented
# behaviour for it instead. No other difference passes.
#
# The mapping (design 8: sign, then decimal, 0x hex or 0b binary digits, with
# a single _ between two digits; blank is NA):
#
# - Source type i64 or u64 (Go's int64 and uint64) applies to int64 or
#   uint64, i128 or u128 to int128 or uint128, and a narrower type (i8 to
#   u32) to all four, but only its successes and syntax errors: whether a
#   value is out of range depends on the width, and zuint's is not the
#   source's.
# - No base, base 10 and Go's base 0 are the text as it stands. Base 2 and
#   16 are the same digits behind a 0b or 0x prefix, after the sign, because
#   zuint has no base argument. Other bases (3 to 36, and 8, which zuint has
#   no syntax for) are not applicable.
# - The source's error kind (syntax or range) is not observable: both are NA
#   with a zuint_cast_warning.
# - The sources' numbers are decimal digits, so the expected value is checked
#   against gmp's reading of the text (base 0 and all) as well as against the
#   source's own number.
#
# The helpers, deviations and expected_deviations are in
# helper-parse-corpus.R (#198).

test_that("the fixture's expected values are gmp's", {
  skip_if_not_installed("gmp")
  corpus <- corpus_read()
  ok <- corpus[corpus$outcome == "ok", ]
  expect_gt(nrow(ok), 100L)
  want <- vapply(
    seq_len(nrow(ok)),
    function(i) as.character(corpus_gmp(ok$input[[i]], ok$base[[i]])),
    ""
  )
  expect_identical(want, ok$value)
})

test_that("the corpus has the tables it is credited with", {
  corpus <- corpus_read()
  n <- table(paste(corpus$source, corpus$table))
  expect_gte(n[["go parseUint64Tests"]], 17L)
  expect_gte(n[["go parseUint64BaseTests"]], 75L)
  expect_gte(n[["go parseInt64Tests"]], 25L)
  expect_gte(n[["go parseInt64BaseTests"]], 60L)
  expect_true(all(c("i128", "u128") %in% corpus$src_type))
  expect_setequal(unique(corpus$source), c("go", "rust"))
})

test_that("zuint parses what Go and Rust parse, except where it differs by design", {
  skip_if_not_installed("gmp")
  corpus <- corpus_read()
  cases <- lapply(seq_len(nrow(corpus)), function(i) {
    r <- corpus[i, ]
    types <- corpus_types(r$src_type, r$outcome)
    text <- corpus_text(r$input, r$base)
    if (is.null(types) || is.na(text)) {
      return(NULL)
    }
    # a sign on an unsigned source type is no part of a signed type's case
    unsigned_src <- startsWith(r$src_type, "u")
    lapply(types, function(type) {
      if (unsigned_src && startsWith(r$input, "-") && corpus_signed(type)) {
        return(NULL)
      }
      if (
        r$outcome == "ok" && !corpus_signed(type) && startsWith(r$value, "-")
      ) {
        return(NULL)
      }
      want <- if (r$outcome == "ok") r$value else "NA!"
      c(as.list(r), list(type = type, text = text, want = want))
    })
  })
  cases <- unlist(cases, recursive = FALSE)
  cases <- Filter(Negate(is.null), cases)
  expect_gt(length(cases), 300L)
  cases <- test_thin(cases)

  actual <- vapply(cases, function(k) corpus_actual(k$type, k$text), "")
  want <- vapply(cases, function(k) k$want, "")
  differ <- which(actual != want)

  # the cases that do not differ are the source's, exactly
  expect_identical(actual[-differ], want[-differ])

  # the ones that do are listed, with a reason, and zuint does what it says
  used <- character()
  unexplained <- character()
  for (i in differ) {
    k <- cases[[i]]
    key <- paste(k$source, k$table, k$input, k$base, k$type, sep = "/")
    doc <- corpus_reference(k$text, k$type)
    found <- NULL
    for (id in names(deviations)) {
      d <- deviations[[id]]
      if (d$matches(k)) {
        found <- id
        break
      }
    }
    if (is.null(found) || !identical(actual[[i]], doc)) {
      unexplained <- c(
        unexplained,
        sprintf(
          "%s: zuint %s, source %s, reference %s",
          key,
          actual[[i]],
          want[[i]],
          doc
        )
      )
    } else {
      used <- c(used, paste0(key, ": ", found))
    }
  }
  expect_identical(unexplained, character())
  if (!under_gctorture()) {
    expect_identical(sort(used), sort(expected_deviations))
  }
})
