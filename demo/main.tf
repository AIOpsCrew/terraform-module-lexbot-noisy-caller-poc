terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.34"
    }
    awscc = {
      source  = "hashicorp/awscc"
      version = ">= 1.0"
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

module "transcribe_pipeline" {
  source = "../modules/transcribe-pipeline"

  project_name         = var.project_name
  environment          = var.environment
  connect_instance_id  = aws_connect_instance.noisy_caller_poc.id
  connect_instance_arn = aws_connect_instance.noisy_caller_poc.arn
  lex_bot_id           = aws_lexv2models_bot.noise_sim_bot.id
  lex_bot_alias_id     = awscc_lex_bot_alias.noise_sim_bot_alias.bot_alias_id
  kvs_retention_hours       = var.kvs_retention_hours
  kvs_lookback_seconds      = 6
  kvs_read_deadline_seconds = 2.5
  kvs_max_payload_bytes     = 160000
  log_retention_days        = var.log_retention_days
  tags                      = var.tags
}
