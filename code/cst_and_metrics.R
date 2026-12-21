# Function-only dependency for 03, 04_1 and verification.
# Extracted unchanged from the original analysis; do not run the old pipeline.

predict_consensus_tree <- function(fitted_tree, newdata) {

  newdata <- as.data.frame(newdata, check.names = FALSE)
  prediction <- rep(NA_real_, nrow(newdata))

  predict_node <- function(node, rows) {

    if (length(rows) == 0L) {
      return(invisible(NULL))
    }

    if (isTRUE(node$is_leaf)) {
      prediction[rows] <<- node$prediction
      return(invisible(NULL))
    }

    go_left <- newdata[[node$variable]][rows] <=
      node$split_point

    predict_node(node$left, rows[go_left])
    predict_node(node$right, rows[!go_left])
    invisible(NULL)
  }

  predict_node(fitted_tree$tree, seq_len(nrow(newdata)))
  prediction
}

# ------------------------------------------------------------
# 8. Proposed bootstrap-consensus surrogate
#
# Variable: most frequent root variable from 50 bootstrap stumps
# Cut point: a depth-one rpart tree fitted to the original node data
#            using only the selected variable and the same controls
# Tree choice: highest whole-tree validation fidelity R2
# ------------------------------------------------------------

fit_consensus_tree <- function(
    growth_x,
    growth_target,
    validation_x,
    validation_target,
    n_boot = 50L,
    minsplit = 20L,
    minbucket = 7L,
    maxdepth = 5L,
    seed = 123L) {

  growth_x <- as.data.frame(growth_x, check.names = FALSE)
  validation_x <- as.data.frame(
    validation_x,
    check.names = FALSE
  )

  feature_order <- names(growth_x)
  variable_log <- tibble()
  split_counter <- 0L
  node_counter <- 0L

  make_leaf <- function(
      node_id,
      depth,
      rows,
      prediction,
      reason) {

    list(
      is_leaf = TRUE,
      node_id = node_id,
      depth = depth,
      n = length(rows),
      prediction = prediction,
      stopping_reason = reason
    )
  }

  grow_node <- function(rows, node_id = 1L, depth = 0L) {

    node_counter <<- node_counter + 1L
    node_seed_index <- node_counter
    node_n <- length(rows)
    node_prediction <- mean(growth_target[rows])

    if (depth >= maxdepth) {
      return(make_leaf(
        node_id,
        depth,
        rows,
        node_prediction,
        "maximum depth reached"
      ))
    }

    if (node_n < minsplit) {
      return(make_leaf(
        node_id,
        depth,
        rows,
        node_prediction,
        "node smaller than minsplit"
      ))
    }

    bootstrap_variable <- rep(NA_character_, n_boot)

    for (b in seq_len(n_boot)) {

      set.seed(seed + node_seed_index * 1000L + b)

      bootstrap_rows <- sample(
        rows,
        size = node_n,
        replace = TRUE
      )

      stump_data <- data.frame(
        black_box_prediction =
          growth_target[bootstrap_rows],
        growth_x[bootstrap_rows, , drop = FALSE],
        check.names = FALSE
      )

      stump <- rpart::rpart(
        black_box_prediction ~ .,
        data = stump_data,
        method = "anova",
        control = rpart::rpart.control(
          minsplit = minsplit,
          minbucket = minbucket,
          cp = 0.01,
          maxdepth = 1L,
          xval = 0
        )
      )

      root_variable <- as.character(stump$frame$var[1])

      if (!identical(root_variable, "<leaf>")) {
        bootstrap_variable[b] <- root_variable
      }
    }

    counted_variable <- ifelse(
      is.na(bootstrap_variable),
      "(no split)",
      bootstrap_variable
    )

    # Record every candidate variable at every node, including zero
    # selections, plus the number of bootstrap stumps with no split.
    counted_levels <- c(feature_order, "(no split)")
    counted_table <- table(
      factor(counted_variable, levels = counted_levels)
    )

    node_counts <- tibble(
      variable = counted_levels,
      count = as.integer(counted_table)
    )

    node_counts <- node_counts |>
      mutate(
        node_id = node_id,
        depth = depth,
        growth_n = node_n,
        total_bootstraps = n_boot,
        selection_rate = count / n_boot
      ) |>
      select(
        node_id,
        depth,
        growth_n,
        variable,
        count,
        total_bootstraps,
        selection_rate
      )

    successful_counts <- node_counts |>
      filter(variable != "(no split)", count > 0L)

    if (nrow(successful_counts) == 0L) {
      variable_log <<- bind_rows(
        variable_log,
        node_counts |> mutate(selected = FALSE)
      )

      return(make_leaf(
        node_id,
        depth,
        rows,
        node_prediction,
        "all bootstrap stumps were leaves"
      ))
    }

    maximum_count <- max(successful_counts$count)

    tied_variables <- successful_counts |>
      filter(count == maximum_count) |>
      pull(variable)

    # A frequency tie is resolved by the original feature order.
    selected_variable <- feature_order[
      feature_order %in% tied_variables
    ][1]

    selected_count <- successful_counts |>
      filter(variable == selected_variable) |>
      pull(count)

    selected_rate <- selected_count / n_boot

    variable_log <<- bind_rows(
      variable_log,
      node_counts |>
        mutate(selected = variable == selected_variable)
    )

    node_x <- growth_x[[selected_variable]][rows]
    node_y <- growth_target[rows]

    original_node_data <- data.frame(
      black_box_prediction = node_y,
      consensus_split_variable = node_x
    )

    # Bootstrap stumps determine only the consensus variable. The final
    # cut point is re-estimated from the original observations in this
    # node by fitting a one-variable stump with the same rpart controls.
    split_stump <- rpart::rpart(
      black_box_prediction ~ consensus_split_variable,
      data = original_node_data,
      method = "anova",
      control = rpart::rpart.control(
        minsplit = minsplit,
        minbucket = minbucket,
        cp = 0.01,
        maxdepth = 1L,
        xval = 0
      )
    )

    if (identical(
      as.character(split_stump$frame$var[1]),
      "<leaf>"
    )) {
      return(make_leaf(
        node_id,
        depth,
        rows,
        node_prediction,
        paste0(
          "selected variable did not produce an eligible ",
          "one-variable rpart split"
        )
      ))
    }

    split_point <- as.numeric(split_stump$splits[1, "index"])
    left_local <- which(node_x <= split_point)
    right_local <- which(node_x > split_point)
    left_rows <- rows[left_local]
    right_rows <- rows[right_local]

    parent_sse <- sum((node_y - mean(node_y))^2)
    left_sse <- sum(
      (node_y[left_local] - mean(node_y[left_local]))^2
    )
    right_sse <- sum(
      (node_y[right_local] - mean(node_y[right_local]))^2
    )
    maximum_gain <- parent_sse - left_sse - right_sse

    # Depth-first split order defines the nested candidate sequence.
    split_counter <<- split_counter + 1L
    this_split_order <- split_counter

    left_child <- grow_node(
      left_rows,
      node_id = node_id * 2L,
      depth = depth + 1L
    )

    right_child <- grow_node(
      right_rows,
      node_id = node_id * 2L + 1L,
      depth = depth + 1L
    )

    list(
      is_leaf = FALSE,
      node_id = node_id,
      depth = depth,
      n = node_n,
      prediction = node_prediction,
      variable = selected_variable,
      split_point = split_point,
      selected_count = as.integer(selected_count),
      selection_rate = selected_rate,
      growth_SSE_gain = maximum_gain,
      split_order = this_split_order,
      left_n = length(left_rows),
      right_n = length(right_rows),
      left = left_child,
      right = right_child
    )
  }

  full_tree <- grow_node(seq_len(nrow(growth_x)))

  prune_to_step <- function(node, step) {

    if (isTRUE(node$is_leaf)) {
      return(node)
    }

    if (node$split_order > step) {
      return(list(
        is_leaf = TRUE,
        node_id = node$node_id,
        depth = node$depth,
        n = node$n,
        prediction = node$prediction,
        stopping_reason = "post-pruned by validation"
      ))
    }

    node$left <- prune_to_step(node$left, step)
    node$right <- prune_to_step(node$right, step)
    node
  }

  tree_size <- function(node) {

    if (isTRUE(node$is_leaf)) {
      return(c(
        terminal_nodes = 1,
        max_depth = node$depth
      ))
    }

    left_size <- tree_size(node$left)
    right_size <- tree_size(node$right)

    c(
      terminal_nodes = unname(
        left_size["terminal_nodes"] +
          right_size["terminal_nodes"]
      ),
      max_depth = unname(max(
        left_size["max_depth"],
        right_size["max_depth"]
      ))
    )
  }

  validation_sst <- sum(
    (validation_target - mean(validation_target))^2
  )

  candidate_trees <- vector(
    "list",
    split_counter + 1L
  )

  validation_path <- vector(
    "list",
    split_counter + 1L
  )

  for (step in 0:split_counter) {

    candidate_tree <- prune_to_step(full_tree, step)
    candidate_trees[[step + 1L]] <- candidate_tree

    validation_prediction <- predict_consensus_tree(
      list(tree = candidate_tree),
      validation_x
    )

    validation_sse <- sum(
      (validation_target - validation_prediction)^2
    )

    size <- tree_size(candidate_tree)

    validation_path[[step + 1L]] <- tibble(
      tree_step = step,
      terminal_nodes = as.integer(
        size["terminal_nodes"]
      ),
      max_depth = as.integer(size["max_depth"]),
      validation_fidelity_R2 =
        1 - validation_sse / validation_sst,
      validation_fidelity_MSE =
        mean((validation_target - validation_prediction)^2)
    )
  }

  validation_path <- bind_rows(validation_path)

  # Select strictly by the highest validation fidelity R2.
  best_row <- which.max(
    validation_path$validation_fidelity_R2
  )

  selected_step <- validation_path$tree_step[best_row]
  selected_tree <- candidate_trees[[selected_step + 1L]]

  selected_node_log <- tibble()

  record_tree <- function(node) {

    if (isTRUE(node$is_leaf)) {
      selected_node_log <<- bind_rows(
        selected_node_log,
        tibble(
          node_id = node$node_id,
          depth = node$depth,
          growth_n = node$n,
          is_leaf = TRUE,
          split_order = NA_integer_,
          selected_variable = NA_character_,
          selected_count = NA_integer_,
          selection_rate = NA_real_,
          split_point = NA_real_,
          growth_SSE_gain = NA_real_,
          left_n = NA_integer_,
          right_n = NA_integer_,
          stopping_reason = node$stopping_reason
        )
      )
      return(invisible(NULL))
    }

    selected_node_log <<- bind_rows(
      selected_node_log,
      tibble(
        node_id = node$node_id,
        depth = node$depth,
        growth_n = node$n,
        is_leaf = FALSE,
        split_order = node$split_order,
        selected_variable = node$variable,
        selected_count = node$selected_count,
        selection_rate = node$selection_rate,
        split_point = node$split_point,
        growth_SSE_gain = node$growth_SSE_gain,
        left_n = node$left_n,
        right_n = node$right_n,
        stopping_reason = NA_character_
      )
    )

    record_tree(node$left)
    record_tree(node$right)
    invisible(NULL)
  }

  record_tree(selected_tree)

  list(
    tree = selected_tree,
    full_tree = full_tree,
    variable_log = variable_log,
    split_log = selected_node_log,
    validation_path = validation_path,
    selected_step = selected_step,
    validation_fidelity_R2 =
      validation_path$validation_fidelity_R2[best_row],
    n_boot = n_boot,
    minsplit = minsplit,
    minbucket = minbucket,
    maxdepth = maxdepth
  )
}

# ------------------------------------------------------------
# 9. Evaluation functions
# ------------------------------------------------------------

score_against_human <- function(actual, prediction) {

  # Agreement rates and QWK require scores on the integer scale.
  # Metrics::ScoreQuadraticWeightedKappa() does not round values,
  # so rounding and range restriction are performed explicitly.
  actual_integer <- pmin(
    SCORE_MAX,
    pmax(SCORE_MIN, as.integer(round(actual)))
  )

  prediction_integer <- pmin(
    SCORE_MAX,
    pmax(SCORE_MIN, as.integer(round(prediction)))
  )

  absolute_integer_difference <- abs(
    actual_integer - prediction_integer
  )

  tibble(
    test_MSE = mean((actual - prediction)^2),
    test_QWK = as.numeric(
      Metrics::ScoreQuadraticWeightedKappa(
        actual_integer,
        prediction_integer,
        SCORE_MIN,
        SCORE_MAX
      )
    ),
    exact_agreement_rate = mean(
      absolute_integer_difference == 0L
    ),
    adjacent_1_agreement_rate = mean(
      absolute_integer_difference <= 1L
    ),
    adjacent_2_agreement_rate = mean(
      absolute_integer_difference <= 2L
    ),
    test_Pearson_r = cor(actual, prediction)
  )
}

score_fidelity <- function(
    black_box_prediction,
    surrogate_prediction) {

  fidelity_sst <- sum(
    (black_box_prediction - mean(black_box_prediction))^2
  )

  fidelity_sse <- sum(
    (black_box_prediction - surrogate_prediction)^2
  )

  tibble(
    test_fidelity_R2_to_original_model =
      1 - fidelity_sse / fidelity_sst
  )
}
