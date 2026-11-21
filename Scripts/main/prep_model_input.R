# ==============================================================================
# prep_model_input.R
#
# Shared data preparation for all corrected model fits. Single source of truth
# for the person-genre long dataset, replacing the copy-pasted construction
# blocks in the run_brms_*.R scripts.
#
# Corrections relative to the old inline blocks (2026-11-11 audit):
#   * genre_final1-10 and stream_source are taken from
#     dta/genresobjects_processed.dta (rebuild by Scripts/main/prep_artist_genre.R),
#     NOT from analysis_time_CCC.dta, whose genre_final values are corrupt
#     (cross-respondent shuffling; see AGENTS.md).
#   * Listening is coded NA-safe: listen_g = 1 iff the genre appears among the
#     respondent's filled slots (rowSums with na.rm). Respondents with no
#     filled slots at all (n = 25) have NA listen indicators for every genre
#     and drop out; respondents with 1-9 filled slots now contribute their
#     Neither and LikeOnly rows, which the old NA-propagating code dropped
#     (outcome-dependent selection).
#   * race5 is rebuilt from the raw multi-select raceraw in
#     dta/genresobjects.dta (added 2026-11-20). The precomputed race5 is NA for
#     every respondent who ticked more than one category (n = 116), so the
#     complete-case filter silently dropped all multiracial and White-Hispanic
#     respondents. Recode rule: keep race5 where it is set; where it is missing
#     and the respondent ticked Hispanic (code 5), assign Hispanic; remaining
#     multiple selections go to Other/Mixed. That adds 98 respondents (1,450 ->
#     1,548). Every fit and every cached quantity that reads this file predates
#     the change and has to be rebuilt.
#
# Output: dta/analysis_model_input.dta (long person-genre format).
# ==============================================================================

library(haven)
library(dplyr)
library(tidyr)

ccc <- read_dta("dta/analysis_time_CCC.dta")
go <- read_dta("dta/genresobjects_processed.dta")

stopifnot(!anyDuplicated(ccc$responseid), !anyDuplicated(go$responseid))

# --- splice in the rebuilt listening data -------------------------------------
gf_cols <- paste0("genre_final", 1:10)
idx <- match(ccc$responseid, go$responseid)
stopifnot(sum(is.na(idx)) == 0)
ccc[gf_cols] <- go[idx, gf_cols]
ccc$stream_source <- go$stream_source[idx]

ccc$id <- seq_len(nrow(ccc))

# --- rebuild race5 from the raw multi-select item -----------------------------
# The precomputed race5 is NA whenever more than one category was ticked (n =
# 116), which dropped every multiracial and White-Hispanic respondent at the
# complete-case filter. Hispanic takes precedence, remaining multiple
# selections become Other/Mixed. See the header note.
raw <- read_dta("dta/genresobjects.dta")
raw_idx <- match(ccc$responseid, raw$responseid)
stopifnot(sum(is.na(raw_idx)) == 0)
ccc$raceraw <- raw$raceraw[raw_idx]
ticked_hisp <- vapply(strsplit(as.character(ccc$raceraw), ","),
                      function(z) "5" %in% trimws(z), logical(1))

ccc$race5 <- as.integer(round(as.numeric(ccc$race5)))
multi <- is.na(ccc$race5)
ccc$race5[multi] <- ifelse(ticked_hisp[multi], 3L, 5L)

cat("race5 rebuilt: recoded", sum(multi), "multi-category respondents (",
    sum(multi & ticked_hisp), "to Hispanic,", sum(multi & !ticked_hisp),
    "to Other/Mixed)\n")
print(table(ccc$race5))

# --- optional single-draw imputation of income and parental education ---------
# PA_IMPUTE_ONCE=1 writes the sensitivity input (dta/analysis_model_input_imputed.dta)
# instead of the complete-case file. The imputation is one stochastic draw per
# gap, so standard errors ignore imputation uncertainty; see
# Scripts/main/impute_income_parent_educ.R.
IMPUTE <- identical(Sys.getenv("PA_IMPUTE_ONCE"), "1")
ccc$income_use <- ccc$income
parent_educ_fill <- rep(NA_real_, nrow(ccc))
if (IMPUTE) {
  source("Scripts/main/impute_income_parent_educ.R")
  imp <- impute_income_parent_educ(ccc)
  stopifnot(identical(as.character(imp$responseid), as.character(ccc$responseid)))
  ccc$income_use <- dplyr::coalesce(ccc$income, imp$income_imp)
  parent_educ_fill <- imp$parent_educ_imp
}

# --- liking / listening indicators --------------------------------------------
genre_mapping <- list(
  g1=21, g2=22, g3=24, g4=39, g5=26, g6=36, g7=37, g8=23, g9=31, g10=27,
  g11=28, g12=40, g13=29, g14=30, g15=25, g16=32, g17=38, g18=33, g19=34, g20=35
)

for (g in 1:20) {
  like_col <- paste0("like_music_genres_", genre_mapping[[paste0("g", g)]])
  ccc[[paste0("like_g", g)]] <-
    ifelse(!is.na(ccc[[like_col]]) & ccc[[like_col]] >= 5 & ccc[[like_col]] <= 7, 1L,
           ifelse(is.na(ccc[[like_col]]), NA_integer_, 0L))

  G <- as.data.frame(lapply(ccc[gf_cols], function(x) as.numeric(as.character(x))))
  ccc[[paste0("listen_g", g)]] <-
    ifelse(rowSums(!is.na(G)) > 0,
           as.integer(rowSums(G == g, na.rm = TRUE) > 0),
           NA_integer_)
}

# --- long format ---------------------------------------------------------------
df_long <- ccc %>%
  mutate(
    parent_educ = dplyr::coalesce(pmax(mom_educ, dad_educ, na.rm = TRUE), parent_educ_fill),
    platform = case_when(
      grepl("spotify", stream_source, ignore.case = TRUE) ~ "Spotify",
      grepl("itunes", stream_source, ignore.case = TRUE) ~ "iTunes",
      grepl("winamp", stream_source, ignore.case = TRUE) ~ "Winamp",
      grepl("rotation", stream_source, ignore.case = TRUE) &
        !grepl("itunes|spotify|winamp", stream_source, ignore.case = TRUE) ~ "Free Recall",
      stream_source == "" ~ "Free Recall",
      TRUE ~ "Other"
    )
  ) %>%
  select(id, responseid, educ2, parent_educ, child_arts, agecat, female,
         income = income_use,
         race5, platform, starts_with("like_g"), starts_with("listen_g")) %>%
  pivot_longer(
    cols = matches("^(like|listen)_g\\d+"),
    names_to = c(".value", "genre_id"),
    names_pattern = "^([a-z]+)_g(\\d+)$"
  ) %>%
  mutate(
    id = as.factor(id),
    genre_id = as.factor(genre_id),
    race5 = as.factor(race5),
    platform = factor(platform, levels = c("Free Recall", "Spotify", "iTunes", "Winamp", "Other")),
    engagement_state = case_when(
      like == 0 & listen == 0 ~ "Neither",
      like == 0 & listen == 1 ~ "ListenOnly",
      like == 1 & listen == 0 ~ "LikeOnly",
      like == 1 & listen == 1 ~ "Both"
    ),
    engagement_state = factor(engagement_state, levels = c("Neither", "ListenOnly", "LikeOnly", "Both"))
  ) %>%
  filter(
    !is.na(engagement_state),
    !is.na(educ2),
    !is.na(parent_educ),
    !is.na(child_arts),
    !is.na(agecat),
    !is.na(female),
    !is.na(income),
    !is.na(race5),
    !is.na(platform)
  )

out_path <- if (IMPUTE) "dta/analysis_model_input_imputed.dta" else
  "dta/analysis_model_input.dta"
write_dta(df_long, out_path)

cat("Model input written to", out_path, "\n")
cat("Rows:", nrow(df_long), "| Respondents:", n_distinct(df_long$id), "\n\n")
cat("Engagement-state shares:\n")
print(prop.table(table(df_long$engagement_state)))
cat("\nPlatform:\n")
print(table(df_long$platform[!duplicated(df_long$id)]))
