/*
 * zu_arrow.c -- the Arrow C Data Interface bridge (design 9.1).
 *
 * The kernels behind zuint's zuarrow registrations (design 9): zuarrow
 * calls them through the `to` and `from` handlers in R/arrow.R.
 *
 * Formats:
 *   int64    "l"
 *   uint64   "L"
 *   int128   "w:16" + arrow.opaque {"type_name":"hugeint","vendor_name":"DuckDB"}
 *            (DuckDB's lossless export); on import also "d:P,0" with
 *            P <= 38, when the caller asks for int128 and the column is not
 *            an arrow.opaque type
 *   uint128  "w:16" + arrow.opaque {"type_name":"uhugeint","vendor_name":"DuckDB"}
 *
 * The extension's JSON and the decimal format are read by zu_metadata.c,
 * which the fuzz target builds without R.
 *
 * A 128-bit value is 16 bytes of native-endian two's complement, low word
 * first on little-endian machines. A decimal128 is read as those bits with
 * no range check: DuckDB's default export writes HUGEINT values beyond 38
 * digits this way.
 *
 * Import copies (zero-copy waits for the ALTREP views) and borrows the
 * caller's structs: it never releases them. Export allocates the structs and
 * their buffers with malloc, because the consumer may call release from any
 * thread and so it must not touch R. The external pointers that carry the
 * exported structs release whatever is still owned when collected; a
 * consumer that moves a struct out (setting its release to NULL) takes that
 * job over.
 *
 * Export returns an array handle in nanoarrow's r.h layout, the form zuarrow
 * takes from a `from` handler: an external pointer to the ArrowArray, classed
 * "nanoarrow_array", whose tag is the schema's external pointer, classed
 * "nanoarrow_schema".
 *
 * NA and null map to each other both ways. A valid engine value that equals
 * a type's NA bit pattern imports as NA and is counted as lost; the R handler
 * applies zuarrow's `lossy` policy to the count.
 */
#include "zu_wide.h"
#include "zu_metadata.h"
#include "vendor/arrow/abi.h"
#include <stdlib.h>
#include <stdatomic.h>

#define ZU_ARROW_FLAG_NULLABLE 2

/* The big-endian branches below are not reachable on any machine CI
   builds on (x86-64 and arm64 are little-endian), so the byte order is a
   parameter: zu_arrow_byteorder_c() runs both orders on any machine, and
   test-arrow.R checks the big-endian one's word order (#204). */
static int zu_little_endian(void)
{
    const uint16_t one = 1;
    unsigned char b;
    memcpy(&b, &one, 1);
    return b == 1;
}

static zuf_u128 zu_read16_order(const unsigned char *p, int little)
{
    uint64_t w0, w1;
    memcpy(&w0, p, 8);
    memcpy(&w1, p + 8, 8);
    return little ? zuf_u128_make(w1, w0) : zuf_u128_make(w0, w1);
}

static void zu_write16_order(unsigned char *p, zuf_u128 v, int little)
{
    uint64_t lo = zuf_u128_low(v), hi = zuf_u128_high(v);
    if (little) { memcpy(p, &lo, 8); memcpy(p + 8, &hi, 8); }
    else { memcpy(p, &hi, 8); memcpy(p + 8, &lo, 8); }
}

static zuf_u128 zu_read16(const unsigned char *p)
{
    return zu_read16_order(p, zu_little_endian());
}

static void zu_write16(unsigned char *p, zuf_u128 v)
{
    zu_write16_order(p, v, zu_little_endian());
}

/* ---- schema metadata ---------------------------------------------------- */

#define ZU_STR_(x) #x
#define ZU_STR(x) ZU_STR_(x)
#define ZU_TOO_MANY "the schema's metadata has more than " ZU_STR(ZU_METADATA_MAX_ENTRIES) " entries"

/* For the tests: zu_metadata_get_bounded() on a raw vector, bounded by its
   length. The value as a string, or NULL; past the entry cap, an error. */
SEXP zu_metadata_get_c(SEXP raw, SEXP key)
{
    if (TYPEOF(raw) != RAWSXP || !Rf_isString(key) || XLENGTH(key) != 1 || STRING_ELT(key, 0) == NA_STRING)
        Rf_error("zuint: expected a raw vector and a key");
    int32_t len = 0;
    bool too_many;
    const char *md = (const char *)RAW(raw);
    const char *v = zu_metadata_get_bounded(md, md + XLENGTH(raw), CHAR(STRING_ELT(key, 0)), &len, &too_many);
    if (too_many) Rf_error("zuint: %s", ZU_TOO_MANY);
    return v ? Rf_ScalarString(Rf_mkCharLenCE(v, len, CE_UTF8)) : R_NilValue;
}

/* The zuint type a schema maps to; or 0 with *why set, when it is not one
   of zuint's types; or -1 with *why set, when the schema cannot be read. */
static int zu_schema_type(const struct ArrowSchema *s, const char **why)
{
    const char *f = s->format;
    *why = NULL;
    if (f == NULL) { *why = "the schema has no format"; return 0; }
    /* a dictionary's format is its indices' type: never read indices as values */
    if (s->dictionary != NULL) { *why = "the array is dictionary-encoded"; return 0; }
    if (s->n_children != 0) { *why = "the array has children"; return 0; }
    if (strcmp(f, "l") == 0) return ZU_INT64;
    if (strcmp(f, "L") == 0) return ZU_UINT64;
    bool fsb = strcmp(f, "w:16") == 0, dec = strncmp(f, "d:", 2) == 0;
    if (!fsb && !dec) { *why = "the format is not one zuint imports"; return 0; }
    int p = 0, sc = 0, bits = 0;
    bool dec128 = dec && zu_decimal_format(f, &p, &sc, &bits) && bits == 128;
    /* The extension first: an arrow.opaque type is DuckDB's hugeint or
       uhugeint, or not zuint's, so a decimal under another opaque type is
       never read as its bits (#154). DuckDB reads hugeint and uhugeint on
       any 16-byte storage, a decimal128 too, as the 128 bits. Past the
       metadata's entry cap the extension cannot be read, and reading the
       storage instead would change the type (#166). */
    int32_t nlen = 0, mlen = 0;
    bool too_many;
    const char *name = zu_metadata_get_bounded(s->metadata, NULL, "ARROW:extension:name", &nlen, &too_many);
    if (too_many) { *why = ZU_TOO_MANY; return -1; }
    if (name && nlen == 12 && memcmp(name, "arrow.opaque", 12) == 0) {
        const char *md = zu_metadata_get_bounded(s->metadata, NULL, "ARROW:extension:metadata", &mlen, NULL);
        int t = (fsb || dec128) && md ? zu_opaque_duckdb_type(md, (size_t)mlen) : ZU_OPAQUE_OTHER;
        if (t == ZU_OPAQUE_HUGEINT) return ZU_INT128;
        if (t == ZU_OPAQUE_UHUGEINT) return ZU_UINT128;
        *why = "an arrow.opaque type maps to a zuint type only as DuckDB's hugeint or uhugeint";
        return 0;
    }
    if (dec) {
        if (!dec128 || p < 1 || p > 38) {
            *why = "only decimal128 with precision up to 38 maps to int128";
            return 0;
        }
        if (sc != 0) { *why = "a decimal with a non-zero scale is not an integer"; return 0; }
        return ZU_INT128;
    }
    *why = "fixed-size binary maps to a zuint type only as DuckDB's arrow.opaque hugeint or uhugeint";
    return 0;
}

static const struct ArrowSchema *zu_schema_arg(SEXP schema)
{
    if (TYPEOF(schema) != EXTPTRSXP || R_ExternalPtrAddr(schema) == NULL)
        Rf_error("zuint: `schema` must be an external pointer to an ArrowSchema");
    const struct ArrowSchema *s = (const struct ArrowSchema *)R_ExternalPtrAddr(schema);
    if (s->release == NULL) Rf_error("zuint: the ArrowSchema has been released");
    return s;
}

static const struct ArrowArray *zu_array_arg(SEXP array)
{
    if (TYPEOF(array) != EXTPTRSXP || R_ExternalPtrAddr(array) == NULL)
        Rf_error("zuint: `array` must be an external pointer to an ArrowArray");
    const struct ArrowArray *a = (const struct ArrowArray *)R_ExternalPtrAddr(array);
    if (a->release == NULL) Rf_error("zuint: the ArrowArray has been released");
    if (a->length < 0 || a->offset < 0) Rf_error("zuint: the ArrowArray has a negative length or offset");
    /* The producer's offset and length are trusted no further than this:
       the last index read, offset + length - 1, and its byte position, at
       most 16 bytes a value, must fit in int64_t (#81). */
    if (a->length > INT64_MAX / 16 || a->offset > INT64_MAX / 16 - a->length)
        Rf_error("zuint: the ArrowArray's offset and length are out of range");
    if (a->n_buffers != 2) Rf_error("zuint: expected an ArrowArray with 2 buffers, not %d", (int)a->n_buffers);
    if (a->length > 0 && a->buffers[1] == NULL) Rf_error("zuint: the ArrowArray has no data buffer");
    return a;
}

/* The type code a schema maps to, or an R error saying why not. */
SEXP zu_arrow_type_c(SEXP schema)
{
    const char *why;
    int t = zu_schema_type(zu_schema_arg(schema), &why);
    if (t < 0) Rf_error("zuint: %s", why);
    return t ? Rf_ScalarInteger(t) : Rf_ScalarString(Rf_mkChar(why));
}

/* For the tests: the type a schema with this format and metadata (a raw
   vector of Arrow's binary metadata, or NULL) maps to, so a format no Arrow
   library will build (decimal128 precision 39) can be classified. The
   schema lives on the stack for the call. */
SEXP zu_arrow_format_type_c(SEXP format, SEXP metadata)
{
    if (!Rf_isString(format) || XLENGTH(format) != 1 || STRING_ELT(format, 0) == NA_STRING)
        Rf_error("zuint: `format` must be a string");
    if (metadata != R_NilValue && TYPEOF(metadata) != RAWSXP) Rf_error("zuint: `metadata` must be raw or NULL");
    struct ArrowSchema s;
    memset(&s, 0, sizeof s);
    s.format = CHAR(STRING_ELT(format, 0));
    if (metadata != R_NilValue) s.metadata = (const char *)RAW(metadata);
    const char *why;
    int t = zu_schema_type(&s, &why);
    if (t < 0) Rf_error("zuint: %s", why);
    return t ? Rf_ScalarInteger(t) : Rf_ScalarString(Rf_mkChar(why));
}

/* The schema's format string, for messages. */
SEXP zu_arrow_format_c(SEXP schema)
{
    const struct ArrowSchema *s = zu_schema_arg(schema);
    return s->format ? Rf_mkString(s->format) : R_NilValue;
}

/* The schema's name, the column's, for messages: "" when it has none. */
SEXP zu_arrow_name_c(SEXP schema)
{
    const struct ArrowSchema *s = zu_schema_arg(schema);
    return Rf_ScalarString(Rf_mkCharCE(s->name ? s->name : "", CE_UTF8));
}

/* ---- import ------------------------------------------------------------- */

static bool zu_valid(const struct ArrowArray *a, int64_t j)
{
    const unsigned char *v = (const unsigned char *)a->buffers[0];
    return a->null_count == 0 || v == NULL || (v[j >> 3] >> (j & 7)) & 1;
}

/* list(payload, n_lost, type) for an array whose schema maps to `t`. With
   `wide`, a 64-bit column is read as its 128-bit counterpart, int64 as
   int128 and uint64 as uint128, so that a prototype of a 128-bit type gets
   INT64_MIN and UINT64_MAX, which no 128-bit NA pattern equals, as values
   (#167). */
static SEXP zu_import(const struct ArrowArray *a, zu_type t, bool wide)
{
    zu_type to = wide && !zu_type_is_128(t) ? (zu_type)(t + 2) : t;
    R_xlen_t n = (R_xlen_t)a->length, lost = 0;
    SEXP out = PROTECT(zu_alloc(to, n));
    const unsigned char *data = (const unsigned char *)a->buffers[1];
    for (R_xlen_t i = 0; i < n; i++) {
        int64_t j = a->offset + (int64_t)i;
        bool valid = zu_valid(a, j), sentinel;
        if (to != t) {
            uint64_t v = 0;
            if (valid) memcpy(&v, data + 8 * j, 8);
            uint64_t high = t == ZU_INT64 && (v & ZU_SIGN64) ? ~UINT64_C(0) : 0;
            zu_set128(COMPLEX(out), i, valid ? zuf_u128_make(high, v) : zu_na128(to));
            sentinel = false;
        } else if (zu_type_is_128(t)) {
            zuf_u128 v = valid ? zu_read16(data + 16 * j) : zu_na128(t);
            sentinel = valid && zuf_u128_cmp(v, zu_na128(t)) == 0;
            zu_set128(COMPLEX(out), i, valid ? v : zu_na128(t));
        } else {
            uint64_t v = 0;
            if (valid) memcpy(&v, data + 8 * j, 8);
            sentinel = valid && v == zu_na64(t);
            zu_set64(REAL(out), i, valid ? v : zu_na64(t));
        }
        lost += sentinel;
    }
    SEXP res = PROTECT(Rf_allocVector(VECSXP, 3));
    SET_VECTOR_ELT(res, 0, out);
    SET_VECTOR_ELT(res, 1, Rf_ScalarReal((double)lost));
    SET_VECTOR_ELT(res, 2, Rf_ScalarInteger(to));
    UNPROTECT(2);
    return res;
}

static zu_type zu_import_type(SEXP schema)
{
    const char *why;
    int t = zu_schema_type(zu_schema_arg(schema), &why);
    if (t <= 0) Rf_error("zuint: cannot import this array: %s", why);
    return (zu_type)t;
}

/* The C Data Interface carries no buffer sizes, so the import reads as many
   bytes as the schema's format says a value takes. A schema that is not the
   array's own would make it read past the data buffer (#61). zuarrow passes
   the column's own pair, though not always the struct the array's handle
   holds: an array handle in nanoarrow's r.h layout carries its own schema in
   its tag, and when it does, its format must be this schema's. */
static void zu_check_own_schema(SEXP array, SEXP schema)
{
    SEXP own = TYPEOF(array) == EXTPTRSXP ? R_ExternalPtrTag(array) : R_NilValue;
    if (TYPEOF(own) == EXTPTRSXP && R_ExternalPtrAddr(own) != NULL) {
        const struct ArrowSchema *o = (const struct ArrowSchema *)R_ExternalPtrAddr(own);
        const struct ArrowSchema *s = zu_schema_arg(schema);
        if (o->release != NULL && (o->format == NULL || s->format == NULL || strcmp(o->format, s->format) != 0))
            Rf_error("zuint: the schema is not the array's own");
    }
}

SEXP zu_from_arrow_c(SEXP array, SEXP schema, SEXP wide)
{
    if (!Rf_isLogical(wide) || XLENGTH(wide) != 1 || LOGICAL(wide)[0] == NA_LOGICAL)
        Rf_error("zuint: `wide` must be TRUE or FALSE");
    zu_check_own_schema(array, schema);
    zu_type t = zu_import_type(schema);
    return zu_import(zu_array_arg(array), t, LOGICAL(wide)[0]);
}

/* The byte width of a small integer format (int8 to uint32), negative for
   the signed ones, or 0 for any other schema. */
static int zu_small_width(const struct ArrowSchema *s)
{
    const char *f = s->format;
    if (f == NULL || s->dictionary != NULL || s->n_children != 0 || f[0] == '\0' || f[1] != '\0') return 0;
    switch (f[0]) {
    case 'c': return -1;
    case 'C': return 1;
    case 's': return -2;
    case 'S': return 2;
    case 'i': return -4;
    case 'I': return 4;
    default: return 0;
    }
}

/* list(int64 payload, 0, 1L) for an array of a small integer format, read
   exactly, so that a zuint prototype casts the values themselves rather
   than R integers, whose NA is INT32_MIN (#155); NULL for any other
   format. */
SEXP zu_from_arrow_small_c(SEXP array, SEXP schema)
{
    int w = zu_small_width(zu_schema_arg(schema));
    if (w == 0) return R_NilValue;
    zu_check_own_schema(array, schema);
    const struct ArrowArray *a = zu_array_arg(array);
    R_xlen_t n = (R_xlen_t)a->length;
    SEXP out = PROTECT(zu_alloc(ZU_INT64, n));
    const unsigned char *data = (const unsigned char *)a->buffers[1];
    size_t width = (size_t)(w < 0 ? -w : w);
    for (R_xlen_t i = 0; i < n; i++) {
        int64_t j = a->offset + (int64_t)i, v = 0;
        if (!zu_valid(a, j)) { zu_set64(REAL(out), i, zu_na64(ZU_INT64)); continue; }
        const unsigned char *p = data + width * (size_t)j;
        switch (w) {
        case -1: { int8_t x; memcpy(&x, p, 1); v = x; break; }
        case 1: { uint8_t x; memcpy(&x, p, 1); v = x; break; }
        case -2: { int16_t x; memcpy(&x, p, 2); v = x; break; }
        case 2: { uint16_t x; memcpy(&x, p, 2); v = x; break; }
        case -4: { int32_t x; memcpy(&x, p, 4); v = x; break; }
        default: { uint32_t x; memcpy(&x, p, 4); v = x; break; }
        }
        zu_set64(REAL(out), i, (uint64_t)v);
    }
    SEXP res = PROTECT(Rf_allocVector(VECSXP, 3));
    SET_VECTOR_ELT(res, 0, out);
    SET_VECTOR_ELT(res, 1, Rf_ScalarReal(0));
    SET_VECTOR_ELT(res, 2, Rf_ScalarInteger(ZU_INT64));
    UNPROTECT(2);
    return res;
}


/* ---- export ------------------------------------------------------------- */

/* Release callbacks run, arrays and schemas counted apart (#201), for the
   tests. Atomic: a consumer may call release from any thread. */
static atomic_long zu_arrow_releases = 0;          /* arrays */
static atomic_long zu_arrow_schema_releases = 0;

typedef struct {
    const void *buffers[2];
} zu_array_private;

static void zu_release_array(struct ArrowArray *a)
{
    if (a == NULL || a->release == NULL) return;
    zu_array_private *p = (zu_array_private *)a->private_data;
    if (p) {
        free((void *)p->buffers[0]);
        free((void *)p->buffers[1]);
        free(p);
    }
    a->private_data = NULL;
    a->release = NULL;
    atomic_fetch_add(&zu_arrow_releases, 1);
}

static void zu_release_schema(struct ArrowSchema *s)
{
    if (s == NULL || s->release == NULL) return;
    free(s->private_data);   /* the metadata, or NULL */
    s->private_data = NULL;
    s->metadata = NULL;
    s->release = NULL;
    atomic_fetch_add(&zu_arrow_schema_releases, 1);
}

static void zu_finalize_array(SEXP xp)
{
    struct ArrowArray *a = (struct ArrowArray *)R_ExternalPtrAddr(xp);
    if (a == NULL) return;
    if (a->release) a->release(a);
    free(a);
    R_ClearExternalPtr(xp);
}

static void zu_finalize_schema(SEXP xp)
{
    struct ArrowSchema *s = (struct ArrowSchema *)R_ExternalPtrAddr(xp);
    if (s == NULL) return;
    if (s->release) s->release(s);
    free(s);
    R_ClearExternalPtr(xp);
}

/* An external pointer owning a zeroed struct of `size` bytes, with `tag`. */
static SEXP zu_owned_xptr(size_t size, R_CFinalizer_t fin, SEXP tag)
{
    SEXP t = PROTECT(tag);
    SEXP xp = PROTECT(R_MakeExternalPtr(NULL, t, R_NilValue));
    R_RegisterCFinalizerEx(xp, fin, TRUE);
    void *p = calloc(1, size);
    /* Unreachable in the R suite, which has no allocation hook: the
       alloc-failure workflow (tools/alloc-exercise.R) reaches it (#65). */
    if (p == NULL) Rf_error("zuint: out of memory");
    R_SetExternalPtrAddr(xp, p);
    UNPROTECT(2);
    return xp;
}

/* Arrow binary metadata for the arrow.opaque extension. */
static char *zu_opaque_metadata(const char *type_name)
{
    char json[64];
    const char *k1 = "ARROW:extension:name", *v1 = "arrow.opaque", *k2 = "ARROW:extension:metadata";
    int jlen = snprintf(json, sizeof json, "{\"type_name\":\"%s\",\"vendor_name\":\"DuckDB\"}", type_name);
    int32_t parts[5] = {2, (int32_t)strlen(k1), (int32_t)strlen(v1), (int32_t)strlen(k2), (int32_t)jlen};
    size_t size = 4 + 4 + parts[1] + 4 + parts[2] + 4 + parts[3] + 4 + parts[4];
    char *md = malloc(size), *p = md;
    if (md == NULL) return NULL;
    memcpy(p, &parts[0], 4); p += 4;
    memcpy(p, &parts[1], 4); p += 4; memcpy(p, k1, parts[1]); p += parts[1];
    memcpy(p, &parts[2], 4); p += 4; memcpy(p, v1, parts[2]); p += parts[2];
    memcpy(p, &parts[3], 4); p += 4; memcpy(p, k2, parts[3]); p += parts[3];
    memcpy(p, &parts[4], 4); p += 4; memcpy(p, json, parts[4]);
    return md;
}

/* An array handle holding x exported, its schema in the tag. */
SEXP zu_to_arrow_c(SEXP x, SEXP type_)
{
    zu_type t = zu_type_arg(type_);
    zu_check_payload(x, t);
    R_xlen_t n = XLENGTH(x), nulls = 0;
    size_t width = zu_type_is_128(t) ? 16 : 8;

    for (R_xlen_t i = 0; i < n; i++) nulls += zu_is_na(x, t, i);

    SEXP sxp = PROTECT(zu_owned_xptr(sizeof(struct ArrowSchema), zu_finalize_schema, R_NilValue));
    Rf_setAttrib(sxp, R_ClassSymbol, Rf_mkString("nanoarrow_schema"));
    SEXP axp = PROTECT(zu_owned_xptr(sizeof(struct ArrowArray), zu_finalize_array, sxp));
    Rf_setAttrib(axp, R_ClassSymbol, Rf_mkString("nanoarrow_array"));

    struct ArrowSchema *s = (struct ArrowSchema *)R_ExternalPtrAddr(sxp);
    char *md = NULL;
    if (zu_type_is_128(t)) {
        md = zu_opaque_metadata(t == ZU_INT128 ? "hugeint" : "uhugeint");
        /* out of memory: reached by the alloc-failure sweep only (#65) */
        if (md == NULL) Rf_error("zuint: out of memory");
    }
    s->format = t == ZU_INT64 ? "l" : t == ZU_UINT64 ? "L" : "w:16";
    s->name = "";
    s->metadata = md;
    s->flags = ZU_ARROW_FLAG_NULLABLE;
    s->private_data = md;
    s->release = zu_release_schema;

    struct ArrowArray *a = (struct ArrowArray *)R_ExternalPtrAddr(axp);
    zu_array_private *p = calloc(1, sizeof *p);
    unsigned char *data = malloc(n > 0 ? (size_t)n * width : 1);
    unsigned char *validity = nulls > 0 ? calloc(((size_t)n + 7) / 8, 1) : NULL;
    /* out of memory: reached by the alloc-failure sweep only (#65) */
    if (p == NULL || data == NULL || (nulls > 0 && validity == NULL)) {
        free(p); free(data); free(validity);
        Rf_error("zuint: out of memory");
    }
    for (R_xlen_t i = 0; i < n; i++) {
        bool na = zu_is_na(x, t, i);
        if (!na && validity) validity[i >> 3] |= (unsigned char)(1u << (i & 7));
        if (zu_type_is_128(t)) {
            zu_write16(data + 16 * i, na ? zuf_u128_make(0, 0) : zu_get128(COMPLEX(x), i));
        } else {
            uint64_t v = na ? 0 : zu_get64(REAL(x), i);
            memcpy(data + 8 * i, &v, 8);
        }
    }
    p->buffers[0] = validity;
    p->buffers[1] = data;
    a->length = (int64_t)n;
    a->null_count = (int64_t)nulls;
    a->offset = 0;
    a->n_buffers = 2;
    a->n_children = 0;
    a->buffers = p->buffers;
    a->private_data = p;
    a->release = zu_release_array;

    UNPROTECT(2);
    return axp;
}

/* The schema an exported array handle carries in its tag. */
SEXP zu_arrow_schema_c(SEXP array)
{
    if (TYPEOF(array) != EXTPTRSXP) Rf_error("zuint: `array` must be an external pointer");
    return R_ExternalPtrTag(array);
}

/* For the tests: make an exported array malformed, one field at a time,
   so the import's guards can be reached; nanoarrow refuses to build such
   arrays. 1: negative length; 2: negative offset; 3: three buffers; 4: no
   data buffer; 5: the schema in its tag released; 6 and 7: an offset whose
   last index, or its byte position, overflows int64_t; 8: a length one past
   the byte bound, INT64_MAX / 16 + 1, at offset 0 (#199); 9 and 10: the
   schema made dictionary-encoded (the #27 case: int64 indices, format `l`)
   or given a child, through static structs its release never touches. The
   buffers the array owns are left where the release callback frees them:
   case 4 points `buffers` at a static pair instead. */
static const void *zu_no_buffers[2] = {NULL, NULL};
static struct ArrowSchema zu_dummy_schema = {"l", NULL, NULL, 0, 0, NULL, NULL, NULL, NULL};
static struct ArrowSchema *zu_dummy_children[1] = {&zu_dummy_schema};

SEXP zu_arrow_corrupt_c(SEXP xp, SEXP what)
{
    struct ArrowArray *a = (struct ArrowArray *)R_ExternalPtrAddr(xp);
    if (a == NULL || a->release != zu_release_array) Rf_error("zuint: not an array zuint exported");
    switch (Rf_asInteger(what)) {
    case 1: a->length = -1; break;
    case 2: a->offset = -1; break;
    case 3: a->n_buffers = 3; break;
    case 4: a->buffers = zu_no_buffers; break;
    case 6: a->offset = INT64_MAX - 1; break;
    case 7: a->offset = INT64_MAX / 16; break;
    case 8: a->offset = 0; a->length = INT64_MAX / 16 + 1; break;
    case 9:
    case 10: {
        SEXP tag = R_ExternalPtrTag(xp);
        struct ArrowSchema *s = TYPEOF(tag) == EXTPTRSXP ? (struct ArrowSchema *)R_ExternalPtrAddr(tag) : NULL;
        if (s == NULL || s->release != zu_release_schema) Rf_error("zuint: not a schema zuint exported");
        if (Rf_asInteger(what) == 9) s->dictionary = &zu_dummy_schema;
        else { s->n_children = 1; s->children = zu_dummy_children; }
        break;
    }
    case 5: {
        SEXP tag = R_ExternalPtrTag(xp);
        struct ArrowSchema *s = TYPEOF(tag) == EXTPTRSXP ? (struct ArrowSchema *)R_ExternalPtrAddr(tag) : NULL;
        if (s && s->release) s->release(s);
        break;
    }
    default: Rf_error("zuint: unknown corruption");
    }
    return R_NilValue;
}

/* For the tests: replace the metadata of the schema an exported array
   carries with a copy of `raw` (Arrow's binary metadata), so the import
   can be given any extension metadata, which nanoarrow would otherwise
   have to build. The schema's release callback frees the copy. */
SEXP zu_arrow_metadata_c(SEXP xp, SEXP raw)
{
    struct ArrowArray *a = (struct ArrowArray *)R_ExternalPtrAddr(xp);
    if (a == NULL || a->release != zu_release_array) Rf_error("zuint: not an array zuint exported");
    if (TYPEOF(raw) != RAWSXP) Rf_error("zuint: `raw` must be a raw vector");
    SEXP tag = R_ExternalPtrTag(xp);
    struct ArrowSchema *s = (struct ArrowSchema *)R_ExternalPtrAddr(tag);
    if (s == NULL || s->release != zu_release_schema) Rf_error("zuint: not a schema zuint exported");
    char *md = malloc(XLENGTH(raw) > 0 ? (size_t)XLENGTH(raw) : 1);
    if (md == NULL) Rf_error("zuint: out of memory");
    if (XLENGTH(raw) > 0) memcpy(md, RAW(raw), (size_t)XLENGTH(raw));
    free(s->private_data);
    s->private_data = md;
    s->metadata = md;
    return R_NilValue;
}

/* The release counts so far: c(arrays, schemas). */
SEXP zu_arrow_releases_c(void)
{
    SEXP out = PROTECT(Rf_allocVector(REALSXP, 2));
    REAL(out)[0] = (double)atomic_load(&zu_arrow_releases);
    REAL(out)[1] = (double)atomic_load(&zu_arrow_schema_releases);
    UNPROTECT(1);
    return out;
}

/* For the tests: what a consumer does that moves the array out of its
   handle (#201). It copies the struct into its own, marks the source
   released by setting `release` to NULL, and later calls the copy's
   release. Returns how many array releases that made. */
SEXP zu_arrow_move_c(SEXP xp)
{
    struct ArrowArray *a = (struct ArrowArray *)R_ExternalPtrAddr(xp);
    if (a == NULL || a->release != zu_release_array) Rf_error("zuint: not an array zuint exported");
    struct ArrowArray moved = *a;
    a->release = NULL;
    long before = atomic_load(&zu_arrow_releases);
    moved.release(&moved);
    return Rf_ScalarInteger((int)(atomic_load(&zu_arrow_releases) - before));
}

/* For the tests: has the ArrowArray behind an external pointer been
   released, and release it now (once; a second call does nothing). */
SEXP zu_arrow_released_c(SEXP xp)
{
    struct ArrowArray *a = (struct ArrowArray *)R_ExternalPtrAddr(xp);
    return Rf_ScalarLogical(a == NULL || a->release == NULL);
}

/* Returns how many release callbacks ran, counted around the call with
   nothing allocated in between, so no collection can add to it. */
SEXP zu_arrow_release_c(SEXP xp)
{
    struct ArrowArray *a = (struct ArrowArray *)R_ExternalPtrAddr(xp);
    long before = atomic_load(&zu_arrow_releases);
    if (a && a->release) a->release(a);
    return Rf_ScalarInteger((int)(atomic_load(&zu_arrow_releases) - before));
}

/* For the tests (#204): an int128 payload written with the byte order
   `little` (TRUE or FALSE, whatever the machine's), 16 bytes a value, and
   those bytes read back in the same order. Returns list(bytes, payload). */
SEXP zu_arrow_byteorder_c(SEXP x, SEXP little_)
{
    if (TYPEOF(x) != CPLXSXP) Rf_error("zuint: `x` must be an int128 payload");
    int little = Rf_asLogical(little_);
    if (little == NA_LOGICAL) Rf_error("zuint: `little` must be TRUE or FALSE");
    R_xlen_t n = XLENGTH(x);
    SEXP bytes = PROTECT(Rf_allocVector(RAWSXP, 16 * n));
    SEXP back = PROTECT(Rf_allocVector(CPLXSXP, n));
    for (R_xlen_t i = 0; i < n; i++) {
        zu_write16_order(RAW(bytes) + 16 * i, zu_get128(COMPLEX(x), i), little);
        zu_set128(COMPLEX(back), i, zu_read16_order(RAW(bytes) + 16 * i, little));
    }
    SEXP out = PROTECT(Rf_allocVector(VECSXP, 2));
    SET_VECTOR_ELT(out, 0, bytes);
    SET_VECTOR_ELT(out, 1, back);
    UNPROTECT(3);
    return out;
}
