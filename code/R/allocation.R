# 区域/人群配比换算。
#
# 这里没有地理数据，只能按注册用户与临时用户的预测需求占比推断投放配比。
# 输出显式带 method 与 note 两列，提醒下游页面这不是地理分区结果。
#
# 口径：按小时计算
#   registered_share = registered_pred / (registered_pred + casual_pred)
#   casual_share     = casual_pred     / (registered_pred + casual_pred)
# 两列之和恒为 1。分母为 0 时（两个点预测都为 0）取 0.5 / 0.5，
# 并在 note 中注明，避免出现 NaN。

ALLOCATION_METHOD <- "人群占比推断"
ALLOCATION_NOTE <- "按注册/临时用户预测占比推断，不是地理数据"
ALLOCATION_ZERO_NOTE <- "总预测为 0，比例取 0.5/0.5"

allocation_share <- function(registered_pred, casual_pred) {
  for (pair in list(
    list(x = registered_pred, name = "registered_pred"),
    list(x = casual_pred, name = "casual_pred")
  )) {
    if (!is.numeric(pair$x)) {
      stop(pair$name, " 必须是数值向量", call. = FALSE)
    }
    if (length(pair$x) == 0) {
      stop(pair$name, " 不能为空", call. = FALSE)
    }
    if (anyNA(pair$x) || any(!is.finite(pair$x))) {
      stop(pair$name, " 存在缺失或非有限值", call. = FALSE)
    }
    if (any(pair$x < 0)) {
      stop(pair$name, " 不能为负", call. = FALSE)
    }
  }
  if (length(registered_pred) != length(casual_pred)) {
    stop("两个点预测长度不一致", call. = FALSE)
  }

  registered_pred <- as.numeric(registered_pred)
  casual_pred <- as.numeric(casual_pred)
  total <- registered_pred + casual_pred

  registered_share <- numeric(length(total))
  nonzero <- total > 0
  registered_share[nonzero] <- registered_pred[nonzero] / total[nonzero]
  registered_share[!nonzero] <- 0.5
  casual_share <- 1 - registered_share

  note <- rep(ALLOCATION_NOTE, length(total))
  note[!nonzero] <- paste0(ALLOCATION_NOTE, "；", ALLOCATION_ZERO_NOTE)

  data.frame(
    registered_pred = registered_pred,
    casual_pred = casual_pred,
    registered_share = registered_share,
    casual_share = casual_share,
    method = rep(ALLOCATION_METHOD, length(total)),
    note = note,
    stringsAsFactors = FALSE
  )
}
