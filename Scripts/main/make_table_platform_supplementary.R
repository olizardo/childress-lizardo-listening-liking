#' @title Supplementary table: respondents by music-source block
#' @description How the 1,450 respondents in the analysis sample reported their
#'   playlists. `stream_source` in dta/genresobjects_processed.dta records which
#'   survey block was filled in, not a self-report, so the raw source is a
#'   nine-way breakdown; the models use the five-way platform factor that
#'   prep_model_input.R derives from it. Manual entry is the general rotation
#'   block (rotation1_*), the only block that asks respondents to type artists
#'   without a platform library in hand.
#'   Output: cache/table_platform_supplementary_{raw,collapsed}.csv,
#'   Tabs/table_platform_supplementary.md

library(haven)
library(dplyr)

go <- read_dta("dta/genresobjects_processed.dta")
d  <- read_dta("dta/analysis_model_input_imputed.dta") |> haven::zap_labels()

ids <- unique(d$responseid)
stopifnot(!anyDuplicated(go$responseid))

src <- go |>
  select(responseid, stream_source) |>
  mutate(in_sample = responseid %in% ids)

raw_labels <- setNames(
  c("Free recall (named from memory, no library shown)",
    "iTunes library (sorted by plays)",
    "iTunes current rotation",
    "Winamp/MediaMonkey library (sorted by plays)",
    "Winamp/MediaMonkey current rotation",
    "Spotify current rotation",
    "Spotify on computer",
    "Spotify on phone or tablet",
    "No source recorded"),
  c("rotation", "itunes", "itunes_rotation", "winamp", "winamp_rotation",
    "spotify_rotation", "spotify_comp", "spotify_phone", "")
)

raw <- src |>
  filter(in_sample) |>
  count(stream_source) |>
  mutate(Label = unname(raw_labels[match(stream_source, names(raw_labels))]),
         Pct = 100 * n / sum(n)) |>
  arrange(desc(n)) |>
  select(stream_source, Label, N = n, Pct)

collapse <- function(s) {
  case_when(
    grepl("spotify", s) ~ "Spotify",
    grepl("itunes", s)  ~ "iTunes",
    grepl("winamp", s)  ~ "Winamp",
    grepl("rotation", s) ~ "Free Recall",
    s == ""             ~ "Free Recall",
    TRUE                ~ "Other"
  )
}

coll <- src |>
  filter(in_sample) |>
  mutate(Platform = factor(collapse(stream_source),
                           levels = c("Free Recall", "Spotify", "iTunes", "Winamp", "Other"))) |>
  count(Platform, .drop = FALSE) |>
  mutate(Pct = 100 * n / sum(n))

# cross-check against the fitted factor
stopifnot(identical(
  as.integer(coll$n[1:4]),
  as.integer(table(d |> distinct(id, .keep_all = TRUE) |> pull(platform)))
))
# Free Recall = rotation + blank in the raw breakdown
stopifnot(sum(raw$N[raw$stream_source %in% c("rotation", "")]) == coll$n[coll$Platform == "Free Recall"])

# ---------------------------------------------------------------------------
# Panel C: how the genre code for each filled slot was recorded
# ---------------------------------------------------------------------------
idx_in <- go$responseid %in% ids
gmat <- as.matrix(go[idx_in, paste0("genre_method", 1:10)])
fmat <- as.matrix(go[idx_in, paste0("genre_final", 1:10)])
amat <- as.matrix(go[idx_in, paste0("artist", 1:10)])

m <- as.character(gmat)
coded <- !is.na(fmat)
artist_given <- trimws(amat) != ""

kind <- case_when(
  grepl("^(rotation|itunes_rotation|spotify_rotation|spotify_comp|spotify_phone)_numeric$", m) ~
    "Respondent's own genre selection (dropdown code)",
  m == "text_map" ~ "Genre typed as a word or phrase, mapped to the 20 genres",
  m == "text_numeric" ~ "Genre typed as a number",
  m == "artist_map" ~ "Genre inferred from the artist name via the crosswalk",
  TRUE ~ "Coded but not tagged"
)

rec <- tibble(Kind = kind[coded]) |>
  count(Kind) |>
  mutate(Pct = 100 * n / sum(n)) |>
  arrange(desc(n)) |>
  relocate(Kind, N = n, Pct)

write.csv(rec, "cache/table_platform_supplementary_genre_source.csv", row.names = FALSE)
n_slots <- length(m)
n_artist <- sum(artist_given)
pct_artist <- 100 * mean(artist_given)

write.csv(raw,  "cache/table_platform_supplementary_raw.csv", row.names = FALSE)
write.csv(coll, "cache/table_platform_supplementary_collapsed.csv", row.names = FALSE)

fmt <- function(x, k = 1) formatC(x, format = "f", digits = k)
pct <- function(x) paste0(fmt(x), " |")

md <- c(
  "**Supplementary Table. Respondents by Music Source**",
  "",
  sprintf("Panel A. How artists were supplied (N = %s respondents in the analysis sample).",
          trimws(format(nrow(src[src$in_sample, ]), big.mark = ","))),
  "",
  "| Source block | N | % |",
  "|:---|---:|---:|",
  sprintf("| %s | %s | %s", raw$Label, trimws(format(raw$N, big.mark = ",")), pct(raw$Pct)),
  "",
  "Panel B. Platform categories used in the models.",
  "",
  "| Platform | N | % |",
  "|:---|---:|---:|",
  sprintf("| %s | %s | %s", coll$Platform, trimws(format(coll$n, big.mark = ",")), pct(coll$Pct)),
  "",
  sprintf("Panel C. How the genre code was recorded, %s filled slots in the analysis sample.",
          trimws(format(sum(coded), big.mark = ","))),
  "",
  "| Basis for the genre code | N | % of coded slots |",
  "|:---|---:|---:|",
  sprintf("| %s | %s | %s", rec$Kind, trimws(format(rec$N, big.mark = ",")), pct(rec$Pct)),
  "",
  sprintf(paste("Notes. We did not ask respondents which app or device they used.",
                "Panel A instead records how each respondent supplied artists, which we",
                "know from the part of the survey they completed. Free recall is the",
                "general rotation block, where respondents name up to ten artists from",
                "memory with no music library on screen and then pick or type a genre for",
                "each one. Rows that name an app are respondents who copied artists",
                "from a list that app showed on screen. Panel B groups these sources",
                "into the four",
                "categories used in the models, with Free Recall as the omitted group. It",
                "combines free recall with the %s respondents who gave artists but",
                "recorded no source. Of the %s respondents who completed the playlist",
                "section, %s are excluded from the analysis sample because they gave no",
                "usable artists or are missing a variable that the imputation does not",
                "fill. In Panel C, respondents typed an artist name in %s of the %s slots",
                "(%.1f%%), but they also gave a genre for almost all of these, so the",
                "artist lookup table decided the genre in only %s of the %s coded slots."),
          trimws(format(sum(raw$N[raw$stream_source == ""]), big.mark = ",")),
          trimws(format(nrow(go), big.mark = ",")),
          trimws(format(nrow(go) - nrow(src[src$in_sample, ]), big.mark = ",")),
          trimws(format(n_artist, big.mark = ",")),
          trimws(format(n_slots, big.mark = ",")),
          pct_artist,
          trimws(format(rec$N[rec$Kind == "Genre inferred from the artist name via the crosswalk"], big.mark = ",")),
          trimws(format(sum(coded), big.mark = ",")))
)

writeLines(md, "cache/table_platform_supplementary.md")
file.copy("cache/table_platform_supplementary.md", "Tabs/table_platform_supplementary.md",
          overwrite = TRUE)
cat(paste(md, collapse = "\n"), "\n")
