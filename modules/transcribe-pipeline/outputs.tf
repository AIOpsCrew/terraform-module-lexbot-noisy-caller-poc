output "stream_processor_lambda_arn" {
  description = "Stream processor Lambda ARN — use in your Connect contact flow's InvokeLambdaFunction action"
  value       = aws_lambda_function.stream_processor.arn
}

output "stream_processor_lambda_name" {
  description = "Stream processor Lambda function name"
  value       = aws_lambda_function.stream_processor.function_name
}

output "stream_processor_log_group" {
  description = "CloudWatch log group for the stream processor"
  value       = aws_cloudwatch_log_group.stream_processor.name
}
