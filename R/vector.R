# The base vector protocol, shared by the four classes. Each method works on
# the payload and puts the class back. Every generic bit64 defines for
# integer64 must have a method here too, or zu_int64 falls through to bit64's
# whenever bit64 is loaded (design 4.1).

# generic = method. Registered for each class by zu_s3_registrations().
zu_methods <- c(
  "[" = "zu_subset",
  "[[" = "zu_subset2",
  "[<-" = "zu_subassign",
  "[[<-" = "zu_subassign2",
  "length<-" = "zu_set_length",
  c = "zu_c",
  rep = "zu_rep",
  rev = "zu_rev",
  is.na = "zu_is_na",
  "is.na<-" = "zu_set_na",
  anyNA = "zu_any_na",
  as.character = "zu_as_character",
  as.double = "zu_as_double",
  as.integer = "zu_as_integer",
  as.logical = "zu_as_logical",
  as.list = "zu_as_list",
  as.vector = "zu_as_vector",
  as.data.frame = "zu_as_data_frame",
  format = "zu_format",
  print = "zu_print",
  str = "zu_str",
  summary = "zu_summary",
  Ops = "zu_ops",
  Math = "zu_math",
  Summary = "zu_summary_group",
  mean = "zu_mean",
  median = "zu_median",
  sort = "zu_sort",
  xtfrm = "zu_xtfrm",
  unique = "zu_unique",
  duplicated = "zu_duplicated",
  anyDuplicated = "zu_any_duplicated",
  mtfrm = "zu_mtfrm",
  diff = "zu_diff",
  "utils::head" = "zu_head",
  "utils::tail" = "zu_tail",
  chooseOpsMethod = "zu_choose_ops_method",
  # R/bit64.R
  is.numeric = "zu_is_numeric",
  is.nan = "zu_is_nan",
  is.finite = "zu_is_finite",
  is.infinite = "zu_is_infinite",
  as.complex = "zu_as_complex",
  as.raw = "zu_as_raw",
  as.Date = "zu_as_date",
  as.POSIXct = "zu_as_posixct",
  as.POSIXlt = "zu_as_posixlt",
  seq = "zu_seq",
  cut = "zu_cut",
  all.equal = "zu_all_equal",
  quantile = "zu_quantile",
  cbind = "zu_matrix_unsupported",
  rbind = "zu_matrix_unsupported",
  as.matrix = "zu_matrix_unsupported",
  aperm = "zu_matrix_unsupported",
  scale = "zu_matrix_unsupported",
  # matrixOps: %*% since R 4.3.0, crossprod() and tcrossprod() since 4.4.0.
  # bit64 has a %*% method, so without one here the answer for int64 would
  # depend on whether bit64 is loaded (#160)
  "%*%" = "zu_matrix_unsupported",
  crossprod = "zu_matrix_unsupported",
  tcrossprod = "zu_matrix_unsupported",
  # Conj(), Re(), Im(), Mod() and Arg() would read the payload (#152)
  Complex = "zu_complex_unsupported"
)

# NAMESPACE lines, written by roxygen through @evalNamespace.
zu_s3_registrations <- function() {
  classes <- zu_classes_all
  grid <- expand.grid(
    generic = names(zu_methods),
    class = classes,
    stringsAsFactors = FALSE
  )
  zu_s3_lines(grid$generic, grid$class, zu_methods[grid$generic])
}

# A generic written pkg::name, from a package zuint does not import, is
# registered when that package loads.
zu_s3_lines <- function(generic, class, method) {
  quoted <- ifelse(
    grepl("::", generic, fixed = TRUE),
    generic,
    sprintf('"%s"', generic)
  )
  sprintf("S3method(%s, %s, %s)", quoted, class, method)
}

#' @evalNamespace zu_s3_registrations()
NULL

# The payload with every attribute but names; the class goes back on with
# zu_new().
zu_unclass <- function(x) {
  attributes(x) <- if (is.null(names(x))) NULL else list(names = names(x))
  x
}

zu_type_name <- function(x) zu_types[[zu_code(x)]]

# Positions of `x[i]` that fell outside x: base fills them with its own NA,
# whose bits are a valid value here. For a numeric index they are the NA
# and too-large entries (zeros drop out, negatives never pad); otherwise
# index a vector with no NA of its own the same way.
zu_out_of_range <- function(x, i) {
  if (is.numeric(i) && !is.object(i)) {
    if (any(i < 0, na.rm = TRUE)) {
      return(NULL) # negative indices never pad
    }
    i <- i[is.na(i) | i >= 1]
    return(is.na(i) | i >= length(x) + 1)
  }
  probe <- seq_along(x)
  names(probe) <- names(x)
  is.na(probe[i])
}

zu_fill_na <- function(payload, code, where) {
  if (is.null(where) || !any(where)) {
    return(payload)
  }
  .Call(zu_fill_na_c, payload, code, where)
}

# A zuint index is a number, not its raw bits: base `[` would read those.
# Converted exactly to an integer, or NA with a warning beyond its range.
# Counts (rep()'s times, diff()'s lag, head()'s n, length<-, a width) are
# converted the same way (#153). A bit64 integer64 is converted too.
zu_index <- function(i) {
  if (is.na(zu_code(i))) i else zu_as_integer(i)
}

zu_subset <- function(x, i, ...) {
  # the dimension check first: x[, j] has a missing i too (#192)
  if (...length() > 0L) {
    zu_abort("zuint vectors have one dimension.", "type", call = sys.call())
  }
  if (missing(i)) {
    return(x)
  }
  i <- zu_index(i)
  code <- zu_code(x)
  s <- zu_unclass(x)
  zu_new(zu_fill_na(s[i], code, zu_out_of_range(x, i)), code)
}

zu_subset2 <- function(x, i, ...) {
  if (!missing(i)) {
    i <- zu_index(i)
  }
  code <- zu_code(x)
  s <- zu_unclass(x)
  out <- s[[i, ...]]
  zu_new(out, code)
}

# Positions that an assignment to `x[i]` padded rather than assigned: an
# integer probe pads with NA too.
zu_padded <- function(x, i, double = FALSE) {
  probe <- integer(length(x))
  names(probe) <- names(x)
  if (double) {
    probe[[i]] <- 0L
  } else if (missing(i)) {
    probe[] <- 0L
  } else {
    probe[i] <- 0L
  }
  is.na(probe)
}

zu_subassign <- function(x, i, ..., value) {
  if (!missing(i)) {
    i <- zu_index(i)
  }
  code <- zu_code(x)
  if (...length() > 0L) {
    zu_abort("zuint vectors have one dimension.", "type", call = sys.call())
  }
  value <- zu_unclass(zu_cast(value, code, call = sys.call()))
  s <- zu_unclass(x)
  if (missing(i)) {
    s[] <- value
    return(zu_new(s, code))
  }
  s[i] <- value
  if (length(s) > length(x)) {
    s <- zu_fill_na(s, code, zu_padded(x, i))
  }
  zu_new(s, code)
}

zu_subassign2 <- function(x, i, ..., value) {
  if (!missing(i)) {
    i <- zu_index(i)
  }
  code <- zu_code(x)
  value <- zu_unclass(zu_cast(value, code, call = sys.call()))
  s <- zu_unclass(x)
  s[[i, ...]] <- value
  if (length(s) > length(x)) {
    s <- zu_fill_na(s, code, zu_padded(x, i, double = TRUE))
  }
  zu_new(s, code)
}

zu_set_length <- function(x, value) {
  value <- zu_index(value)
  code <- zu_code(x)
  n <- length(x)
  s <- zu_unclass(x)
  length(s) <- value
  if (length(s) > n) {
    s <- zu_fill_na(s, code, seq_along(s) > n)
  }
  zu_new(s, code)
}

# Every argument takes the common type of the promotion order (design 5).
# Strings are parsed into it. A negative integer an unsigned type cannot take
# becomes NA with a warning, as in any conversion.
zu_c <- function(...) {
  args <- list(...)
  call <- sys.call()
  if (any(vapply(args, is_decimal128, logical(1)))) {
    return(dec_c(...))
  }
  kinds <- vapply(args, zu_kind, integer(1))
  if (anyNA(kinds)) {
    zu_abort(
      sprintf(
        "Can't combine %s with a zuint vector.",
        zu_kind_label(args[[which(is.na(kinds))[[1L]]]])
      ),
      "type",
      call = call
    )
  }
  code <- zu_common_code(kinds, call)
  parts <- vector("list", length(args))
  lost <- 0
  for (i in seq_along(args)) {
    r <- zu_convert(args[[i]], kinds[[i]], code)
    if (kinds[[i]] == zu_kind_dbl && r[[2L]] > 0) {
      zu_double_problem(zu_types[[code]], call)
      return(do.call(c, lapply(args, dec_dbl_quiet)))
    }
    lost <- lost + r[[2L]]
    # bare, or c() below would dispatch back here
    parts[[i]] <- zu_bare(r[[1L]])
    names(parts[[i]]) <- names(args[[i]])
  }
  zu_warn_lost(lost, zu_types[[code]], call = call)
  names(parts) <- names(args)
  zu_new(do.call(c, parts), code)
}

# rep() of an empty vector pads with base R's NA, whose bits are a value
# here (#55): those slots get the type's NA.
zu_rep <- function(x, ...) {
  code <- zu_code(x)
  out <- do.call(rep, c(list(zu_unclass(x)), lapply(list(...), zu_index)))
  if (length(x) == 0L && length(out) > 0L) {
    out <- zu_fill_na(out, code, rep(TRUE, length(out)))
  }
  zu_new(out, code)
}

# head() and tail() with a zuint `n`, which head.default() would read as
# its bits; the rest is the default method's, indexing x by its own `[`.
zu_head <- function(x, n = 6L, ...) NextMethod(n = zu_index(n))

zu_tail <- function(x, n = 6L, ...) NextMethod(n = zu_index(n))

zu_rev <- function(x) {
  if (length(x)) x[length(x):1L] else x
}

zu_is_na <- function(x) {
  out <- .Call(zu_is_na_c, x, zu_code(x))
  names(out) <- names(x)
  out
}

zu_set_na <- function(x, value) {
  x[value] <- NA
  x
}

zu_any_na <- function(x, recursive = FALSE) {
  any(zu_is_na(x))
}

zu_as_character <- function(x, ...) {
  .Call(zu_to_character_c, x, zu_code(x))
}

zu_as_double <- function(x, ...) {
  res <- .Call(zu_to_double_c, x, zu_code(x))
  if (res[[2L]] > 0) {
    zu_warn(
      sprintf(
        "%s value%s rounded in the conversion to double.",
        format(res[[2L]], scientific = FALSE),
        if (res[[2L]] == 1) " was" else "s were"
      ),
      "precision",
      call = sys.call()
    )
  }
  res[[1L]]
}

zu_as_integer <- function(x, ...) {
  res <- .Call(zu_to_integer_c, x, zu_code(x))
  zu_warn_lost(res[[2L]], "integer", call = sys.call())
  res[[1L]]
}

# A zero test in C, names dropped as base as.logical() drops them (#81).
zu_as_logical <- function(x, ...) {
  .Call(zu_compare_c, zu_compare_ops[["!="]], x, zu_code(x), 0L, zu_kind_int)
}

# By mode (#140). "any" and "list" are base's: the payload without its
# attributes, which matrix() and array() read, as.vector(data) being their
# call. A mode that names a conversion takes the method for it, warnings
# and all; the rest would read the bits.
zu_as_vector <- function(x, mode = "any") {
  if (!is.character(mode) || length(mode) != 1L || is.na(mode)) {
    return(NextMethod())
  }
  switch(
    mode,
    any = ,
    list = NextMethod(),
    character = as.character(x),
    double = ,
    numeric = as.double(x),
    integer = as.integer(x),
    logical = as.logical(x),
    zu_abort(
      sprintf(
        'as.vector(mode = "%s") is not supported for zuint vectors.',
        mode
      ),
      "unsupported",
      call = sys.call()
    )
  )
}

zu_as_list <- function(x, ...) {
  out <- lapply(seq_along(x), function(i) x[[i]])
  names(out) <- names(x)
  out
}

zu_as_data_frame <- function(
  x,
  row.names = NULL,
  optional = FALSE,
  ...,
  nm = deparse1(substitute(x))
) {
  as.data.frame.vector(
    x,
    row.names = row.names,
    optional = optional,
    ...,
    nm = nm
  )
}

# Numbers are right-justified whatever `justify` says, as format() does for
# doubles; format.data.frame() passes "left". `big.mark` groups the digits in
# `big.interval`s (threes); `width` is the minimum field width, and `trim`
# drops the padding; `zero.print` is the text a zero is written as.
zu_format <- function(
  x,
  ...,
  width = 0L,
  big.mark = "",
  justify = "right",
  big.interval = 3L,
  zero.print = NULL,
  trim = FALSE
) {
  # the digits have no decimal mark, so OutDec is the one that big.mark may
  # equal, as for base R's integers
  zu_format_text(
    zu_as_character(x),
    names(x),
    width,
    big.mark,
    big.interval,
    zero.print,
    trim,
    getOption("OutDec")
  )
}

# The exact text `s` of a vector, as format() writes it: NA as "NA", digits
# grouped by `big.mark`, right-justified in at least `width`.
zu_format_text <- function(
  s,
  nm,
  width,
  big.mark,
  big.interval = 3L,
  zero.print = NULL,
  trim = FALSE,
  decimal.mark = "."
) {
  call <- sys.call(-1L)
  width <- suppressWarnings(as.integer(zu_index(width)))
  if (length(width) != 1L || is.na(width)) {
    zu_abort("`width` must be a single number.", "type", call = call)
  }
  trim <- zu_flag(trim, "trim", call)
  big.interval <- zu_whole_arg(big.interval, "big.interval", 1L, call)
  if (
    !is.null(zero.print) &&
      !isFALSE(zero.print) &&
      !(is.character(zero.print) && length(zero.print) == 1L)
  ) {
    zu_abort(
      "`zero.print` must be a single string.",
      "unsupported",
      call = call
    )
  }
  na <- is.na(s)
  if (nzchar(big.mark)) {
    # the text always has ".", whatever OutDec says
    s[!na] <- prettyNum(
      s[!na],
      big.mark = big.mark,
      big.interval = big.interval,
      decimal.mark = decimal.mark,
      preserve.width = "none"
    )
  }
  if (is.character(zero.print)) {
    s[!na & grepl("^-?0(\\.0*)?$", s)] <- zero.print
  }
  s[na] <- "NA"
  out <- if (trim) s else formatC(s, width = max(width, nchar(s, "width"), 0L))
  names(out) <- nm
  out
}

# As print() does for a double vector: at most getOption("max.print")
# values, then a note of how many were left out.
zu_print <- function(x, ..., max = NULL) {
  type <- zu_type_name(x)
  n <- length(x)
  if (n == 0L) {
    cat(type, "(0)\n", sep = "")
    return(invisible(x))
  }
  cat("<", type, "[", n, "]>\n", sep = "")
  zu_print_values(x, zu_format, max, ...)
}

# The values of x, formatted by `fmt`, after the caller's header line.
# `quote` is print()'s, and means nothing for numbers, as for base integers.
zu_print_values <- function(x, fmt, max, quote = FALSE, ...) {
  n <- length(x)
  if (n == 0L) {
    return(invisible(x))
  }
  max <- zu_print_max(max, sys.call(-1L))
  shown <- if (n > max) x[seq_len(max)] else x
  if (max > 0L) {
    print(fmt(shown), quote = FALSE, ...)
  }
  if (n > max) {
    cat(
      " [ reached 'max' / getOption(\"max.print\") -- omitted",
      n - max,
      "entries ]\n"
    )
  }
  invisible(x)
}

# print()'s `max`: a count, truncated to a whole number as base R does; the
# first of several; an error if missing or negative.
zu_print_max <- function(max, call) {
  if (is.null(max)) {
    max <- getOption("max.print", 99999L)
  }
  max <- zu_index(max)
  v <- if (length(max) >= 1L && is.numeric(max)) max[[1L]] else NA_real_
  if (is.na(v) || v < 0) {
    zu_abort(
      "`max` must be a non-negative number.",
      "type",
      call = call
    )
  }
  as.integer(min(v, .Machine$integer.max))
}

zu_str <- function(object, ..., vec.len = 4) {
  zu_str_line(object, zu_type_name(object), zu_as_character, vec.len)
}

# str()'s one line: the type `label`, the length, and the first values as
# `as_chr` writes them.
zu_str_line <- function(object, label, as_chr, vec.len) {
  vec.len <- zu_index(vec.len)
  n <- length(object)
  shown <- object[seq_len(min(n, max(1L, round(2.5 * vec.len))))]
  vals <- as_chr(shown)
  vals[is.na(vals)] <- "NA"
  cat(
    " ",
    label,
    " ",
    if (n == 1L) "" else paste0("[1:", n, "] "),
    paste(vals, collapse = " "),
    if (length(shown) < n) " ...",
    "\n",
    sep = ""
  )
  invisible()
}

# A double of summary(), with "." as the values' own text has it.
# zu_format_double() is the same text in any session: scipen too.
zu_format_double <- function(x) {
  op <- options(scipen = 0L)
  on.exit(options(op))
  format(x, digits = 15L, decimal.mark = ".")
}

# Minimum, median, mean, maximum and the NA count. Quartiles need
# quantile(), which comes after 0.1.0.
zu_summary <- function(object, ...) {
  code <- zu_code(object)
  r <- zu_as_character(zu_new(.Call(zu_range_c, object, code, TRUE), code))
  n_na <- sum(zu_is_na(object))
  out <- c(
    "Min." = r[[1L]],
    "Median" = zu_format_double(zu_median(object, na.rm = TRUE)),
    "Mean" = zu_format_double(zu_mean(object, na.rm = TRUE)),
    "Max." = r[[2L]]
  )
  if (n_na > 0L) {
    out <- c(out, "NA's" = as.character(n_na))
  }
  out[is.na(out)] <- "NA"
  noquote(out)
}

# Claim mixed calls such as zu_int64 + integer64, which R would otherwise
# run on the raw bits after an "incompatible methods" warning (design 4.1).
zu_choose_ops_method <- function(x, y, mx, my, cl, reverse) TRUE
