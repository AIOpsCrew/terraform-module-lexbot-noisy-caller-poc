resource "aws_connect_instance" "noisy_caller_poc" {
  identity_management_type = "CONNECT_MANAGED"
  inbound_calls_enabled    = true
  outbound_calls_enabled   = false
  instance_alias           = var.connect_instance_alias
}

# aws provider 5.76.0 doesn't support lex_v2_bot in aws_connect_bot_association
resource "null_resource" "lex_v2_bot_association" {
  triggers = {
    instance_id  = aws_connect_instance.noisy_caller_poc.id
    bot_id       = aws_lexv2models_bot.noise_sim_bot.id
    bot_alias_id = awscc_lex_bot_alias.noise_sim_bot_alias.bot_alias_id
  }

  provisioner "local-exec" {
    command = <<-EOT
      aws connect associate-bot \
        --instance-id ${aws_connect_instance.noisy_caller_poc.id} \
        --lex-v2-bot "AliasArn=arn:aws:lex:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:bot-alias/${aws_lexv2models_bot.noise_sim_bot.id}/${awscc_lex_bot_alias.noise_sim_bot_alias.bot_alias_id}" \
        --region ${data.aws_region.current.name}
    EOT
  }
}

resource "aws_connect_contact_flow" "noisy_caller_poc" {
  instance_id = aws_connect_instance.noisy_caller_poc.id
  name        = "${var.project_name}-flow"
  description = "Dual-path flow: DTMF menu -> Path A (direct Lex) or Path B (Transcribe-enhanced)"
  type        = "CONTACT_FLOW"

  content = jsonencode({
    Version     = "2019-10-30"
    StartAction = "play-welcome"
    Metadata = {
      entryPointPosition = { x = 20, y = 120 }
      ActionMetadata = {
        "play-welcome"            = { position = { x = 200, y = 120 } }
        "dtmf-menu"               = { position = { x = 480, y = 120 } }
        "get-customer-input"      = { position = { x = 480, y = -120 } }
        "start-media-streaming"   = { position = { x = 800, y = 120 } }
        "path-b-prompt"           = { position = { x = 1080, y = 120 } }
        "path-b-capture-input"    = { position = { x = 1360, y = 120 } }
        "invoke-stream-processor" = { position = { x = 1640, y = 120 } }
        "path-b-error"            = { position = { x = 1640, y = -120 } }
        "stop-media-on-error"     = { position = { x = 1360, y = -120 } }
        "play-path-b-response"    = { position = { x = 1640, y = 400 } }
        "path-b-continue-menu"    = { position = { x = 1360, y = 400 } }
        "stop-media-for-restart"  = { position = { x = 1080, y = 400 } }
        "restart-media-streaming" = { position = { x = 1080, y = 260 } }
        "stop-media-streaming"    = { position = { x = 800, y = 400 } }
        "goodbye-prompt"          = { position = { x = 480, y = 400 } }
        "error-prompt"            = { position = { x = 200, y = 400 } }
        "disconnect"              = { position = { x = 200, y = 600 } }
      }
    }
    Actions = [
      {
        Identifier = "play-welcome"
        Type       = "MessageParticipant"
        Parameters = { Text = "Welcome to the noisy caller proof of concept." }
        Transitions = {
          NextAction = "dtmf-menu"
          Errors     = [{ NextAction = "disconnect", ErrorType = "NoMatchingError" }]
          Conditions = []
        }
      },
      {
        Identifier = "dtmf-menu"
        Type       = "GetParticipantInput"
        Parameters = {
          Text                  = "Press 1 for direct processing, or press 2 for transcribe-enhanced processing."
          InputTimeLimitSeconds = "5"
          StoreInput            = "False"
        }
        Transitions = {
          NextAction = "error-prompt"
          Conditions = [
            { NextAction = "get-customer-input", Condition = { Operator = "Equals", Operands = ["1"] } },
            { NextAction = "start-media-streaming", Condition = { Operator = "Equals", Operands = ["2"] } }
          ]
          Errors = [
            { NextAction = "error-prompt", ErrorType = "NoMatchingError" },
            { NextAction = "error-prompt", ErrorType = "NoMatchingCondition" },
            { NextAction = "dtmf-menu", ErrorType = "InputTimeLimitExceeded" }
          ]
        }
      },
      {
        Identifier = "get-customer-input"
        Type       = "ConnectParticipantWithLexBot"
        Parameters = {
          Text = "How can I help you today?"
          LexV2Bot = {
            AliasArn = "arn:aws:lex:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:bot-alias/${aws_lexv2models_bot.noise_sim_bot.id}/${awscc_lex_bot_alias.noise_sim_bot_alias.bot_alias_id}"
          }
        }
        Transitions = {
          NextAction = "disconnect"
          Conditions = [
            { NextAction = "goodbye-prompt", Condition = { Operator = "Equals", Operands = ["EndCallIntent"] } }
          ]
          Errors = [
            { NextAction = "error-prompt", ErrorType = "NoMatchingError" },
            { NextAction = "error-prompt", ErrorType = "NoMatchingCondition" }
          ]
        }
      },
      {
        Identifier = "start-media-streaming"
        Type       = "UpdateContactMediaStreamingBehavior"
        Parameters = {
          MediaStreamingState = "Enabled"
          MediaStreamType     = "Audio"
          Participants        = [{ ParticipantType = "Customer", MediaDirections = ["From", "To"] }]
        }
        Transitions = { NextAction = "path-b-prompt", Errors = [{ NextAction = "error-prompt", ErrorType = "NoMatchingError" }], Conditions = [] }
      },
      {
        Identifier = "path-b-prompt"
        Type       = "MessageParticipant"
        Parameters = { Text = "You selected transcribe-enhanced processing. Please speak after the tone." }
        Transitions = { NextAction = "path-b-capture-input", Errors = [{ NextAction = "error-prompt", ErrorType = "NoMatchingError" }], Conditions = [] }
      },
      {
        Identifier = "path-b-capture-input"
        Type       = "GetParticipantInput"
        Parameters = { Text = "I'm listening. Please speak now.", InputTimeLimitSeconds = "7", StoreInput = "False" }
        Transitions = {
          NextAction = "invoke-stream-processor"
          Errors = [
            { NextAction = "invoke-stream-processor", ErrorType = "InputTimeLimitExceeded" },
            { NextAction = "error-prompt", ErrorType = "NoMatchingError" },
            { NextAction = "invoke-stream-processor", ErrorType = "NoMatchingCondition" }
          ]
          Conditions = []
        }
      },
      {
        Identifier = "invoke-stream-processor"
        Type       = "InvokeLambdaFunction"
        Parameters = { LambdaFunctionARN = module.transcribe_pipeline.stream_processor_lambda_arn, InvocationTimeLimitSeconds = "8" }
        Transitions = { NextAction = "play-path-b-response", Errors = [{ NextAction = "path-b-error", ErrorType = "NoMatchingError" }], Conditions = [] }
      },
      {
        Identifier = "play-path-b-response"
        Type       = "MessageParticipant"
        Parameters = { Text = "$.External.lambdaResult" }
        Transitions = { NextAction = "path-b-continue-menu", Errors = [{ NextAction = "disconnect", ErrorType = "NoMatchingError" }], Conditions = [] }
      },
      {
        Identifier = "path-b-continue-menu"
        Type       = "GetParticipantInput"
        Parameters = { Text = "Press 1 to continue speaking, or press 2 to end the call.", InputTimeLimitSeconds = "5", StoreInput = "False" }
        Transitions = {
          NextAction = "goodbye-prompt"
          Conditions = [
            { NextAction = "stop-media-for-restart", Condition = { Operator = "Equals", Operands = ["1"] } },
            { NextAction = "stop-media-streaming", Condition = { Operator = "Equals", Operands = ["2"] } }
          ]
          Errors = [
            { NextAction = "stop-media-streaming", ErrorType = "InputTimeLimitExceeded" },
            { NextAction = "stop-media-streaming", ErrorType = "NoMatchingError" },
            { NextAction = "stop-media-streaming", ErrorType = "NoMatchingCondition" }
          ]
        }
      },
      {
        Identifier = "stop-media-for-restart"
        Type       = "UpdateContactMediaStreamingBehavior"
        Parameters = { MediaStreamingState = "Disabled", MediaStreamType = "Audio", Participants = [{ ParticipantType = "Customer", MediaDirections = ["From", "To"] }] }
        Transitions = { NextAction = "restart-media-streaming", Errors = [{ NextAction = "error-prompt", ErrorType = "NoMatchingError" }], Conditions = [] }
      },
      {
        Identifier = "restart-media-streaming"
        Type       = "UpdateContactMediaStreamingBehavior"
        Parameters = {
          MediaStreamingState = "Enabled"
          MediaStreamType     = "Audio"
          Participants        = [{ ParticipantType = "Customer", MediaDirections = ["From", "To"] }]
        }
        Transitions = { NextAction = "path-b-prompt", Errors = [{ NextAction = "error-prompt", ErrorType = "NoMatchingError" }], Conditions = [] }
      },
      {
        Identifier = "stop-media-streaming"
        Type       = "UpdateContactMediaStreamingBehavior"
        Parameters = { MediaStreamingState = "Disabled", MediaStreamType = "Audio", Participants = [{ ParticipantType = "Customer", MediaDirections = ["From", "To"] }] }
        Transitions = { NextAction = "goodbye-prompt", Errors = [{ NextAction = "goodbye-prompt", ErrorType = "NoMatchingError" }], Conditions = [] }
      },
      {
        Identifier = "path-b-error"
        Type       = "MessageParticipant"
        Parameters = { Text = "The transcribe processor encountered an error. Let me try the direct path instead." }
        Transitions = { NextAction = "stop-media-on-error", Errors = [{ NextAction = "disconnect", ErrorType = "NoMatchingError" }], Conditions = [] }
      },
      {
        Identifier = "stop-media-on-error"
        Type       = "UpdateContactMediaStreamingBehavior"
        Parameters = { MediaStreamingState = "Disabled", MediaStreamType = "Audio", Participants = [{ ParticipantType = "Customer", MediaDirections = ["From", "To"] }] }
        Transitions = { NextAction = "get-customer-input", Errors = [{ NextAction = "get-customer-input", ErrorType = "NoMatchingError" }], Conditions = [] }
      },
      {
        Identifier = "goodbye-prompt"
        Type       = "MessageParticipant"
        Parameters = { Text = "Thank you for calling. Goodbye!" }
        Transitions = { NextAction = "disconnect", Errors = [{ NextAction = "disconnect", ErrorType = "NoMatchingError" }], Conditions = [] }
      },
      {
        Identifier = "error-prompt"
        Type       = "MessageParticipant"
        Parameters = { Text = "Sorry, something went wrong. Please try again later." }
        Transitions = { NextAction = "disconnect", Errors = [{ NextAction = "disconnect", ErrorType = "NoMatchingError" }], Conditions = [] }
      },
      {
        Identifier = "disconnect"
        Type       = "DisconnectParticipant"
        Parameters = {}
        Transitions = {}
      }
    ]
  })
}

resource "aws_connect_phone_number" "noisy_caller_poc" {
  target_arn   = aws_connect_instance.noisy_caller_poc.arn
  country_code = var.phone_number_country_code
  type         = var.phone_number_type
  prefix       = var.phone_number_prefix != "" ? var.phone_number_prefix : null

  tags = merge(var.tags, { Name = "${var.project_name}-did" })
}

resource "null_resource" "associate_phone_to_flow" {
  triggers = {
    phone_number_id = aws_connect_phone_number.noisy_caller_poc.id
    contact_flow_id = aws_connect_contact_flow.noisy_caller_poc.contact_flow_id
  }

  provisioner "local-exec" {
    command = <<-EOT
      aws connect associate-phone-number-contact-flow \
        --instance-id ${aws_connect_instance.noisy_caller_poc.id} \
        --phone-number-id ${aws_connect_phone_number.noisy_caller_poc.id} \
        --contact-flow-id ${aws_connect_contact_flow.noisy_caller_poc.contact_flow_id} \
        --region ${data.aws_region.current.name}
    EOT
  }
}
