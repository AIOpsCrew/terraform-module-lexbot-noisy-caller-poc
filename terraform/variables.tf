variable "project_name" {
  default = "noise-sim"
}

variable "environment" {
  default = "dev"
}

variable "aws_region" {
  default = "us-east-1"
}

variable "nlu_confidence_threshold" {
  description = "Lower = more tolerant of noisy input (default 0.40, Lex default is 0.75)"
  default     = 0.40
}

variable "idle_session_ttl" {
  default = 300
}

variable "max_retry_attempts" {
  default = 3
}

variable "enable_audio_logs" {
  default = true
}

variable "s3_log_bucket_name" {
  description = "Auto-generated if empty"
  default     = ""
}

variable "lambda_timeout" {
  default = 30
}

variable "lambda_memory" {
  default = 256
}
