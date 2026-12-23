/*
 * zu_format.c -- wide integers to text (design 8): exact decimal through
 * zufast's writers, and hex or binary with a "0x" or "0b" prefix. Negative
 * values are written as a sign and a magnitude, "-0x1", so that every
 * string reads back through zu_parse() as the same value.
 */
#include <stdio.h>
#include <stdlib.h>
#include "zu_wide.h"

SEXP zu_to_character_c(SEXP x, SEXP type_)
{
    zu_type t = zu_type_arg(type_);
    zu_check_payload(x, t);
    R_xlen_t n = XLENGTH(x);
    SEXP out = PROTECT(Rf_allocVector(STRSXP, n));
    char buf[ZUF_I128_MAX_CHARS + 1];
    for (R_xlen_t i = 0; i < n; i++) {
        zu_val v = zu_val_get(x, t, i);
        char *p = buf;
        if (v.na) { SET_STRING_ELT(out, i, NA_STRING); continue; }
        if (v.neg) *p++ = '-';
        p = zuf_write_u128(p, v.mag);
        SET_STRING_ELT(out, i, Rf_mkCharLenCE(buf, (int)(p - buf), CE_UTF8));
    }
    UNPROTECT(1);
    return out;
}

/* base 16 or 2; with `pad`, every digit of the type's width is written. */
SEXP zu_format_base_c(SEXP x, SEXP type_, SEXP base_, SEXP pad_)
{
    zu_type t = zu_type_arg(type_);
    int base = Rf_asInteger(base_);
    bool pad = Rf_asLogical(pad_) == TRUE;
    if (base != 16 && base != 2) Rf_error("zuint: base must be 16 or 2");
    zu_check_payload(x, t);
    unsigned bits_per_digit = base == 16 ? 4 : 1, width = zu_type_is_128(t) ? 128 : 64;
    unsigned max_digits = width / bits_per_digit;
    R_xlen_t n = XLENGTH(x);
    SEXP out = PROTECT(Rf_allocVector(STRSXP, n));
    char buf[1 + 2 + 128 + 1];
    static const char hex[] = "0123456789abcdef";
    for (R_xlen_t i = 0; i < n; i++) {
        zu_val v = zu_val_get(x, t, i);
        char *p = buf;
        if (v.na) { SET_STRING_ELT(out, i, NA_STRING); continue; }
        if (v.neg) *p++ = '-';
        *p++ = '0';
        *p++ = base == 16 ? 'x' : 'b';
        unsigned digits = pad ? max_digits : (zuf_int_u128_bit_width(v.mag) + bits_per_digit - 1) / bits_per_digit;
        if (digits == 0) digits = 1;
        for (unsigned k = digits; k-- > 0;) {
            zuf_u128 s = zuf_int_u128_shr(v.mag, k * bits_per_digit);
            *p++ = hex[zuf_u128_low(s) & (base == 16 ? 0xF : 0x1)];
        }
        SET_STRING_ELT(out, i, Rf_mkCharLenCE(buf, (int)(p - buf), CE_UTF8));
    }
    UNPROTECT(1);
    return out;
}

/*
 * Doubles to text through the C library's snprintf(), never R's sprintf()
 * or format(). R for Windows formats through its bundled trio, which builds
 * the digits in long double arithmetic; on Windows arm64 long double is a
 * double (LDBL_MANT_DIG 53), so from about the 16th significant digit R's
 * text is wrong there: sprintf("%.17g", 0.1) is "0.1" and
 * sprintf("%.0f", 2^53 - 1) is "9007199254740992" (#236). The UCRT's
 * snprintf(), like glibc's and macOS's, writes the exact digits, so the
 * text is the same on every platform. Do not build with
 * __USE_MINGW_ANSI_STDIO: MinGW's own formatter prints a subnormal double
 * as an x87 long double on arm64.
 *
 * kind 0: "%.1080f", every digit of the exact expansion;
 * kind 1: "%.0f", for whole values;
 * kind 2: "%.17g";
 * kind 3: the first of "%.15g", "%.16g", "%.17g" that strtod() reads back
 *         as the same double (the UCRT's strtod() is correctly rounded;
 *         R's as.double() is not where long double is a double).
 * A value that is not finite gives NA.
 */
SEXP zu_format_double_c(SEXP x, SEXP kind_)
{
    if (TYPEOF(x) != REALSXP) Rf_error("zuint: x must be a double vector");
    int kind = Rf_asInteger(kind_);
    if (kind < 0 || kind > 3) Rf_error("zuint: kind must be 0 to 3");
    R_xlen_t n = XLENGTH(x);
    const double *v = REAL(x);
    SEXP out = PROTECT(Rf_allocVector(STRSXP, n));
    /* "%.1080f" of DBL_MAX: a sign, 309 digits, a point and 1080 digits. */
    char buf[1400];
    for (R_xlen_t i = 0; i < n; i++) {
        double d = v[i];
        if (!R_FINITE(d)) { SET_STRING_ELT(out, i, NA_STRING); continue; }
        int len = -1;
        switch (kind) {
        case 0: len = snprintf(buf, sizeof buf, "%.1080f", d); break;
        case 1: len = snprintf(buf, sizeof buf, "%.0f", d); break;
        case 2: len = snprintf(buf, sizeof buf, "%.17g", d); break;
        default:
            for (int prec = 15; prec <= 17; prec++) {
                len = snprintf(buf, sizeof buf, "%.*g", prec, d);
                if (strtod(buf, NULL) == d) break;
            }
        }
        if (len < 0 || (size_t) len >= sizeof buf)
            Rf_error("zuint: a double's text did not fit its buffer");
        SET_STRING_ELT(out, i, Rf_mkCharLenCE(buf, len, CE_UTF8));
    }
    UNPROTECT(1);
    return out;
}
