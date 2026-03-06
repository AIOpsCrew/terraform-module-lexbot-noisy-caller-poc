# ---- Bot ----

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
    voice_id = "Joanna"
    engine   = "neural"
  }
}

# ---- Slot Types ----

resource "aws_lexv2models_slot_type" "issue_type" {
  bot_id      = aws_lexv2models_bot.noise_sim_bot.id
  bot_version = "DRAFT"
  locale_id   = "en_US"
  name        = "IssueType"

  slot_type_values {
    sample_value { value = "billing" }
  }
  slot_type_values {
    sample_value { value = "technical" }
  }
  slot_type_values {
    sample_value { value = "general" }
  }

  value_selection_setting {
    resolution_strategy = "TopResolution"
  }
  depends_on = [aws_lexv2models_bot_locale.en_us]
}

# ---- Intents ----

resource "aws_lexv2models_intent" "greeting_intent" {
  bot_id      = aws_lexv2models_bot.noise_sim_bot.id
  bot_version = "DRAFT"
  locale_id   = "en_US"
  name        = "GreetingIntent"

  sample_utterance { utterance = "hello" }
  sample_utterance { utterance = "hi" }
  sample_utterance { utterance = "good morning" }
  sample_utterance { utterance = "good afternoon" }
  sample_utterance { utterance = "good evening" }
  sample_utterance { utterance = "hey" }
  sample_utterance { utterance = "hi there" }
  sample_utterance { utterance = "howdy" }
  sample_utterance { utterance = "greetings" }
  sample_utterance { utterance = "yo" }

  dialog_code_hook { enabled = true }
  fulfillment_code_hook { enabled = true }
  depends_on = [aws_lexv2models_bot_locale.en_us]
}

resource "aws_lexv2models_intent" "account_lookup_intent" {
  bot_id      = aws_lexv2models_bot.noise_sim_bot.id
  bot_version = "DRAFT"
  locale_id   = "en_US"
  name        = "AccountLookup"

  sample_utterance { utterance = "my account number is {AccountNumber}" }
  sample_utterance { utterance = "looking up account {AccountNumber}" }
  sample_utterance { utterance = "I need help with my account" }
  sample_utterance { utterance = "I have a question about my bill" }
  sample_utterance { utterance = "I need technical support" }

  dialog_code_hook { enabled = true }
  fulfillment_code_hook { enabled = true }
  depends_on = [aws_lexv2models_bot_locale.en_us]
}

resource "aws_lexv2models_intent" "transfer_to_agent_intent" {
  bot_id      = aws_lexv2models_bot.noise_sim_bot.id
  bot_version = "DRAFT"
  locale_id   = "en_US"
  name        = "TransferToAgent"

  sample_utterance { utterance = "I want to talk to a person" }
  sample_utterance { utterance = "agent" }
  sample_utterance { utterance = "representative" }
  sample_utterance { utterance = "talk to someone" }
  sample_utterance { utterance = "human" }
  sample_utterance { utterance = "operator" }
  sample_utterance { utterance = "I need help from a person" }
  sample_utterance { utterance = "can I speak to a representative" }
  sample_utterance { utterance = "get me a human" }
  sample_utterance { utterance = "customer service" }

  dialog_code_hook { enabled = true }
  fulfillment_code_hook { enabled = true }
  depends_on = [aws_lexv2models_bot_locale.en_us]
}

resource "aws_lexv2models_intent" "end_call_intent" {
  bot_id      = aws_lexv2models_bot.noise_sim_bot.id
  bot_version = "DRAFT"
  locale_id   = "en_US"
  name        = "EndCallIntent"

  sample_utterance { utterance = "goodbye" }
  sample_utterance { utterance = "bye" }
  sample_utterance { utterance = "that's all" }
  sample_utterance { utterance = "I'm done" }
  sample_utterance { utterance = "hang up" }
  sample_utterance { utterance = "end call" }
  sample_utterance { utterance = "finished" }
  sample_utterance { utterance = "that's it" }
  sample_utterance { utterance = "I'm good" }
  sample_utterance { utterance = "thank you goodbye" }

  dialog_code_hook { enabled = true }
  fulfillment_code_hook { enabled = true }
  depends_on = [aws_lexv2models_bot_locale.en_us]
}

# ---- Slots (AccountLookup) ----

resource "aws_lexv2models_slot" "account_number_slot" {
  bot_id       = aws_lexv2models_bot.noise_sim_bot.id
  bot_version  = "DRAFT"
  locale_id    = "en_US"
  intent_id    = aws_lexv2models_intent.account_lookup_intent.intent_id
  name         = "AccountNumber"
  slot_type_id = "AMAZON.Number"
  value_elicitation_setting {
    slot_constraint = "Required"
    prompt_specification {
      max_retries                = 3
      allow_interrupt            = true
      message_selection_strategy = "Random"
      message_group {
        message {
          plain_text_message {
            value = "What is your account number?"
          }
        }
      }
    }
  }
}

resource "aws_lexv2models_slot" "caller_name_slot" {
  bot_id       = aws_lexv2models_bot.noise_sim_bot.id
  bot_version  = "DRAFT"
  locale_id    = "en_US"
  intent_id    = aws_lexv2models_intent.account_lookup_intent.intent_id
  name         = "CallerName"
  slot_type_id = "AMAZON.FirstName"
  value_elicitation_setting {
    slot_constraint = "Optional"
    prompt_specification {
      max_retries                = 3
      allow_interrupt            = true
      message_selection_strategy = "Random"
      message_group {
        message {
          plain_text_message {
            value = "What is your first name?"
          }
        }
      }
    }
  }
}

resource "aws_lexv2models_slot" "issue_type_slot" {
  bot_id       = aws_lexv2models_bot.noise_sim_bot.id
  bot_version  = "DRAFT"
  locale_id    = "en_US"
  intent_id    = aws_lexv2models_intent.account_lookup_intent.intent_id
  name         = "IssueType"
  slot_type_id = aws_lexv2models_slot_type.issue_type.slot_type_id
  value_elicitation_setting {
    slot_constraint = "Required"
    prompt_specification {
      max_retries                = 3
      allow_interrupt            = true
      message_selection_strategy = "Random"
      message_group {
        message {
          plain_text_message {
            value = "What is the reason for your call? You can say billing, technical, or general."
          }
        }
      }
    }
  }
}

# ---- Build & Deploy ----
# Lex V2 requires: set slot priorities -> build locale -> create version -> update alias
# Terraform can't do slot priorities or locale builds natively, so we use local-exec.

resource "null_resource" "set_slot_priorities" {
  triggers = {
    account_number_slot_id = aws_lexv2models_slot.account_number_slot.slot_id
    issue_type_slot_id     = aws_lexv2models_slot.issue_type_slot.slot_id
    caller_name_slot_id    = aws_lexv2models_slot.caller_name_slot.slot_id
    intent_updated         = aws_lexv2models_intent.account_lookup_intent.id
  }

  provisioner "local-exec" {
    command = <<-EOT
      aws lexv2-models update-intent \
        --bot-id ${aws_lexv2models_bot.noise_sim_bot.id} \
        --bot-version DRAFT \
        --locale-id en_US \
        --intent-id ${aws_lexv2models_intent.account_lookup_intent.intent_id} \
        --intent-name AccountLookup \
        --slot-priorities '[{"priority":1,"slotId":"${aws_lexv2models_slot.account_number_slot.slot_id}"},{"priority":2,"slotId":"${aws_lexv2models_slot.issue_type_slot.slot_id}"},{"priority":3,"slotId":"${aws_lexv2models_slot.caller_name_slot.slot_id}"}]' \
        --region ${var.aws_region}
    EOT
  }

  depends_on = [
    aws_lexv2models_intent.account_lookup_intent,
    aws_lexv2models_slot.account_number_slot,
    aws_lexv2models_slot.caller_name_slot,
    aws_lexv2models_slot.issue_type_slot
  ]
}

resource "null_resource" "build_bot_locale" {
  triggers = {
    slot_priorities = null_resource.set_slot_priorities.id
  }

  provisioner "local-exec" {
    command = <<-EOT
      aws lexv2-models build-bot-locale \
        --bot-id ${aws_lexv2models_bot.noise_sim_bot.id} \
        --bot-version DRAFT \
        --locale-id en_US \
        --region ${var.aws_region}

      echo "Waiting for locale build..."
      while true; do
        STATUS=$(aws lexv2-models describe-bot-locale \
          --bot-id ${aws_lexv2models_bot.noise_sim_bot.id} \
          --bot-version DRAFT \
          --locale-id en_US \
          --region ${var.aws_region} \
          --query 'botLocaleStatus' --output text)
        echo "  Status: $STATUS"
        if [ "$STATUS" = "Built" ]; then break; fi
        if [ "$STATUS" = "Failed" ]; then
          echo "Build failed!"
          aws lexv2-models describe-bot-locale \
            --bot-id ${aws_lexv2models_bot.noise_sim_bot.id} \
            --bot-version DRAFT \
            --locale-id en_US \
            --region ${var.aws_region} \
            --query 'failureReasons' --output text
          exit 1
        fi
        sleep 5
      done
    EOT
  }

  depends_on = [null_resource.set_slot_priorities]
}

resource "aws_lexv2models_bot_version" "noise_sim_bot_version" {
  bot_id      = aws_lexv2models_bot.noise_sim_bot.id
  description = "Version ${timestamp()}"
  locale_specification = {
    "en_US" = { source_bot_version = "DRAFT" }
  }

  lifecycle { create_before_destroy = true }

  depends_on = [
    null_resource.set_slot_priorities,
    null_resource.build_bot_locale
  ]
}

# Bot alias — uses awscc provider because aws provider doesn't support it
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
