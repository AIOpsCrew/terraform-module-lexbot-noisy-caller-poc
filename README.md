# Noisy Caller PoC

Improves IVR intent recognition accuracy in noisy caller environments by routing audio through Amazon Transcribe Streaming before Lex NLU, rather than relying on Lex's built-in speech-to-text.

## Repository Structure

```
modules/transcribe-pipeline/   # Reusable module — add Transcribe-enhanced processing to your existing Connect + Lex setup
demo/                          # Full PoC — creates Connect, Lex bot, contact flow, and phone number from scratch
```

## Transcribe Pipeline Module

The module deploys everything needed to add Transcribe-enhanced intent recognition to an **existing** Amazon Connect instance and Lex V2 bot:

- KVS media streaming configuration on the Connect instance
- Stream processor Lambda (KVS → Transcribe Streaming → Lex RecognizeText)
- Lambda layer with the `amazon-transcribe` SDK
- IAM role with least-privilege permissions
- CloudWatch log group

### Usage

```hcl
module "transcribe_pipeline" {
  source = "git@github.com:your-org/terraform-module-lexbot-noisy-caller-poc.git//modules/transcribe-pipeline"

  project_name         = "my-contact-center"
  connect_instance_id  = "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
  connect_instance_arn = "arn:aws:connect:us-east-1:123456789012:instance/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
  lex_bot_id           = "XXXXXXXXXX"
  lex_bot_alias_id     = "YYYYYYYYYY"
}
```

Then reference `module.transcribe_pipeline.stream_processor_lambda_arn` in your Connect contact flow's `InvokeLambdaFunction` action.

### Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.5 |
| aws | >= 5.34 |

No `awscc` provider needed — the module uses only the `aws` provider.

### Inputs

| Name | Description | Default |
|------|-------------|---------|
| `project_name` | Name prefix for all resources | — (required) |
| `environment` | Deployment environment | `dev` |
| `connect_instance_id` | Existing Connect instance ID | — (required) |
| `connect_instance_arn` | Existing Connect instance ARN | — (required) |
| `lex_bot_id` | Existing Lex V2 bot ID | — (required) |
| `lex_bot_alias_id` | Existing Lex V2 bot alias ID | — (required) |
| `lex_locale_id` | Lex locale | `en_US` |
| `kvs_retention_hours` | KVS stream retention | `1` |
| `kvs_lookback_seconds` | How far back to read audio from KVS | `5` |
| `kvs_read_deadline_seconds` | Max seconds spent reading from KVS | `2.0` |
| `kvs_max_payload_bytes` | Max MKV payload bytes to read | `120000` |
| `stream_processor_lambda_timeout` | Lambda timeout (Connect hard limit is 8s) | `8` |
| `stream_processor_lambda_memory` | Lambda memory (MB) | `512` |
| `log_retention_days` | CloudWatch log retention | `30` |
| `tags` | Tags for all taggable resources | `{}` |

### Outputs

| Name | Description |
|------|-------------|
| `stream_processor_lambda_arn` | Lambda ARN for use in Connect contact flow |
| `stream_processor_lambda_name` | Lambda function name |
| `stream_processor_log_group` | CloudWatch log group name |

### How it works

1. Connect enables KVS media streaming, capturing caller audio
2. Connect invokes the stream processor Lambda (8s timeout)
3. Lambda reads recent audio from KVS via `GetMedia` (configurable lookback window)
4. Lambda parses the MKV container and extracts PCM from the customer audio track
5. PCM is streamed to Amazon Transcribe Streaming for high-accuracy transcription
6. The transcript is sent to Lex `RecognizeText` for intent matching
7. The matched intent and response are returned to Connect

### Audio capture tuning

The stream processor Lambda must complete within Connect's 8-second hard limit. Three configurable parameters control the audio capture window:

- **`kvs_lookback_seconds`** — How far back in the KVS stream to start reading. Longer captures more speech but reads more data.
- **`kvs_read_deadline_seconds`** — Max time spent reading from KVS. Must leave enough headroom for Transcribe (~2s) and Lex (~0.5s).
- **`kvs_max_payload_bytes`** — Caps the MKV payload size. At 8kHz/16-bit mono, 160KB yields roughly 4-5 seconds of customer audio after MKV overhead and dual-track filtering.

These are passed as Lambda environment variables and can be adjusted via `terraform apply` without code changes.

### Multi-utterance calls

When using Path B for multiple utterances in the same call, the Connect contact flow **must stop and restart media streaming** between each round. This gives each Lambda invocation a fresh KVS stream with a new `StartFragmentNumber`. Without the restart, subsequent invocations read from a continuously growing stream where the caller's speech may fall outside the lookback window.

The demo contact flow implements this pattern — see `stop-media-for-restart` → `restart-media-streaming` in `demo/connect.tf`.

## Demo

The `demo/` directory deploys a complete end-to-end PoC with an A/B comparison:

- **Path A** — Direct Lex (built-in STT + NLU)
- **Path B** — Transcribe-enhanced (uses the module above)
- DTMF menu to switch between paths
- CloudWatch dashboard comparing fallback rates
- 7 intents: Sales, Customer Service, Parts Department, My Account, Maintenance, Lease Information, and FallbackIntent

See `demo/` for deployment instructions.

## Deliverables

- **[Architecture Diagram](architecture.drawio)** — Open in [draw.io](https://app.diagrams.net/) for the full AWS architecture
- **[Client Presentation](presentation.html)** — Open in any browser; covers the problem, solution, and architecture (use arrow keys to navigate)

## Known Terraform Limitations

**Connect Lex V2 bot association** — The `aws_connect_bot_association` resource does not support Lex V2 bots ([GitHub #30869](https://github.com/hashicorp/terraform-provider-aws/issues/30869), open since April 2023). The demo uses a `null_resource` with `aws connect associate-bot` via CLI as a workaround. This requires the AWS CLI to be available on the machine running `terraform apply`.

The Lex V2 bot locale build is handled natively — the `aws_lexv2models_bot_version` resource's `CreateBotVersion` API automatically builds the locale when creating a version from DRAFT. No CLI workaround is needed for this.

## Architecture

```
Caller -> Connect -> DTMF Menu
  "1" -> Lex V2 (built-in STT + NLU) -> fulfillment Lambda -> response
  "2" -> KVS media streaming -> stream-processor Lambda
           -> KVS GetMedia (customer track only)
           -> Transcribe Streaming
           -> Lex RecognizeText
           -> response played back to caller
```
