resource "aws_lexv2models_bot" "noise_sim_bot" {
  name = var.project_name
  data_privacy {
    child_directed = false
  }
  idle_session_ttl_in_seconds = var.idle_session_ttl
  role_arn                    = aws_iam_role.lex_service_role.arn
}

resource "aws_lexv2models_bot_locale" "en_us" {
  bot_id                           = aws_lexv2models_bot.noise_sim_bot.id
  bot_version                      = "DRAFT"
  locale_id                        = "en_US"
  n_lu_intent_confidence_threshold = var.nlu_confidence_threshold
  voice_settings {
    voice_id = var.voice_id
    engine   = "neural"
  }
}

# --- Intents ---

resource "aws_lexv2models_intent" "sales_intent" {
  bot_id      = aws_lexv2models_bot.noise_sim_bot.id
  bot_version = "DRAFT"
  locale_id   = "en_US"
  name        = "SalesIntent"

  sample_utterance { utterance = "sales" }
  sample_utterance { utterance = "I want to buy something" }
  sample_utterance { utterance = "I'd like to make a purchase" }
  sample_utterance { utterance = "can I talk to sales" }
  sample_utterance { utterance = "sales department" }
  sample_utterance { utterance = "I want to place an order" }
  sample_utterance { utterance = "new order" }
  sample_utterance { utterance = "pricing" }
  sample_utterance { utterance = "how much does it cost" }
  sample_utterance { utterance = "get a quote" }

  fulfillment_code_hook { enabled = true }
  depends_on = [aws_lexv2models_bot_locale.en_us]
}

resource "aws_lexv2models_intent" "customer_service_intent" {
  bot_id      = aws_lexv2models_bot.noise_sim_bot.id
  bot_version = "DRAFT"
  locale_id   = "en_US"
  name        = "CustomerServiceIntent"

  sample_utterance { utterance = "customer service" }
  sample_utterance { utterance = "I need help" }
  sample_utterance { utterance = "I have a problem" }
  sample_utterance { utterance = "I need support" }
  sample_utterance { utterance = "help me" }
  sample_utterance { utterance = "I have an issue" }
  sample_utterance { utterance = "something is wrong" }
  sample_utterance { utterance = "I need assistance" }
  sample_utterance { utterance = "support" }
  sample_utterance { utterance = "I have a complaint" }
  sample_utterance { utterance = "representative" }

  fulfillment_code_hook { enabled = true }
  depends_on = [aws_lexv2models_bot_locale.en_us]
}

resource "aws_lexv2models_intent" "parts_department_intent" {
  bot_id      = aws_lexv2models_bot.noise_sim_bot.id
  bot_version = "DRAFT"
  locale_id   = "en_US"
  name        = "PartsDepartmentIntent"

  sample_utterance { utterance = "parts" }
  sample_utterance { utterance = "parts department" }
  sample_utterance { utterance = "I need a part" }
  sample_utterance { utterance = "replacement part" }
  sample_utterance { utterance = "spare parts" }
  sample_utterance { utterance = "I need to order a part" }
  sample_utterance { utterance = "parts availability" }
  sample_utterance { utterance = "components" }
  sample_utterance { utterance = "accessories" }
  sample_utterance { utterance = "replacement" }

  fulfillment_code_hook { enabled = true }
  depends_on = [aws_lexv2models_bot_locale.en_us]
}

resource "aws_lexv2models_intent" "my_account_intent" {
  bot_id      = aws_lexv2models_bot.noise_sim_bot.id
  bot_version = "DRAFT"
  locale_id   = "en_US"
  name        = "MyAccountIntent"

  sample_utterance { utterance = "my account" }
  sample_utterance { utterance = "account information" }
  sample_utterance { utterance = "check my account" }
  sample_utterance { utterance = "account balance" }
  sample_utterance { utterance = "billing" }
  sample_utterance { utterance = "my bill" }
  sample_utterance { utterance = "payment" }
  sample_utterance { utterance = "I want to pay my bill" }
  sample_utterance { utterance = "make a payment" }
  sample_utterance { utterance = "update my account" }

  fulfillment_code_hook { enabled = true }
  depends_on = [aws_lexv2models_bot_locale.en_us]
}

resource "aws_lexv2models_intent" "maintenance_intent" {
  bot_id      = aws_lexv2models_bot.noise_sim_bot.id
  bot_version = "DRAFT"
  locale_id   = "en_US"
  name        = "MaintenanceIntent"

  sample_utterance { utterance = "maintenance" }
  sample_utterance { utterance = "maintenance department" }
  sample_utterance { utterance = "I want the maintenance department" }
  sample_utterance { utterance = "I need maintenance" }
  sample_utterance { utterance = "schedule maintenance" }
  sample_utterance { utterance = "repair" }
  sample_utterance { utterance = "I need a repair" }
  sample_utterance { utterance = "something needs fixing" }
  sample_utterance { utterance = "fix something" }
  sample_utterance { utterance = "maintenance request" }
  sample_utterance { utterance = "maintenance ticket" }
  sample_utterance { utterance = "I want to create a maintenance ticket" }
  sample_utterance { utterance = "create a maintenance ticket" }
  sample_utterance { utterance = "submit a maintenance request" }

  fulfillment_code_hook { enabled = true }
  depends_on = [aws_lexv2models_bot_locale.en_us]
}

resource "aws_lexv2models_intent" "lease_information_intent" {
  bot_id      = aws_lexv2models_bot.noise_sim_bot.id
  bot_version = "DRAFT"
  locale_id   = "en_US"
  name        = "LeaseInformationIntent"

  sample_utterance { utterance = "lease information" }
  sample_utterance { utterance = "I need lease information" }
  sample_utterance { utterance = "tell me about my lease" }
  sample_utterance { utterance = "lease details" }
  sample_utterance { utterance = "I have a question about my lease" }
  sample_utterance { utterance = "leasing" }
  sample_utterance { utterance = "lease terms" }
  sample_utterance { utterance = "I want to lease" }
  sample_utterance { utterance = "lease options" }
  sample_utterance { utterance = "renew my lease" }
  sample_utterance { utterance = "when does my lease end" }
  sample_utterance { utterance = "when is my lease ending" }
  sample_utterance { utterance = "lease ending" }
  sample_utterance { utterance = "when is my lease up" }
  sample_utterance { utterance = "how long is left on my lease" }
  sample_utterance { utterance = "lease expiration" }

  fulfillment_code_hook { enabled = true }
  depends_on = [aws_lexv2models_bot_locale.en_us]
}

# --- Build & Deploy ---
# The aws_lexv2models_bot_version resource automatically builds the locale
# via the CreateBotVersion API when the DRAFT locale is in NotBuilt state.
# No null_resource workaround is needed.

resource "aws_lexv2models_bot_version" "noise_sim_bot_version" {
  bot_id      = aws_lexv2models_bot.noise_sim_bot.id
  description = "Version ${timestamp()}"
  locale_specification = {
    "en_US" = { source_bot_version = "DRAFT" }
  }
  lifecycle { create_before_destroy = true }
  depends_on = [
    aws_lexv2models_intent.sales_intent,
    aws_lexv2models_intent.customer_service_intent,
    aws_lexv2models_intent.parts_department_intent,
    aws_lexv2models_intent.my_account_intent,
    aws_lexv2models_intent.maintenance_intent,
    aws_lexv2models_intent.lease_information_intent,
  ]
}

# awscc provider required — aws provider doesn't support Lex V2 bot aliases
resource "awscc_lex_bot_alias" "noise_sim_bot_alias" {
  bot_id         = aws_lexv2models_bot.noise_sim_bot.id
  bot_alias_name = "${var.project_name}-${var.environment}"
  bot_version    = aws_lexv2models_bot_version.noise_sim_bot_version.bot_version

  bot_alias_locale_settings = [{
    locale_id = "en_US"
    bot_alias_locale_setting = {
      enabled = true
      code_hook_specification = {
        lambda_code_hook = {
          code_hook_interface_version = "1.0"
          lambda_arn                  = aws_lambda_function.fulfillment.arn
        }
      }
    }
  }]

  conversation_log_settings = {
    audio_log_settings = [{
      enabled = var.enable_audio_logs
      destination = {
        s3_bucket = {
          s3_bucket_arn = aws_s3_bucket.log_bucket.arn
          log_prefix    = "audio/"
        }
      }
    }]
    text_log_settings = [{
      enabled = true
      destination = {
        cloudwatch = {
          cloudwatch_log_group_arn = aws_cloudwatch_log_group.lex_log_group.arn
          log_prefix               = "text/"
        }
      }
    }]
  }
}
