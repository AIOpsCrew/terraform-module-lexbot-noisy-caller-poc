resource "aws_cloudwatch_log_group" "lambda_log_group" {
  name              = "/aws/lambda/${var.project_name}-fulfillment"
  retention_in_days = var.log_retention_days
  tags              = merge(var.tags, { Name = "${var.project_name}-fulfillment-logs" })
}

resource "aws_cloudwatch_log_group" "lex_log_group" {
  name              = "/aws/lex/${var.project_name}"
  retention_in_days = var.log_retention_days
  tags              = merge(var.tags, { Name = "${var.project_name}-lex-logs" })
}

resource "aws_cloudwatch_log_metric_filter" "fallback_count" {
  name           = "${var.project_name}-FallbackCount"
  pattern        = "{ $.intentName = \"FallbackIntent\" }"
  log_group_name = aws_cloudwatch_log_group.lambda_log_group.name
  metric_transformation {
    name      = "FallbackCount"
    namespace = "LexNoiseSim"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "path_b_intent_match" {
  name           = "${var.project_name}-PathB-IntentMatch"
  pattern        = "{ $.path = \"B\" && $.intentName != \"FallbackIntent\" }"
  log_group_name = module.transcribe_pipeline.stream_processor_log_group
  metric_transformation {
    name      = "PathBIntentMatch"
    namespace = "NoisyCallerPoC"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "path_b_fallback" {
  name           = "${var.project_name}-PathB-Fallback"
  pattern        = "{ $.path = \"B\" && $.intentName = \"FallbackIntent\" }"
  log_group_name = module.transcribe_pipeline.stream_processor_log_group
  metric_transformation {
    name      = "PathBFallback"
    namespace = "NoisyCallerPoC"
    value     = "1"
  }
}

resource "aws_cloudwatch_dashboard" "comparison" {
  dashboard_name = "${var.project_name}-path-comparison"
  dashboard_body = jsonencode({
    widgets = [
      {
        type = "text", x = 0, y = 0, width = 24, height = 1
        properties = { markdown = "# ${var.project_name} — Path A (Direct Lex) vs Path B (Transcribe-Enhanced)" }
      },
      {
        type = "metric", x = 0, y = 1, width = 12, height = 6
        properties = {
          title = "Path A — Fallbacks (Direct Lex STT)", region = data.aws_region.current.name, period = 300
          metrics = [["LexNoiseSim", "FallbackCount", { stat = "Sum", label = "Fallbacks" }]]
        }
      },
      {
        type = "metric", x = 12, y = 1, width = 12, height = 6
        properties = {
          title = "Path B — Results (Transcribe STT)", region = data.aws_region.current.name, period = 300
          metrics = [
            ["NoisyCallerPoC", "PathBIntentMatch", { stat = "Sum", label = "Intent Matches" }],
            ["NoisyCallerPoC", "PathBFallback", { stat = "Sum", label = "Fallbacks" }]
          ]
        }
      },
      {
        type = "metric", x = 0, y = 7, width = 24, height = 6
        properties = {
          title = "Side-by-Side: Fallback Rate", region = data.aws_region.current.name, period = 300
          metrics = [
            ["LexNoiseSim", "FallbackCount", { stat = "Sum", label = "Path A Fallbacks" }],
            ["NoisyCallerPoC", "PathBFallback", { stat = "Sum", label = "Path B Fallbacks" }]
          ]
        }
      }
    ]
  })
}
