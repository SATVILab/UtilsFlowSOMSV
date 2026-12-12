test_that("cluster names can permute and absent clusters stay missing", {
  expect_equal(.best_jaccard(c(1, 1, 2), c(2, 2, 1), 3), c(1, 1, NA_real_))
  expect_equal(.best_jaccard(c(1, 1, 2), c(1, 2, 2), 2), c(.5, .5))
  expect_error(.best_jaccard(1, NA, 1), "Invalid")
})

test_that("invalid inputs fail before fitting", {
  expect_error(calc_cluster_stability(boot = 0, n_cluster = 2), "positive")
  expect_error(calc_cluster_stability(boot = 1, n_cluster = 1.5), "positive")
  expect_error(calc_cluster_stability(boot = 1, n_cluster = 2, seed = NA), "seed")
})
