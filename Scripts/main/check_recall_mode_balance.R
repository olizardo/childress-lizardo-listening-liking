#' @title Balance Check: Free Recall vs. Assisted Recall Respondents
#' @description Describes how the two recall modes differ on the respondent-level
#'   inputs and on the engagement-state shares, as a pre-check for a
#'   mode-as-effect-modifier robustness fit. Free Recall = the free-recall block
#'   plus respondents with no recorded stream source; Assisted = iTunes,
#'   Spotify and Winamp pooled. Descriptive only: mode tracks which survey block
#'   a respondent completed, so any difference is confounded with selection.
#'   Output: cache/balance_recall_mode.csv and Tabs/table_balance_recall_mode.csv.

library(haven)
library(dplyr)
library(tidyr)

d <- read_dta("dta/analysis_model_input_imputed.dta") |>
  mutate(
    platform = factor(as.integer(platform), levels = 1:5,
                      labels = c("Free Recall", "Spotify", "iTunes", "Winamp", "Other")),
    race5 = factor(as.integer(race5), levels = 1:5,
                   labels = c("White", "Black", "Hispanic", "Asian", "Other/Mixed")),
    engagement_state = factor(as.integer(engagement_state), levels = 1:4,
                              labels = c("Neither", "ListenOnly", "LikeOnly", "Both")),
    mode = ifelse(platform == "Free Recall", "Free Recall", "Assisted")
  )

resp <- d |> distinct(id, .keep_all = TRUE)
stopifnot(!anyNA(resp$mode))
cat("Respondents by mode:\n"); print(table(resp$mode))

# --- respondent-level inputs ---------------------------------------------------
smd <- function(x, g) {
  a <- x[g == "Free Recall"]; b <- x[g == "Assisted"]
  (mean(a) - mean(b)) / sqrt((var(a) + var(b)) / 2)
}
vars <- c("child_arts", "educ2", "parent_educ", "income", "agecat", "female")

cont <- resp |>
  summarise(across(all_of(vars), ~ smd(.x, mode))) |>
  pivot_longer(everything(), names_to = "variable") |>
  left_join(
    resp |> group_by(mode) |> summarise(across(all_of(vars), ~ round(mean(.x), 2))) |>
      pivot_longer(-mode, names_to = "variable") |> pivot_wider(names_from = mode, values_from = value),
    by = "variable"
  ) |>
  mutate(smd = round(value, 2), type = "mean") |>
  select(variable, `Free Recall`, Assisted, smd, type)

# --- categorical shares --------------------------------------------------------
share <- function(df, var, prefix) {
  df |> count(mode, .data[[var]]) |> group_by(mode) |>
    mutate(pct = round(100 * n / sum(n), 1)) |> ungroup() |>
    mutate(variable = paste0(prefix, .data[[var]])) |>
    select(variable, mode, pct) |> pivot_wider(names_from = mode, values_from = pct) |>
    mutate(smd = NA_real_, type = "pct") |>
    select(variable, `Free Recall`, Assisted, smd, type)
}

cat_vars <- bind_rows(
  share(resp, "race5", "race: "),
  share(resp, "child_arts", "child_arts: "),
  share(resp, "educ2", "educ2: "),
  share(resp, "agecat", "agecat: "),
  share(d, "engagement_state", "state: ")
)

out <- bind_rows(cont, cat_vars)
write.csv(out, "cache/balance_recall_mode.csv", row.names = FALSE)
write.csv(out, "Tabs/table_balance_recall_mode.csv", row.names = FALSE)

cat("\nNumeric inputs (group means) and categorical shares (percent), with\n")
cat("standardized mean differences; SMD above |0.25| is a substantial imbalance:\n")
print(as.data.frame(out), digits = 2)
cat("\nSaved to cache/balance_recall_mode.csv\n")

# --- imputation provenance -----------------------------------------------------
# The audit file holds only respondents with a covariate gap, so the denominator
# is each mode's full group size, not the number of matched rows.
imp <- read.csv("cache/imputed_covariates.csv")
prov <- resp |>
  select(id, mode, responseid) |>
  left_join(imp |> select(responseid) |> mutate(in_audit = TRUE), by = "responseid") |>
  group_by(mode) |>
  summarise(n = n(),
            pct_of_group = round(100 * mean(!is.na(in_audit)), 1),
            imputed = sum(!is.na(in_audit))) |>
  mutate(share_of_imputed = round(100 * imputed / sum(imputed), 1))
cat("\nImputed cases in the analysis sample by mode:\n")
print(as.data.frame(prov))
