# Helper functions shared by the numbered scripts. Load with:
# source(here::here("R", "00_functions.R"))

# One format for barcodes: digits only, leading zeros removed, then padded with
# zeros to 13 digits (EAN-13). The same product can be written "80861263",
# "080861263" or "0000080861263" depending on the source.
# Use it on BOTH sides of a join, otherwise matches are lost.
normalise_barcode <- function(x) {
  x <- gsub("[^0-9]", "", as.character(x))
  x <- sub("^0+", "", x)
  x[!is.na(x) & x == ""] <- NA_character_
  short <- !is.na(x) & nchar(x) < 13
  x[short] <- paste0(strrep("0", 13 - nchar(x[short])), x[short])
  x
}

# The same rule written in SQL, for files too large to load in R (DuckDB)
barcode_sql <- function(column) {
  digits <- sprintf(
    "NULLIF(LTRIM(REGEXP_REPLACE(CAST(%s AS VARCHAR), '[^0-9]', '', 'g'), '0'), '')",
    column
  )
  sprintf("CASE WHEN LENGTH(%1$s) < 13 THEN LPAD(%1$s, 13, '0') ELSE %1$s END", digits)
}
