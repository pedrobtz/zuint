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

corpus_read <- function() {
  x <- utils::read.csv(
    test_path("fixtures", "parse-corpus.csv"),
    colClasses = "character",
    na.strings = character(),
    encoding = "UTF-8",
    stringsAsFactors = FALSE
  )
  x$derived <- x$derived == "TRUE"
  x
}

# The widths a source type applies to, or NULL when it applies to none.
corpus_types <- function(src_type, outcome) {
  same <- c(
    int64 = "int64",
    i64 = "int64",
    uint64 = "uint64",
    u64 = "uint64",
    i128 = "int128",
    u128 = "uint128"
  )
  if (src_type %in% names(same)) {
    return(same[[src_type]])
  }
  # a narrower type: what does not depend on the width
  if (outcome %in% c("ok", "syntax")) zu_all_types else NULL
}

# The text zuint is given for a case, or NA when zuint has no syntax for the
# source's base.
corpus_text <- function(input, base) {
  if (base %in% c("", "10", "0")) {
    return(input)
  }
  prefix <- switch(base, "2" = "0b", "16" = "0x", return(NA_character_))
  m <- regmatches(input, regexec("^([+-]?)(.*)$", input))[[1]]
  paste0(m[[2]], prefix, m[[3]])
}

corpus_signed <- function(type) type %in% c("int64", "int128")

# The text of each type's NA sentinel, which is no value.
corpus_sentinel <- function(type) {
  switch(
    type,
    int64 = "-9223372036854775808",
    uint64 = "18446744073709551615",
    int128 = "-170141183460469231731687303715884105728",
    uint128 = "340282366920938463463374607431768211455"
  )
}

# Digits in a base, 2 to 36, as bigz: gmp reads a base only from a prefix.
corpus_digits <- function(digits, base) {
  d <- match(strsplit(tolower(digits), "")[[1]], c(0:9, letters)) - 1L
  stopifnot(!anyNA(d), all(d < base))
  v <- gmp::as.bigz(0)
  for (x in d) {
    v <- v * base + x
  }
  v
}

# gmp's reading of a source's text and base, the sign taken off first and
# Go's 0o prefix and underscores handled here, since gmp has neither.
corpus_gmp <- function(input, base) {
  neg <- startsWith(input, "-")
  body <- sub("^[+-]", "", input)
  body <- sub("^0[oO]", "0", body)
  body <- gsub("_", "", body, fixed = TRUE)
  v <- switch(
    base,
    "0" = gmp::as.bigz(body), # gmp reads 0x, 0b and a leading 0 as Go's base 0
    corpus_digits(body, if (base == "") 10L else as.integer(base))
  )
  if (neg) -v else v
}

# zuint's grammar written out with gmp: what a deviating case must give.
# "NA!" is NA with a zuint_cast_warning, "NA" is NA without one.
corpus_reference <- function(text, type) {
  if (grepl("^[ \t\n\r\f\v]*$", text)) {
    return("NA")
  }
  digits <- paste0(
    "^[+-]?(0[xX][0-9a-fA-F]+(_[0-9a-fA-F]+)*",
    "|0[bB][01]+(_[01]+)*",
    "|[0-9]+(_[0-9]+)*)$"
  )
  if (!grepl(digits, text)) {
    return("NA!")
  }
  neg <- startsWith(text, "-")
  body <- gsub("_", "", sub("^[+-]", "", text), fixed = TRUE)
  v <- if (grepl("^0[xX]", body)) {
    corpus_digits(substring(body, 3), 16L)
  } else if (grepl("^0[bB]", body)) {
    corpus_digits(substring(body, 3), 2L)
  } else {
    corpus_digits(body, 10L)
  }
  if (neg) {
    v <- -v
  }
  r <- oracle_range(type)
  if (v < r$min || v > r$max) "NA!" else as.character(v)
}

# What zuint's constructor gives, as text: the value, "NA" or "NA!".
corpus_actual <- function(type, text) {
  warned <- FALSE
  x <- withCallingHandlers(
    zu_ctor(type)(text),
    zuint_cast_warning = function(w) {
      warned <<- TRUE
      invokeRestart("muffleWarning")
    }
  )
  if (!is.na(x)) {
    as.character(x)
  } else if (warned) {
    "NA!"
  } else {
    "NA"
  }
}

# The deliberate differences from the sources. `matches(case)` says which
# differing cases the reason covers; what zuint must give for them is always
# corpus_reference(), the grammar above, so a class cannot swallow a bug.
deviations <- list(
  blank = list(
    reason = "a blank string is NA without a warning, as for as.integer(); both sources call it an error",
    matches = function(k) grepl("^[ \t\n\r\f\v]*$", k$text)
  ),
  sentinel = list(
    reason = "the NA sentinel is not a value: int64 and int128 MIN and uint64 and uint128 MAX are NA (design 4)",
    matches = function(k) {
      k$outcome == "ok" && k$value == corpus_sentinel(k$type)
    }
  ),
  go_octal = list(
    reason = "zuint has no octal: with base 0 Go reads a leading 0 as octal, zuint as decimal",
    matches = function(k) {
      k$source == "go" && k$base == "0" && grepl("^[+-]?0[0-9_]+$", k$input)
    }
  ),
  go_0o = list(
    reason = "zuint has no 0o prefix, which Go reads with base 0",
    matches = function(k) {
      k$source == "go" && k$base == "0" && grepl("^[+-]?0[oO]", k$input)
    }
  ),
  go_underscore_after_prefix = list(
    reason = "zuint allows _ only between two digits; Go also allows one right after 0x or 0b",
    matches = function(k) {
      k$source == "go" && k$base == "0" && grepl("^[+-]?0[xXbB]_", k$input)
    }
  ),
  go_underscore_explicit_base = list(
    reason = "zuint reads _ in any base; Go allows it only with base 0",
    matches = function(k) {
      k$source == "go" &&
        k$base %in% c("2", "10", "16") &&
        grepl("_", k$input, fixed = TRUE)
    }
  ),
  go_unsigned_sign = list(
    reason = "zuint reads a sign on unsigned types, where it must leave a representable value: Go's ParseUint refuses + and -",
    matches = function(k) {
      k$source == "go" && k$src_type == "uint64" && grepl("^[+-]", k$input)
    }
  )
)

# Every difference, one line each: "source/table/input/base/type: class", 56
# in all (16 blank, 17 sentinel, 7 octal, 3 0o, 4 underscore after a prefix,
# 7 underscore with an explicit base, 2 sign on an unsigned type).
expected_deviations <- c(
  "go/parseInt64BaseTests/-012345/0/int64: go_octal",
  "go/parseInt64BaseTests/-0_1_2_3_4_5/0/int64: go_octal",
  "go/parseInt64BaseTests/-0x_1_2_3_4_5/0/int64: go_underscore_after_prefix",
  "go/parseInt64BaseTests/-1000000000000000000000000000000000000000000000000000000000000000/2/int64: sentinel",
  "go/parseInt64BaseTests/-9223372036854775808/0/int64: sentinel",
  "go/parseInt64BaseTests//0/int64: blank",
  "go/parseInt64BaseTests/012345/0/int64: go_octal",
  "go/parseInt64BaseTests/0_1_2_3_4_5/0/int64: go_octal",
  "go/parseInt64BaseTests/0x_1_2_3_4_5/0/int64: go_underscore_after_prefix",
  "go/parseInt64Tests/-1_2_3_4_5/10/int64: go_underscore_explicit_base",
  "go/parseInt64Tests/-9223372036854775808/10/int64: sentinel",
  "go/parseInt64Tests//10/int64: blank",
  "go/parseUint64BaseTests//0/uint64: blank",
  "go/parseUint64BaseTests/012345/0/uint64: go_octal",
  "go/parseUint64BaseTests/01777777777777777777777/0/uint64: sentinel",
  "go/parseUint64BaseTests/0200000000000000000000/0/uint64: go_octal",
  "go/parseUint64BaseTests/0O377/0/uint64: go_0o",
  "go/parseUint64BaseTests/0_1_2_3_4_5/0/uint64: go_octal",
  "go/parseUint64BaseTests/0b_1_0_1/0/uint64: go_underscore_after_prefix",
  "go/parseUint64BaseTests/0o377/0/uint64: go_0o",
  "go/parseUint64BaseTests/0o_1_2_3_4_5/0/uint64: go_0o",
  "go/parseUint64BaseTests/0xFFFFFFFFFFFFFFFF/0/uint64: sentinel",
  "go/parseUint64BaseTests/0x_1_2_3_4_5/0/uint64: go_underscore_after_prefix",
  "go/parseUint64BaseTests/10_1/2/uint64: go_underscore_explicit_base",
  "go/parseUint64BaseTests/18446744073709551615/0/uint64: sentinel",
  "go/parseUint64BaseTests/1_01/2/uint64: go_underscore_explicit_base",
  "go/parseUint64BaseTests/1_0_1/2/uint64: go_underscore_explicit_base",
  "go/parseUint64BaseTests/1_2_3_4_5/10/uint64: go_underscore_explicit_base",
  "go/parseUint64BaseTests/1_2_3_4_5/16/uint64: go_underscore_explicit_base",
  "go/parseUint64Tests/+1/10/uint64: go_unsigned_sign",
  "go/parseUint64Tests/-0/10/uint64: go_unsigned_sign",
  "go/parseUint64Tests//10/uint64: blank",
  "go/parseUint64Tests/18446744073709551615/10/uint64: sentinel",
  "go/parseUint64Tests/1_2_3_4_5/10/uint64: go_underscore_explicit_base",
  "rust/test_can_not_overflow/1111111111111111111111111111111111111111111111111111111111111111/2/uint64: sentinel",
  "rust/test_can_not_overflow/11111111111111111111111111111111111111111111111111111111111111111111111111111111111111111111111111111111111111111111111111111111/2/uint128: sentinel",
  "rust/test_can_not_overflow/18446744073709551615/10/uint64: sentinel",
  "rust/test_can_not_overflow/340282366920938463463374607431768211455/10/uint128: sentinel",
  "rust/test_can_not_overflow/ffffffffffffffff/16/uint64: sentinel",
  "rust/test_can_not_overflow/ffffffffffffffffffffffffffffffff/16/uint128: sentinel",
  "rust/test_empty///int128: blank",
  "rust/test_empty///int64: blank",
  "rust/test_empty///uint128: blank",
  "rust/test_empty///uint64: blank",
  "rust/test_from_str/ //int128: blank",
  "rust/test_from_str/ //int64: blank",
  "rust/test_from_str/ //uint128: blank",
  "rust/test_from_str/ //uint64: blank",
  "rust/test_from_str///int128: blank",
  "rust/test_from_str///int64: blank",
  "rust/test_from_str///uint128: blank",
  "rust/test_from_str///uint64: blank",
  "rust/test_int_from_str_overflow/-170141183460469231731687303715884105728//int128: sentinel",
  "rust/test_int_from_str_overflow/-9223372036854775808//int64: sentinel",
  "rust/test_int_from_str_overflow/18446744073709551615//uint64: sentinel",
  "rust/test_int_from_str_overflow/340282366920938463463374607431768211455//uint128: sentinel"
)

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
