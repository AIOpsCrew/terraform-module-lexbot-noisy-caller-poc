resource "aws_iam_role" "stream_processor_role" {
  name = "${var.project_name}-stream-processor-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{ Action = "sts:AssumeRole", Effect = "Allow", Principal = { Service = "lambda.amazonaws.com" } }]
  })
}

resource "aws_iam_role_policy" "stream_processor_policy" {
  name = "${var.project_name}-stream-processor-policy"
  role = aws_iam_role.stream_processor_role.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"], Resource = "arn:aws:logs:*:*:*" },
      { Effect = "Allow", Action = ["kinesisvideo:GetDataEndpoint", "kinesisvideo:GetMedia", "kinesisvideo:ListFragments", "kinesisvideo:GetMediaForFragmentList"], Resource = "arn:aws:kinesisvideo:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:stream/${var.project_name}*" },
      { Effect = "Allow", Action = ["transcribe:StartStreamTranscription"], Resource = "*" },
      { Effect = "Allow", Action = ["lex:RecognizeText"], Resource = "arn:aws:lex:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:bot-alias/${var.lex_bot_id}/*" }
    ]
  })
}
