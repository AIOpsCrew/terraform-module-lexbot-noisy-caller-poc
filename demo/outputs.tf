output "bot_id" {
  description = "Lex V2 bot ID"
  value       = aws_lexv2models_bot.noise_sim_bot.id
}

output "bot_alias_id" {
  description = "Lex V2 bot alias ID"
  value       = awscc_lex_bot_alias.noise_sim_bot_alias.bot_alias_id
}

output "connect_instance_id" {
  description = "Connect instance ID"
  value       = aws_connect_instance.noisy_caller_poc.id
}

output "connect_phone_number" {
  description = "Connect phone number (E.164)"
  value       = aws_connect_phone_number.noisy_caller_poc.phone_number
}

output "fulfillment_lambda_name" {
  description = "Fulfillment Lambda function name"
  value       = aws_lambda_function.fulfillment.function_name
}

output "stream_processor_lambda_name" {
  description = "Stream processor Lambda function name"
  value       = module.transcribe_pipeline.stream_processor_lambda_name
}

output "stream_processor_lambda_arn" {
  description = "Stream processor Lambda ARN"
  value       = module.transcribe_pipeline.stream_processor_lambda_arn
}

output "s3_log_bucket" {
  description = "S3 log bucket name"
  value       = aws_s3_bucket.log_bucket.bucket
}

output "s3_log_bucket_arn" {
  description = "S3 log bucket ARN"
  value       = aws_s3_bucket.log_bucket.arn
}

output "dashboard_name" {
  description = "CloudWatch comparison dashboard name"
  value       = aws_cloudwatch_dashboard.comparison.dashboard_name
}
