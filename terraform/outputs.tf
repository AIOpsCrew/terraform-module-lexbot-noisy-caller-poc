output "bot_id" {
  value = aws_lexv2models_bot.noise_sim_bot.id
}

output "bot_alias_id" {
  value = awscc_lex_bot_alias.noise_sim_bot_alias.bot_alias_id
}

output "locale_id" {
  value = "en_US"
}

output "lambda_function_name" {
  value = aws_lambda_function.fulfillment.function_name
}

output "s3_log_bucket" {
  value = aws_s3_bucket.log_bucket.bucket
}

output "aws_region" {
  value = var.aws_region
}
