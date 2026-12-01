# zuint: Lossless 64-Bit and 128-Bit Integers and Fixed-Point Decimals

Wide integer vectors, signed and unsigned 64-bit and 128-bit, matching
the integer types of databases and columnar formats. The four types
share one 'C' core and one lossless promotion order, with exact
arithmetic, comparison, parsing and formatting, and explicit overflow
policies. The signed 64-bit type keeps the 'bit64' integer64 storage
layout. A fixed-point decimal type holds up to 38 digits at a fixed
scale in a 128-bit integer, with exact arithmetic and the result types
of 'DuckDB', and offers its operations to compiled code in other
packages through a 'C' interface. With 'zuarrow' installed, the types
read and write Arrow columns exactly.

## See also

Useful links:

- <https://pedrobtz.github.io/zuint/>

- <https://github.com/pedrobtz/zuint>

- Report bugs at <https://github.com/pedrobtz/zuint/issues>

## Author

**Maintainer**: Pedro Baltazar <pedrobtz@gmail.com> \[copyright holder\]

Authors:

- Pedro Baltazar <pedrobtz@gmail.com> \[copyright holder\]

Other contributors:

- The Apache Software Foundation (Arrow C Data Interface header in
  src/vendor/arrow/abi.h) \[copyright holder\]

- Stichting DuckDB Foundation (DuckDB's VARCHAR to DECIMAL state
  machine, ported in src/zu_fixed.c (dk\_\*)) \[copyright holder\]
