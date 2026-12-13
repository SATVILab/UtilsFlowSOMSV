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

test_that("draws retain their cell identity when scoring", {
  expect_equal(.bootstrap_jaccard(c(1,1,2,2), c(1,1,2,3), c(1,1,2,1), 2), c(.5,.5))
  expect_equal(.bootstrap_jaccard(c(1,2,1), c(2,2,2), c(1,1,1), 2), c(NA_real_,1))
})

test_that("seeded FlowSOM refits reproduce on a small grid", {
  skip_if_not_installed("FlowSOM")
  set.seed(3)
  x <- cbind(A = rnorm(300), B = rnorm(300))
  fit <- FlowSOM::FlowSOM(x, colsToUse = colnames(x), xdim = 4, ydim = 4,
                          rlen = 3, nClus = 3, scale = FALSE, seed = 3)
  run <- function() calc_cluster_stability(x, fit, FALSE, 5, 3, colnames(x), 3)
  before <- .Random.seed
  result <- run()
  expect_identical(.Random.seed, before)
  expect_identical(result, run())
  expect_equal(lengths(result$stability_sample), c(3L, 3L, 3L))
  expect_true(all(result$stability_mean >= 0 & result$stability_mean <= 1))
  # Coarsen a three-way reference to exercise the two-way bootstrap.
  fit$metaclustering <- pmin(as.integer(fit$metaclustering), 2L)
  two <- calc_cluster_stability(x, fit, FALSE, 7, 2, colnames(x), 2)
  expect_true(all(is.finite(two$stability_mean)))
  expect_error(calc_cluster_stability(x[300:1, ], fit, FALSE, 5, 3, colnames(x), 3),
               "original cell order")
})

test_that("invalid node indices cannot silently drop or reassign cells", {
  for (i in c(-1, 0, 1.5, 3, NA_real_)) {
    fit <- list(map = list(mapping = matrix(i)), metaclustering = 1:2)
    expect_error(calc_cluster_stability(NULL, fit, FALSE, 1, 1, "A", 2), "node indices")
  }
})
