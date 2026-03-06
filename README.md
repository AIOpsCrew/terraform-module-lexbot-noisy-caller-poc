# Lex Noise Simulation PoC

## Problem

When callers reach an Amazon Connect contact flow backed by Amazon Lex, background noise on the caller's end (traffic, music, crowds) degrades Lex's built-in speech-to-text accuracy. The bot mis-transcribes utterances, matches wrong intents, or falls back repeatedly — leading to frustrated callers and unnecessary agent transfers.

Lex V2's `RecognizeUtterance` API does its own STT internally and provides no hooks for noise filtering before transcription. Lowering the NLU confidence threshold helps marginally but doesn't fix the root cause.

## Solution

This project deploys a Lex V2 bot with a Lambda fulfillment backend and provides a test harness that compares two audio processing paths side-by-side:

| | Path A — Direct Audio | Path B — Transcribe Pre-processor |
|---|---|---|
| **Flow** | Mic -> 8kHz PCM -> Lex `RecognizeUtterance` | Mic -> 16kHz PCM -> Amazon Transcribe Streaming -> text -> Lex `RecognizeText` |
| **STT Engine** | Lex built-in | Amazon Transcribe |
| **Noise Handling** | Limited | Better — Transcribe is tuned for noisy telephony audio |
| **Latency** | Single hop | Two hops (~200-500ms added for Transcribe) |
| **Connect Integration** | Native | Caller -> Connect -> Kinesis Video Stream -> Lambda -> Transcribe -> Lex |

Path B consistently produces better transcription accuracy in noisy environments because Amazon Transcribe's models are specifically trained on telephony audio with background noise.

## Architecture

```
terraform/
  main.tf           # AWS + AWSCC providers
  variables.tf      # Configurable thresholds, names, region
  iam.tf            # Lex service role, Lambda execution role
  lex.tf            # Bot, locale, intents, slots, build/deploy
  lambda.tf         # Fulfillment function + Lex invoke permission
  cloudwatch.tf     # Log groups, metric filters, dashboard
  s3.tf             # Audio/text log bucket with lifecycle
  outputs.tf        # Bot ID, alias ID, Lambda name, bucket
  lambda/fulfillment/
    handler.py      # Lambda handler (DialogCodeHook + FulfillmentCodeHook)

record_and_send.py  # A/B comparison test script
```

### Bot Design

- **GreetingIntent** — "hello", "hi", "good morning", etc.
- **AccountLookup** — Collects AccountNumber (required, 6-10 digits), IssueType (billing/technical/general), CallerName (optional)
- **TransferToAgent** — "talk to a person", "agent", "representative"
- **EndCallIntent** — "goodbye", "bye", "I'm done"
- **FallbackIntent** — After 2 consecutive fallbacks, auto-transfers to agent

The Lambda handler validates slots during `DialogCodeHook` (AccountLookup only) and returns final responses during `FulfillmentCodeHook`. All other intents delegate back to Lex during dialog and close with a message on fulfillment.

## Prerequisites

- Terraform >= 1.5
- AWS CLI configured with credentials that can manage Lex, Lambda, IAM, S3, CloudWatch
- Python 3.10+
- A working microphone (for the test script)

## Deploy

```bash
cd terraform
terraform init
terraform apply
```

**Important notes:**

- The `awscc` provider is required because the AWS provider doesn't support Lex V2 bot aliases.
- Slot priorities and locale builds are handled via `null_resource` + `local-exec` (Terraform doesn't support these natively for Lex V2).
- The NLU confidence threshold defaults to **0.40** (Lex default is 0.75). Lower values make the bot more tolerant of noisy/garbled input.

After apply, note the outputs:
```
bot_id           = "..."
bot_alias_id     = "..."
locale_id        = "en_US"
lambda_function_name = "noise-sim-fulfillment"
s3_log_bucket    = "lex-noise-sim-logs-..."
```

## Test

### Quick text test (no audio)

```bash
aws lexv2-runtime recognize-text \
  --bot-id $(terraform -chdir=terraform output -raw bot_id) \
  --bot-alias-id $(terraform -chdir=terraform output -raw bot_alias_id) \
  --locale-id en_US \
  --session-id test-001 \
  --text "hello" \
  --region us-east-1
```

### A/B audio comparison

```bash
python3 -m venv venv
source venv/bin/activate
pip install boto3 pyaudio numpy scipy amazon-transcribe

# Bot config is read automatically from terraform output
python3 record_and_send.py
```

Commands in the test script:
- **Enter** — Record audio and run both paths
- **a** — Path A only (direct audio to Lex)
- **b** — Path B only (Transcribe -> Lex text)
- **n** — Start new sessions
- **q** — Quit

The script records 5 seconds of audio, prints mic diagnostics (peak amplitude, RMS, silence detection), and shows the results from each path including intent, confidence score, bot response, and latency.

### What to test

1. **Quiet room** — Say "hello" or "I need help with my account". Both paths should work well.
2. **Music playing** — Play music near the mic while speaking. Path B should maintain accuracy while Path A degrades.
3. **Crowd noise** — Simulate a noisy environment. Watch how fallback counts and agent transfers differ between paths.
4. **Slot filling** — Try the AccountLookup flow ("I need help with my account" -> provide account number -> select issue type). Noise impacts slot capture especially hard.

## Connect Integration (Production Path)

In a production Amazon Connect deployment, Path B would be implemented as:

```
Caller -> Connect -> Kinesis Video Stream -> Lambda (real-time) -> Transcribe Streaming -> Lex RecognizeText
```

The Connect contact flow would invoke a Lambda function that:
1. Reads the caller's audio from the Kinesis Video Stream
2. Streams it to Amazon Transcribe
3. Sends the resulting text to Lex via `RecognizeText`
4. Returns the Lex response back to the contact flow

This adds approximately 200-500ms of latency per turn compared to Lex's native audio handling, but dramatically improves accuracy in noisy caller environments.

## Monitoring

A CloudWatch dashboard (`noise-sim-dev`) tracks:
- **FallbackCount** — Unrecognized utterances
- **AgentTransferCount** — Escalations to human agents
- **RetryCount** — Slot validation retries

Audio logs are stored in S3 (30 days -> Standard-IA, 90 days -> deleted). Text conversation logs go to CloudWatch Logs with 30-day retention.
