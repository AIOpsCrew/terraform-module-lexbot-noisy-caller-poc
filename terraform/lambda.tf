data "archive_file" "lambda_zip" {
  type        = "zip"
  source_dir  = "${path.module}/lambda/fulfillment"
  output_path = "${path.module}/lambda.zip"
}

resource "aws_lambda_function" "fulfillment" {
  filename         = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  function_name    = "${var.project_name}-fulfillment"
  role             = aws_iam_role.lambda_execution_role.arn
  handler          = "handler.handler"
  runtime          = "python3.12"
  timeout          = var.lambda_timeout
  memory_size      = var.lambda_memory

  environment {
    variables = {
      MAX_RETRY_ATTEMPTS = var.max_retry_attempts
      LOG_LEVEL          = "INFO"
      S3_BUCKET_NAME     = aws_s3_bucket.log_bucket.bucket
    }
  }
}

resource "aws_lambda_permission" "lex_invoke" {
  statement_id  = "AllowLexToInvokeLambda"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.fulfillment.function_name
  principal     = "lex.amazonaws.com"
  source_arn    = "arn:aws:lex:${var.aws_region}:${data.aws_caller_identity.current.account_id}:bot-alias/${aws_lexv2models_bot.noise_sim_bot.id}/*"
}
