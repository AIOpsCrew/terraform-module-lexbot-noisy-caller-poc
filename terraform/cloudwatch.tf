resource "aws_cloudwatch_log_group" "lambda_log_group" {
  name              = "/aws/lambda/${var.project_name}-fulfillment"
  retention_in_days = 30
  tags = { Name = "${var.project_name}-lambda-log-group", Environment = var.environment }
}

resource "aws_cloudwatch_log_group" "lex_log_group" {
  name              = "/aws/lex/${var.project_name}"
  retention_in_days = 30
  tags = { Name = "${var.project_name}-lex-log-group", Environment = var.environment }
}

resource "aws_cloudwatch_log_metric_filter" "fallback_count" {
  name           = "FallbackCount"
  pattern        = "{ $.intentName = \"FallbackIntent\" }"
  log_group_name = aws_cloudwatch_log_group.lambda_log_group.name
  metric_transformation {
    name      = "FallbackCount"
    namespace = "LexNoiseSim"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "agent_transfer_count" {
  name           = "AgentTransferCount"
  pattern        = "{ $.eventType = \"TransferToAgent\" }"
  log_group_name = aws_cloudwatch_log_group.lambda_log_group.name
  metric_transformation {
    name      = "AgentTransferCount"
    namespace = "LexNoiseSim"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "retry_count" {
  name           = "RetryCount"
  pattern        = "{ $.details.retryCount = * }"
  log_group_name = aws_cloudwatch_log_group.lambda_log_group.name
  metric_transformation {
    name      = "RetryCount"
    namespace = "LexNoiseSim"
    value     = "1"
  }
}

resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "${var.project_name}-${var.environment}"
  dashboard_body = jsonencode({
    widgets = [{
      type   = "metric"
      x      = 0
      y      = 0
      width  = 12
      height = 6
      properties = {
        metrics = [
          ["LexNoiseSim", "FallbackCount", { "stat" = "Sum" }],
          ["LexNoiseSim", "AgentTransferCount", { "stat" = "Sum" }],
          ["LexNoiseSim", "RetryCount", { "stat" = "Sum" }]
        ]
        period = 300
        region = var.aws_region
        title  = "Bot Metrics"
      }
    }]
  })
}
