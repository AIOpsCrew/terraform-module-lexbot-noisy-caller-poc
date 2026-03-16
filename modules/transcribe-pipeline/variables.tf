variable "project_name" {
  description = "Name prefix for all resources"
  type        = string
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "connect_instance_id" {
  description = "Existing Amazon Connect instance ID"
  type        = string
}

variable "connect_instance_arn" {
  description = "Existing Amazon Connect instance ARN"
  type        = string
}

variable "lex_bot_id" {
  description = "Existing Lex V2 bot ID"
  type        = string
}

variable "lex_bot_alias_id" {
  description = "Existing Lex V2 bot alias ID"
  type        = string
}

variable "lex_locale_id" {
  description = "Lex locale ID"
  type        = string
  default     = "en_US"
}

variable "kvs_retention_hours" {
  description = "KVS stream retention in hours"
  type        = number
  default     = 1
}

variable "stream_processor_lambda_timeout" {
  description = "Timeout in seconds (Connect hard limit is 8)"
  type        = number
  default     = 8
}

variable "stream_processor_lambda_memory" {
  description = "Memory in MB for the stream processor Lambda"
  type        = number
  default     = 512
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 30
}

variable "tags" {
  description = "Tags to apply to all taggable resources"
  type        = map(string)
  default     = {}
}
