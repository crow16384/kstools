# Get SAS variable formats from a data frame

Returns the `"format.sas"` attribute of each column as a named character
vector. Columns without a `"format.sas"` attribute are reported as the
empty string.

## Usage

``` r
ks_xpt_formats(data)
```

## Arguments

- data:

  A data frame or tibble.

## Value

Named character vector of SAS format strings (one entry per column).

## See also

[`ks_set_formats()`](https://crow16384.github.io/kstools/reference/ks_set_formats.md),
[`ks_xpt_labels()`](https://crow16384.github.io/kstools/reference/ks_xpt_labels.md),
[`ks_read_xpt()`](https://crow16384.github.io/kstools/reference/ks_read_xpt.md),
[`ks_write_xpt()`](https://crow16384.github.io/kstools/reference/ks_write_xpt.md)
