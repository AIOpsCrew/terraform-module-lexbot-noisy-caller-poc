"""
Path B stream processor: KVS -> Transcribe Streaming -> Lex RecognizeText
Called by Connect InvokeLambdaFunction. Must complete within 8 seconds.
"""

import json
import os
import logging
import struct
import time
import asyncio

import boto3

logger = logging.getLogger()
logger.setLevel(os.environ.get("LOG_LEVEL", "INFO"))

LEX_BOT_ID = os.environ["LEX_BOT_ID"]
LEX_BOT_ALIAS_ID = os.environ["LEX_BOT_ALIAS_ID"]
LEX_LOCALE_ID = os.environ.get("LEX_LOCALE_ID", "en_US")
AWS_REGION = os.environ.get("AWS_REGION", "us-east-1")

lex_client = boto3.client("lexv2-runtime", region_name=AWS_REGION)
kvs_client = boto3.client("kinesisvideo", region_name=AWS_REGION)


def handler(event, context):
    logger.info(json.dumps(event, default=str))

    try:
        contact_id = _extract_contact_id(event)
        kvs_stream_arn = _extract_kvs_stream_arn(event)

        pcm_audio = _get_audio_from_kvs(kvs_stream_arn)

        if not pcm_audio or len(pcm_audio) < 1600:
            logger.warning("No meaningful audio captured")
            return _connect_response(
                "I didn't hear anything. Could you please try again?", contact_id
            )

        transcript = asyncio.get_event_loop().run_until_complete(
            _transcribe_audio(pcm_audio)
        )

        if not transcript or not transcript.strip():
            logger.warning("Transcribe returned empty transcript")
            return _connect_response(
                "I couldn't understand what you said. Could you please try again?",
                contact_id,
            )

        logger.info("Transcript: %s", transcript)

        lex_response = _recognize_text(transcript, contact_id)
        intent_name = lex_response.get("sessionState", {}).get("intent", {}).get("name", "Unknown")
        messages = lex_response.get("messages", [])
        lex_text = messages[0]["content"] if messages else ""

        if intent_name == "FallbackIntent":
            response_text = f'Transcribe heard: "{transcript}". No specific department matched. Try saying Sales, Customer Service, Parts Department, or My Account.'
        else:
            intent_label = intent_name.replace("Intent", "").replace("PartsDepartment", "Parts Department").replace("CustomerService", "Customer Service").replace("MyAccount", "My Account")
            response_text = f'Transcribe heard: "{transcript}". Matched intent: {intent_label}.'

        logger.info(json.dumps({
            "path": "B",
            "transcript": transcript,
            "intentName": intent_name,
            "responseText": response_text,
            "contactId": contact_id,
        }))

        return _connect_response(response_text, contact_id)

    except Exception:
        logger.exception("Stream processor error")
        return _connect_response(
            "Sorry, I encountered an error processing your request. Please try again.",
            event.get("Details", {}).get("ContactData", {}).get("ContactId", "unknown"),
        )


def _extract_contact_id(event):
    return event["Details"]["ContactData"]["ContactId"]


def _extract_kvs_stream_arn(event):
    return event["Details"]["ContactData"]["MediaStreams"]["Customer"]["Audio"]["StreamARN"]


def _get_audio_from_kvs(stream_arn):
    """Read recent caller audio from KVS.

    Uses PRODUCER_TIMESTAMP with now-7s lookback to capture the caller's
    speech window. Connect KVS has two tracks (AUDIO_FROM_CUSTOMER and
    AUDIO_TO_CUSTOMER) — only the customer track is extracted.
    """
    from datetime import datetime, timezone, timedelta

    lookback_seconds = int(os.environ.get("KVS_LOOKBACK_SECONDS", "5"))
    read_from = datetime.now(tz=timezone.utc) - timedelta(seconds=lookback_seconds)
    logger.info("KVS reading from: %s (now - %ds)", read_from.isoformat(), lookback_seconds)

    endpoint_response = kvs_client.get_data_endpoint(
        StreamARN=stream_arn, APIName="GET_MEDIA"
    )

    kvm_client = boto3.client(
        "kinesis-video-media",
        region_name=AWS_REGION,
        endpoint_url=endpoint_response["DataEndpoint"],
    )

    media_response = kvm_client.get_media(
        StreamARN=stream_arn,
        StartSelector={
            "StartSelectorType": "PRODUCER_TIMESTAMP",
            "StartTimestamp": read_from,
        },
    )

    payload_stream = media_response["Payload"]
    chunks = []
    total_bytes = 0
    deadline = time.time() + float(os.environ.get("KVS_READ_DEADLINE", "2.0"))
    max_bytes = int(os.environ.get("KVS_MAX_PAYLOAD_BYTES", "120000"))

    while time.time() < deadline:
        chunk = payload_stream.read(32768)
        if not chunk:
            break
        chunks.append(chunk)
        total_bytes += len(chunk)
        if total_bytes > max_bytes:
            break

    mkv_payload = b"".join(chunks)
    logger.info("KVS payload size: %d bytes", len(mkv_payload))

    return _extract_pcm_from_mkv(mkv_payload, customer_track_only=True)


def _extract_pcm_from_mkv(mkv_data, customer_track_only=False):
    """Extract PCM audio from MKV container.

    Connect KVS uses Matroska with 8kHz/16-bit/mono PCM. Two-pass parse:
    pass 1 discovers track names (AUDIO_FROM_CUSTOMER vs AUDIO_TO_CUSTOMER),
    pass 2 extracts SimpleBlock payloads from the customer track only.

    KVS uses 8-byte VINTs for Segment size — the VINT reader must handle
    1-8 byte widths or parsing stops at the Segment header.
    """
    # Pass 1: discover track names
    pos = 0
    data_len = len(mkv_data)
    track_names = {}
    current_track_num = None

    while pos < data_len:
        element_id, id_size = _read_ebml_id(mkv_data, pos)
        if id_size == 0:
            break
        pos += id_size
        element_size, size_size = _read_ebml_size(mkv_data, pos)
        if size_size == 0:
            break
        pos += size_size
        if element_size < 0 or element_size > data_len:
            continue
        if element_id == 0xD7 and element_size == 1:
            current_track_num = mkv_data[pos]
            pos += element_size
        elif element_id == 0x536E and current_track_num is not None:
            if pos + element_size <= data_len:
                track_names[current_track_num] = mkv_data[pos:pos + element_size].decode("utf-8", errors="replace")
            pos += element_size
        elif element_id in (0x1A45DFA3, 0x18538067, 0x1F43B675, 0x1654AE6B, 0xAE, 0xE1):
            pass
        else:
            pos += element_size

    customer_track_num = None
    for tnum, tname in track_names.items():
        if "FROM_CUSTOMER" in tname.upper():
            customer_track_num = tnum
            break
    if customer_track_num is None:
        customer_track_num = 1

    logger.info("Track names: %s. Using track %d for customer audio.",
                json.dumps(track_names), customer_track_num)

    # Pass 2: extract PCM from target track
    pcm_chunks = []
    blocks_by_track = {}
    pos = 0

    while pos < data_len:
        element_id, id_size = _read_ebml_id(mkv_data, pos)
        if id_size == 0:
            break
        pos += id_size
        element_size, size_size = _read_ebml_size(mkv_data, pos)
        if size_size == 0:
            break
        pos += size_size
        if element_size < 0 or element_size > data_len:
            continue

        if element_id in (0xA3, 0xA1):
            if pos + element_size <= data_len and element_size > 4:
                block_data = mkv_data[pos : pos + element_size]
                track_num, vint_size = _read_ebml_vint(block_data, 0)
                header_size = vint_size + 3
                blocks_by_track[track_num] = blocks_by_track.get(track_num, 0) + 1
                if header_size < len(block_data):
                    target = customer_track_num if customer_track_only else None
                    if target is None or track_num == target:
                        pcm_chunks.append(block_data[header_size:])
            pos += element_size
        elif element_id in (0x1A45DFA3, 0x18538067, 0x1F43B675, 0x1654AE6B, 0xAE, 0xE1):
            pass
        elif element_id == 0xE7:
            pos += element_size
        else:
            pos += element_size

    result = b"".join(pcm_chunks)
    logger.info("Extracted %d bytes PCM from %d bytes MKV. Blocks: %s",
                len(result), data_len, json.dumps(blocks_by_track))
    return result


def _read_ebml_id(data, pos):
    if pos >= len(data):
        return 0, 0
    first_byte = data[pos]
    if first_byte & 0x80:
        return first_byte, 1
    elif first_byte & 0x40:
        if pos + 1 >= len(data):
            return 0, 0
        return struct.unpack(">H", data[pos : pos + 2])[0], 2
    elif first_byte & 0x20:
        if pos + 2 >= len(data):
            return 0, 0
        return struct.unpack(">I", b"\x00" + data[pos : pos + 3])[0], 3
    elif first_byte & 0x10:
        if pos + 3 >= len(data):
            return 0, 0
        return struct.unpack(">I", data[pos : pos + 4])[0], 4
    return 0, 0


def _read_ebml_size(data, pos):
    return _read_ebml_vint(data, pos)


def _read_ebml_vint(data, pos):
    """Read EBML variable-length integer (1-8 bytes).
    KVS uses 8-byte VINTs for Segment's unknown/infinite size marker.
    """
    if pos >= len(data):
        return 0, 0
    first_byte = data[pos]
    for width in range(1, 9):
        mask = 0x80 >> (width - 1)
        if first_byte & mask:
            if pos + width > len(data):
                return 0, 0
            val = first_byte & (mask - 1)
            for i in range(1, width):
                val = (val << 8) | data[pos + i]
            max_val = (1 << (7 * width)) - 1
            if val == max_val:
                return -1, width
            return val, width
    return 0, 0


async def _transcribe_audio(pcm_audio):
    """Transcribe 8kHz/16-bit PCM via amazon-transcribe streaming SDK."""
    from amazon_transcribe.client import TranscribeStreamingClient
    from amazon_transcribe.handlers import TranscriptResultStreamHandler
    from amazon_transcribe.model import TranscriptEvent

    transcript_parts = []

    class Handler(TranscriptResultStreamHandler):
        async def handle_transcript_event(self, transcript_event: TranscriptEvent):
            for result in transcript_event.transcript.results:
                if not result.is_partial:
                    for alt in result.alternatives:
                        transcript_parts.append(alt.transcript)

    client = TranscribeStreamingClient(region=AWS_REGION)
    stream = await client.start_stream_transcription(
        language_code="en-US",
        media_sample_rate_hz=8000,
        media_encoding="pcm",
    )

    chunk_size = 3200
    for i in range(0, len(pcm_audio), chunk_size):
        await stream.input_stream.send_audio_event(
            audio_chunk=pcm_audio[i : i + chunk_size]
        )
    await stream.input_stream.end_stream()

    handler = Handler(stream.output_stream)
    await handler.handle_events()
    return " ".join(transcript_parts)


def _recognize_text(transcript, session_id):
    response = lex_client.recognize_text(
        botId=LEX_BOT_ID,
        botAliasId=LEX_BOT_ALIAS_ID,
        localeId=LEX_LOCALE_ID,
        sessionId=session_id,
        text=transcript,
    )
    logger.info("Lex response: %s", json.dumps(response, default=str))
    return response


def _connect_response(message_text, contact_id):
    return {
        "lambdaResult": message_text,
        "transcript": message_text,
        "contactId": contact_id,
    }
