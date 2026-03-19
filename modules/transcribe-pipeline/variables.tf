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

variable "kvs_lookback_seconds" {
  description = "How far back (in seconds) to read audio from KVS. Longer = more speech captured, but more data to process."
  type        = number
  default     = 5
}

variable "kvs_read_deadline_seconds" {
  description = "Max seconds the Lambda spends reading from KVS before moving to transcription. Must leave enough time for Transcribe + Lex within the 8s Connect limit."
  type        = number
  default     = 2.0
}

variable "kvs_max_payload_bytes" {
  description = "Max bytes of MKV payload to read from KVS. At 8kHz/16-bit mono, 120000 bytes yields roughly 3-4 seconds of customer audio."
  type        = number
  default     = 120000
}

variable "tags" {
  description = "Tags to apply to all taggable resources"
  type        = map(string)
  default     = {}
}
