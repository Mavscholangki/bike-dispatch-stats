# 策略评估指标：达标率、平均短缺、平均冗余。
#
# 输入是等长的非负数值向量：投放量序列 allocated 与实际需求序列 demand。
# 逐小时计算短缺 max(0, demand - allocated) 与冗余 max(0, allocated - demand)：
# - fulfill_rate  达标率：短缺为 0 的小时占比
# - mean_shortage 平均短缺：短缺量的逐小时平均
# - mean_surplus  平均冗余：冗余量的逐小时平均

eval_metrics <- function(allocated, demand) {
  if (!is.numeric(allocated) || !is.numeric(demand)) {
    stop("allocated 与 demand 必须是数值向量", call. = FALSE)
  }
  if (length(allocated) == 0 || length(demand) == 0) {
    stop("输入不能为空", call. = FALSE)
  }
  if (length(allocated) != length(demand)) {
    stop("allocated 与 demand 长度不一致", call. = FALSE)
  }
  if (anyNA(allocated) || anyNA(demand)) {
    stop("输入存在缺失值", call. = FALSE)
  }
  if (any(allocated < 0) || any(demand < 0)) {
    stop("输入不能为负", call. = FALSE)
  }

  shortage <- pmax(0, demand - allocated)
  surplus <- pmax(0, allocated - demand)

  data.frame(
    fulfill_rate = mean(shortage == 0),
    mean_shortage = mean(shortage),
    mean_surplus = mean(surplus)
  )
}
