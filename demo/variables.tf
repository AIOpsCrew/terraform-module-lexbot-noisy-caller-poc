variable "project_name" {
  description = "Name prefix for all resources"
  type        = string
  default     = "noise-sim"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "nlu_confidence_threshold" {
  description = "Lex NLU confidence threshold. Lower = more tolerant of noisy input (Lex default 0.75)"
  type        = number
  default     = 0.40
}

variable "idle_session_ttl" {
  description = "Lex bot idle session TTL in seconds"
  type        = number
  default     = 300
}

variable "enable_audio_logs" {
  description = "Enable Lex audio logging to S3"
  type        = bool
  default     = true
}

variable "s3_log_bucket_name" {
  description = "S3 bucket name for logs. Auto-generated if empty."
  type        = string
  default     = ""
}

variable "fulfillment_lambda_timeout" {
  description = "Timeout in seconds for the Lex fulfillment Lambda"
  type        = number
  default     = 30
}

variable "fulfillment_lambda_memory" {
  description = "Memory in MB for the Lex fulfillment Lambda"
  type        = number
  default     = 256
}

variable "connect_instance_alias" {
  description = "Alias for the Connect instance"
  type        = string
  default     = "noisy-caller-poc"
}

variable "phone_number_country_code" {
  description = "Country code for the Connect phone number"
  type        = string
  default     = "US"
}

variable "phone_number_type" {
  description = "Phone number type (DID or TOLL_FREE)"
  type        = string
  default     = "DID"
}

variable "phone_number_prefix" {
  description = "Optional prefix for phone number area code (e.g. +1773). Empty for any available."
  type        = string
  default     = ""
}

variable "kvs_retention_hours" {
  description = "KVS stream retention in hours"
  type        = number
  default     = 1
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 30
}

variable "voice_id" {
  description = "Polly voice ID for Lex bot"
  type        = string
  default     = "Joanna"
}

variable "tags" {
  description = "Tags to apply to all taggable resources"
  type        = map(string)
  default     = {}
}
