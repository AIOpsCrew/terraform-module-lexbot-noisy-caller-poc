#!/usr/bin/env python3
"""
Record audio from mic, send to Lex two ways, compare results.
  Path A: audio -> Lex RecognizeUtterance (direct)
  Path B: audio -> Transcribe -> text -> Lex RecognizeText
"""

import asyncio
import uuid
import json
import base64
import gzip
import time
import subprocess
import numpy as np
from scipy.signal import resample

import pyaudio
import boto3
from amazon_transcribe.client import TranscribeStreamingClient
from amazon_transcribe.handlers import TranscriptResultStreamHandler
from amazon_transcribe.model import TranscriptEvent


def get_tf_output(name):
    result = subprocess.run(
        ["terraform", "output", "-raw", name],
        cwd="terraform",
        capture_output=True, text=True
    )
    if result.returncode != 0:
        raise RuntimeError(f"Failed to read terraform output '{name}': {result.stderr.strip()}")
    return result.stdout.strip()


BOT_ID = get_tf_output("bot_id")
BOT_ALIAS_ID = get_tf_output("bot_alias_id")
LOCALE_ID = get_tf_output("locale_id")
REGION = get_tf_output("aws_region")
RECORD_SECONDS = 5
MIC_RATE = 44100
LEX_RATE = 8000
TRANSCRIBE_RATE = 16000


def decode_lex_header(val):
    raw = base64.b64decode(val)
    try:
        raw = gzip.decompress(raw)
    except gzip.BadGzipFile:
        pass
    try:
        return json.loads(raw)
    except (json.JSONDecodeError, UnicodeDecodeError):
        return raw.decode('utf-8', errors='replace')


def list_mics():
    p = pyaudio.PyAudio()
    print("Available input devices:")
    for i in range(p.get_device_count()):
        info = p.get_device_info_by_index(i)
        if info['maxInputChannels'] > 0:
            print(f"  [{i}] {info['name']} (rate: {int(info['defaultSampleRate'])})")
    default = p.get_default_input_device_info()
    print(f"  Default: [{default['index']}] {default['name']}")
    p.terminate()
    return int(default['defaultSampleRate'])


def record_audio(seconds, rate):
    p = pyaudio.PyAudio()
    stream = p.open(format=pyaudio.paInt16, channels=1, rate=rate,
                    input=True, frames_per_buffer=1024)
    print(f"  Recording {seconds}s at {rate}Hz...")
    frames = []
    for _ in range(int(rate / 1024 * seconds)):
        chunk = stream.read(1024, exception_on_overflow=False)
        frames.append(chunk)
    stream.stop_stream()
    stream.close()
    p.terminate()

    audio = np.frombuffer(b''.join(frames), dtype=np.int16)
    peak = np.max(np.abs(audio))
    rms_val = np.sqrt(np.mean(audio.astype(np.float64) ** 2))
    silent = peak < 500

    print(f"  Recorded {len(audio)/rate:.1f}s | peak: {peak} | rms: {rms_val:.0f} | {'SILENT!' if silent else 'OK'}")
    return audio, rate


def resample_audio(audio, source_rate, target_rate):
    num_samples = int(len(audio) * target_rate / source_rate)
    resampled = resample(audio, num_samples)
    return np.clip(resampled, -32768, 32767).astype(np.int16)


# ---- Path A: Direct to Lex ----

def send_audio_to_lex(client, session_id, pcm_bytes):
    resp = client.recognize_utterance(
        botId=BOT_ID,
        botAliasId=BOT_ALIAS_ID,
        localeId=LOCALE_ID,
        sessionId=session_id,
        requestContentType="audio/lpcm; sample-rate=8000; sample-size-bits=16; channel-count=1; is-big-endian=false",
        inputStream=pcm_bytes,
        responseContentType="text/plain; charset=utf-8",
    )
    result = {}
    if resp.get('inputTranscript'):
        result['transcript'] = decode_lex_header(resp['inputTranscript'])
    if resp.get('interpretations'):
        result['interpretations'] = decode_lex_header(resp['interpretations'])
    if resp.get('messages'):
        result['messages'] = decode_lex_header(resp['messages'])
    if resp.get('sessionState'):
        result['sessionState'] = decode_lex_header(resp['sessionState'])
    return result


# ---- Path B: Transcribe -> Lex Text ----

class TranscriptHandler(TranscriptResultStreamHandler):
    def __init__(self, stream):
        super().__init__(stream)
        self.final_transcript = ""

    async def handle_transcript_event(self, transcript_event: TranscriptEvent):
        for result in transcript_event.transcript.results:
            if not result.is_partial:
                for alt in result.alternatives:
                    self.final_transcript += alt.transcript + " "


async def transcribe_audio(audio_pcm16k):
    """Send audio to Transcribe Streaming, return transcript text."""
    client = TranscribeStreamingClient(region=REGION)

    stream = await client.start_stream_transcription(
        language_code="en-US",
        media_sample_rate_hz=TRANSCRIBE_RATE,
        media_encoding="pcm",
    )

    # Send audio in chunks
    chunk_size = TRANSCRIBE_RATE * 2  # 1 second of 16-bit audio
    audio_bytes = audio_pcm16k.tobytes()

    for i in range(0, len(audio_bytes), chunk_size):
        chunk = audio_bytes[i:i + chunk_size]
        await stream.input_stream.send_audio_event(audio_chunk=chunk)
    await stream.input_stream.end_stream()

    handler = TranscriptHandler(stream.output_stream)
    await handler.handle_events()

    return handler.final_transcript.strip()


def send_text_to_lex(client, session_id, text):
    resp = client.recognize_text(
        botId=BOT_ID,
        botAliasId=BOT_ALIAS_ID,
        localeId=LOCALE_ID,
        sessionId=session_id,
        text=text,
    )
    return resp


# ---- Display helpers ----

def print_lex_result(label, result):
    print(f"\n  [{label}]")
    transcript = result.get('transcript', '(nothing)')
    print(f"    Heard:    {transcript}")

    interps = result.get('interpretations', [])
    if interps:
        top = interps[0]
        name = top.get('intent', {}).get('name', '?')
        score = top.get('nluConfidence', {}).get('score', 0) if top.get('nluConfidence') else 0
        print(f"    Intent:   {name} ({score:.2f})")

    msgs = result.get('messages', [])
    for m in msgs:
        if isinstance(m, dict) and m.get('content'):
            print(f"    Bot says: {m['content']}")

    state = result.get('sessionState', {})
    action = state.get('dialogAction', {}).get('type', '')
    print(f"    State:    {action}")


def print_text_lex_result(label, resp, transcript):
    print(f"\n  [{label}]")
    print(f"    Transcribe heard: {transcript}")

    interps = resp.get('interpretations', [])
    if interps:
        top = interps[0]
        name = top.get('intent', {}).get('name', '?')
        score = top.get('nluConfidence', {}).get('score', 0) if top.get('nluConfidence') else 0
        print(f"    Intent:   {name} ({score:.2f})")

    msgs = resp.get('messages', [])
    for m in msgs:
        if isinstance(m, dict) and m.get('content'):
            print(f"    Bot says: {m['content']}")

    state = resp.get('sessionState', {})
    action = state.get('dialogAction', {}).get('type', '')
    print(f"    State:    {action}")


# ---- Main ----

def main():
    print("=== Lex Audio Test — A/B Comparison ===\n")
    mic_rate = list_mics()
    print()

    session = boto3.Session(region_name=REGION)
    lex_client = session.client('lexv2-runtime')

    session_a = f"path-a-{uuid.uuid4().hex[:8]}"
    session_b = f"path-b-{uuid.uuid4().hex[:8]}"
    print(f"Session A (direct audio): {session_a}")
    print(f"Session B (transcribe):   {session_b}")
    print()
    print("Commands: Enter=record, a=Path A only, b=Path B only, n=new sessions, q=quit")
    print()

    while True:
        cmd = input("> ").strip().lower()
        if cmd == 'q':
            break
        if cmd == 'n':
            session_a = f"path-a-{uuid.uuid4().hex[:8]}"
            session_b = f"path-b-{uuid.uuid4().hex[:8]}"
            print(f"  New sessions: A={session_a} B={session_b}\n")
            continue

        run_a = cmd in ('', 'a')
        run_b = cmd in ('', 'b')

        audio, rate = record_audio(RECORD_SECONDS, mic_rate)

        # Path A: direct audio to Lex
        if run_a:
            pcm_8k = resample_audio(audio, rate, LEX_RATE)
            t0 = time.time()
            try:
                result_a = send_audio_to_lex(lex_client, session_a, pcm_8k.tobytes())
                elapsed_a = time.time() - t0
                print_lex_result(f"Path A — Direct to Lex ({elapsed_a:.1f}s)", result_a)
            except Exception as e:
                print(f"\n  [Path A] Error: {e}")

        # Path B: Transcribe -> Lex text
        if run_b:
            pcm_16k = resample_audio(audio, rate, TRANSCRIBE_RATE)
            t0 = time.time()
            try:
                transcript = asyncio.run(transcribe_audio(pcm_16k))
                elapsed_t = time.time() - t0

                if transcript:
                    t1 = time.time()
                    result_b = send_text_to_lex(lex_client, session_b, transcript)
                    elapsed_l = time.time() - t1
                    print_text_lex_result(
                        f"Path B — Transcribe ({elapsed_t:.1f}s) + Lex text ({elapsed_l:.1f}s)",
                        result_b, transcript)
                else:
                    print(f"\n  [Path B] Transcribe returned nothing ({elapsed_t:.1f}s)")
            except Exception as e:
                print(f"\n  [Path B] Error: {e}")

        print()


if __name__ == '__main__':
    main()
