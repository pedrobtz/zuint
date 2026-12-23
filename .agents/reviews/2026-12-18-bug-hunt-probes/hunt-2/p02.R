.libPaths(c(Sys.getenv("ZLIB"), .libPaths()))
library(zuint); library(zuarrow)
ns <- asNamespace("zuarrow")
for (f in c("zar_apply_handler","zar_handler_for","zar_handler_for_prototype","zar_field_handler","zar_from_handler","zar_column_handlers","zar_convert_struct_field","arrow_to_r","arrow_array", "zar_convert")) { cat("\n#### ", f, "\n"); print(get(f, ns)) }
