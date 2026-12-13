#' @title Calculate cluster stability for each cluster
#'
#' @param fs flowSet.
#' Assumed appropriately transformed and compensated (but not necessary scaled).
#' @param flowsom_orig output from FlowSOM::FlowSOM, as applied to original data.
#' @param scale logical. If \code{TRUE}, the variables are centred and scaled.
#' @param boot integer. Number of bootstrap samples to take.
#' @param seed integer. If not \code{NULL}, then the seed is set to this.
#' @param chnl character vector. Channels to use for clustering.
#' Same as \code{colsToUse} for \code{FlowSOM::FlowSOM}.
#' @param n_cluster integer. Number of clusters.
#' Same meaning as \code{nClus} for \code{FlowSOM::FlowSOM}.
#' @return A tibble with cluster, stability_mean and stability_sample. Missing clusters
#' have NA similarity and are excluded from the mean.
#'
#' @export
calc_cluster_stability <- function(fs,
                                   flowsom_orig,
                                   scale,
                                   seed = NULL,
                                   boot,
                                   chnl,
                                   n_cluster){

  for (x in list(boot, n_cluster)) {
    if (!is.numeric(x) || length(x) != 1L || !is.finite(x) ||
        x < 1 || x > .Machine$integer.max || x != floor(x)) {
      stop("boot and n_cluster must be positive integers.")
    }
  }
  if (!is.null(seed)) {
    if (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed) ||
        abs(seed) > .Machine$integer.max || seed != floor(seed)) {
      stop("seed must be NULL or an integer.")
    }
    withr::local_seed(seed)
  }
  mapping <- flowsom_orig$map$mapping[, 1]
  if (!is.numeric(mapping) || anyNA(mapping) ||
      any(mapping < 1 | mapping > length(flowsom_orig$metaclustering) | mapping != floor(mapping))) {
    stop("Original node indices must be positive integers in the fitted map.")
  }
  original <- as.integer(flowsom_orig$metaclustering[mapping])
  input <- FlowSOM::ReadInput(fs, compensate = FALSE, transform = FALSE,
                              scale = scale, silent = TRUE)
  n <- nrow(input$data)
  if (!n || length(original) != n || anyNA(original) ||
      !all(original %in% seq_len(n_cluster))) {
    stop("Original cluster assignments must match the input cells and n_cluster.")
  }

  if (!is.null(flowsom_orig$data) &&
      !isTRUE(all.equal(input$data, flowsom_orig$data, check.attributes = FALSE))) {
    stop("Use the original cell order, preprocessing and scaling.")
  }
  training <- flowsom_orig$map[c("xdim", "ydim", "rlen", "mst")]
  training <- training[!vapply(training, is.null, logical(1))]
  samples <- matrix(NA_real_, nrow = n_cluster, ncol = boot)
  for (i in seq_len(boot)) {
    index <- sample.int(n, n, replace = TRUE)
    fit <- input
    fit$data <- input$data[index, , drop = FALSE]
    fit <- do.call(FlowSOM::BuildSOM, c(
      list(fsom = fit, colsToUse = chnl, silent = TRUE), training
    ))
    labels <- if (n_cluster == 1L) {
      rep.int(1L, nrow(fit$map$codes))
    } else if (n_cluster == 2L) {
      # A maxK of two drops the tracking plot matrix in ConsensusClusterPlus.
      # Request the extra cut, but use only the two-cluster assignment.
      cc <- suppressMessages(ConsensusClusterPlus::ConsensusClusterPlus(
        t(fit$map$codes), maxK = 3L, reps = 100L, pItem = 0.9, pFeature = 1,
        title = tempdir(), plot = "pdf", verbose = FALSE, clusterAlg = "hc",
        distance = "euclidean", seed = sample.int(.Machine$integer.max, 1L)
      ))
      cc[[2L]]$consensusClass
    } else {
      FlowSOM::metaClustering_consensus(
        fit$map$codes, k = n_cluster, seed = sample.int(.Machine$integer.max, 1L)
      )
    }
    samples[, i] <- .bootstrap_jaccard(
      original, index, labels[fit$map$mapping[, 1]], n_cluster
    )
  }
  means <- rowMeans(samples, na.rm = TRUE)
  means[is.nan(means)] <- NA_real_
  tibble::tibble(
    cluster = seq_len(n_cluster),
    stability_mean = means,
    stability_sample = lapply(seq_len(n_cluster), function(j) samples[j, ])
  )
}

.best_jaccard <- function(original, refitted, k) {
  levels <- seq_len(k)
  overlap <- table(factor(original, levels), factor(refitted, levels))
  if (sum(overlap) != length(original)) stop("Invalid refitted cluster assignments.")
  counts <- rowSums(overlap)
  union <- outer(counts, colSums(overlap), "+") - overlap
  vapply(levels, function(i) {
    if (counts[i] == 0) return(NA_real_)
    max(overlap[i, ] / union[i, ])
  }, numeric(1))
}

.bootstrap_jaccard <- function(original, index, refitted, k) {
  # Draws have multiplicity for training. Set membership uses cell identities.
  stopifnot(length(index) == length(refitted))
  keep <- !duplicated(index)
  .best_jaccard(original[index[keep]], refitted[keep], k)
}
