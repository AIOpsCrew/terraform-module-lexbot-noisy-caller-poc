resource "aws_cloudwatch_log_group" "stream_processor" {
  name              = "/aws/lambda/${var.project_name}-stream-processor"
  retention_in_days = var.log_retention_days
  tags              = merge(var.tags, { Name = "${var.project_name}-stream-processor-logs" })
}
