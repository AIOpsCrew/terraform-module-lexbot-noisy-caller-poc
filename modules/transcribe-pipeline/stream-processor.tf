# --- KVS Media Streaming ---

resource "aws_connect_instance_storage_config" "media_streams" {
  instance_id   = var.connect_instance_id
  resource_type = "MEDIA_STREAMS"

  storage_config {
    storage_type = "KINESIS_VIDEO_STREAM"
    kinesis_video_stream_config {
      prefix                 = var.project_name
      retention_period_hours = var.kvs_retention_hours
      encryption_config {
        encryption_type = "KMS"
        key_id          = "arn:aws:kms:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:alias/aws/kinesisvideo"
      }
    }
  }
}

# --- Lambda Layer ---
# Must use --platform manylinux2014_x86_64 --python-version 3.12 --only-binary=:all:
# to get awscrt native binary compatible with Lambda Python 3.12 runtime.

resource "null_resource" "stream_processor_layer_build" {
  triggers = {
    requirements = filemd5("${path.module}/lambda/stream-processor/requirements.txt")
  }

  provisioner "local-exec" {
    working_dir = path.module
    command     = <<-EOT
      set -e
      rm -rf lambda/stream-processor/layer
      mkdir -p lambda/stream-processor/layer/python
      pip install -r lambda/stream-processor/requirements.txt \
        -t lambda/stream-processor/layer/python \
        --platform manylinux2014_x86_64 \
        --python-version 3.12 \
        --only-binary=:all: \
        --quiet 2>&1 || true
      cd lambda/stream-processor/layer
      zip -r9 ../../stream-processor-layer.zip python
    EOT
  }
}

resource "aws_lambda_layer_version" "transcribe_sdk" {
  filename            = "${path.module}/lambda/stream-processor-layer.zip"
  layer_name          = "${var.project_name}-transcribe-sdk"
  compatible_runtimes = ["python3.11"]
  description         = "amazon-transcribe + awscrt for streaming transcription"
  depends_on          = [null_resource.stream_processor_layer_build]
}

# --- Stream Processor Lambda ---

data "archive_file" "stream_processor_zip" {
  type        = "zip"
  source_dir  = "${path.module}/lambda/stream-processor"
  excludes    = ["layer", "layer/**", "requirements.txt", "*.zip"]
  output_path = "${path.module}/lambda/stream-processor.zip"
}

resource "aws_lambda_function" "stream_processor" {
  filename         = data.archive_file.stream_processor_zip.output_path
  source_code_hash = data.archive_file.stream_processor_zip.output_base64sha256
  function_name    = "${var.project_name}-stream-processor"
  role             = aws_iam_role.stream_processor_role.arn
  handler          = "handler.handler"
  runtime          = "python3.11"
  timeout          = var.stream_processor_lambda_timeout
  memory_size      = var.stream_processor_lambda_memory
  layers           = [aws_lambda_layer_version.transcribe_sdk.arn]

  environment {
    variables = {
      LEX_BOT_ID             = var.lex_bot_id
      LEX_BOT_ALIAS_ID       = var.lex_bot_alias_id
      LEX_LOCALE_ID          = var.lex_locale_id
      KVS_LOOKBACK_SECONDS   = tostring(var.kvs_lookback_seconds)
      KVS_READ_DEADLINE      = tostring(var.kvs_read_deadline_seconds)
      KVS_MAX_PAYLOAD_BYTES  = tostring(var.kvs_max_payload_bytes)
      LOG_LEVEL              = "INFO"
    }
  }
}

resource "aws_lambda_permission" "connect_invoke_stream_processor" {
  statement_id  = "AllowConnectInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.stream_processor.function_name
  principal     = "connect.amazonaws.com"
  source_arn    = var.connect_instance_arn
}
