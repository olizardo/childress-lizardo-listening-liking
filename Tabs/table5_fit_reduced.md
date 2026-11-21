**Table 5 (reduced): paired comparison of four specifications against the random-intercepts baseline (32,431 obs / 1,645 respondents)**

Improvements are paired expected log predictive density differences against the random-intercepts baseline, computed from each model's per-observation elpd_waic. The ratio column is a rough guide only.



|Model                                                                       |Crossed genre slopes                                                                                                                          |WAIC (SE)           | Improvement over Model 1| Standard error of improvement|Improvement in standard errors |
|:---------------------------------------------------------------------------|:---------------------------------------------------------------------------------------------------------------------------------------------|:-------------------|------------------------:|-----------------------------:|:------------------------------|
|1. Random Intercepts (Reference)                                            |None                                                                                                                                          |57,674.1<br>(267.5) |                      0.0|                           0.0|—                              |
|2. Arts Random Slopes, Overclaiming and Consistent Engagement               |Arts: Overclaiming & Consistent Engagement                                                                                                    |57,423.7<br>(268.4) |                    125.2|                          15.7|7.95                           |
|3. Arts and Education Random Slopes, Overclaiming and Consistent Engagement |Arts and education: Overclaiming & Consistent Engagement                                                                                      |57,135.1<br>(269.2) |                    269.5|                          22.9|11.74                          |
|4. Restricted Slopes with Matched Interactions                              |Arts and education: Overclaiming & Consistent Engagement, with matched interactions (arts x popularity, education x College Preference Ratio) |57,095.8<br>(268.8) |                    289.1|                          23.7|12.20                          |
