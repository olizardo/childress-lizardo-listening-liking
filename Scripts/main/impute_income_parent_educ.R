#' @title Single-draw imputation of household income and parental education
#' @description One stochastic draw per gap from a proportional-odds model for
#'   each ordinal variable. Income (12 brackets) is predicted from education,
#'   age, gender, race, childhood arts exposure, the imputed parental education,
#'   urbanicity and weekly music hours; parental education (7 tiers) is
#'   predicted from education, age, gender, race, childhood arts exposure, the
#'   parents' arts items, urbanicity and weekly music hours. Predictors with
#'   residual gaps are set at their sample median for the prediction step only.
#'   A single draw keeps the analysis sample whole but ignores imputation
#'   uncertainty, so the resulting fits are a sensitivity check against the
#'   complete-case fits, not a replacement.
#'   Called by Scripts/main/prep_model_input.R when PA_IMPUTE_ONCE=1.
#'   Output: cache/imputed_covariates.csv (one row per imputed respondent)

impute_income_parent_educ <- function(ccc, seed = 20261120) {
  set.seed(seed)

  d <- data.frame(
    responseid   = ccc$responseid,
    educ2        = as.numeric(ccc$educ2),
    agecat       = as.numeric(ccc$agecat),
    female       = as.numeric(ccc$female),
    race5        = factor(as.integer(ccc$race5)),
    child_arts   = as.numeric(ccc$child_arts),
    urban_rural  = as.numeric(ccc$urban_rural),
    hours_music  = as.numeric(ccc$hours_music),
    mom_arts     = as.numeric(ccc$mom_arts),
    dad_arts     = as.numeric(ccc$dad_arts),
    parent_educ  = as.numeric(pmax(ccc$mom_educ, ccc$dad_educ, na.rm = TRUE)),
    income       = as.numeric(ccc$income)
  )

  # draw one level per row from a fitted ordinal model
  draw_ordinal <- function(fit, nd, levels) {
    pr <- predict(fit, newdata = nd, type = "probs")
    pr <- if (is.matrix(pr)) pr else matrix(pr, nrow = nrow(nd), byrow = TRUE)
    pr <- pr[, as.character(levels), drop = FALSE]
    cum <- t(apply(pr, 1, cumsum))
    u <- runif(nrow(pr))
    as.numeric(levels)[max.col(cum >= u, ties.method = "first")]
  }

  fill_median <- function(x) {
    m <- median(x, na.rm = TRUE)
    x[is.na(x)] <- m
    x
  }

  # --- parental education ------------------------------------------------------
  pe_preds <- c("educ2", "agecat", "female", "race5", "child_arts",
                "urban_rural", "mom_arts", "dad_arts", "hours_music")
  pe <- d[, c("parent_educ", pe_preds)]
  pe_fit_rows <- stats::complete.cases(pe)
  pe$mom_arts <- fill_median(pe$mom_arts)
  pe$dad_arts <- fill_median(pe$dad_arts)
  pe$hours_music <- fill_median(pe$hours_music)
  pe$female[is.na(pe$female)] <- round(mean(pe$female, na.rm = TRUE))
  pe_levels <- sort(unique(d$parent_educ[!is.na(d$parent_educ)]))

  pe_fit <- MASS::polr(factor(parent_educ) ~ ., data = pe[pe_fit_rows, ],
                       Hess = TRUE)
  pe_missing <- is.na(d$parent_educ)
  pe_hat <- d$parent_educ
  if (any(pe_missing)) {
    pe_hat[pe_missing] <- draw_ordinal(pe_fit, pe[pe_missing, pe_preds, drop = FALSE],
                                       pe_levels)
  }

  # --- income -----------------------------------------------------------------
  inc_preds <- c("educ2", "agecat", "female", "race5", "child_arts",
                 "urban_rural", "hours_music")
  d_inc <- d[, inc_preds]
  d_inc$parent_educ <- pe_hat
  d_inc$hours_music <- fill_median(d_inc$hours_music)
  d_inc$female[is.na(d_inc$female)] <- round(mean(d_inc$female, na.rm = TRUE))
  inc_fit_rows <- stats::complete.cases(d_inc)
  inc_levels <- sort(unique(d$income[!is.na(d$income)]))

  inc_fit <- MASS::polr(factor(income) ~ educ2 + agecat + female + race5 +
                          child_arts + parent_educ + urban_rural + hours_music,
                        data = cbind(d_inc, income = d$income)[inc_fit_rows, ],
                        Hess = TRUE)
  inc_missing <- is.na(d$income)
  inc_hat <- d$income
  if (any(inc_missing)) {
    inc_hat[inc_missing] <- draw_ordinal(inc_fit, d_inc[inc_missing, , drop = FALSE],
                                         inc_levels)
  }

  out <- data.frame(
    responseid       = d$responseid,
    parent_educ_obs  = d$parent_educ,
    parent_educ_imp  = pe_hat,
    income_obs       = d$income,
    income_imp       = inc_hat
  )
  dir.create("cache", showWarnings = FALSE)
  write.csv(out[out$parent_educ_imp != out$parent_educ_obs |
                  is.na(out$parent_educ_obs) |
                  is.na(out$income_obs), ],
            "cache/imputed_covariates.csv", row.names = FALSE)

  cat("Imputation (one draw, seed", seed, "): parental education",
      sum(pe_missing), "gaps, income", sum(inc_missing), "gaps\n")
  cat("Fitted on", sum(pe_fit_rows), "and", sum(inc_fit_rows), "complete rows\n")
  out
}
