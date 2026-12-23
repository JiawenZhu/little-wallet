#!/usr/bin/env python3
"""Synthesize master commercial narration for Little Wallet Hackathon Demo (v2, Strictly Under 3 Minutes at unhurried natural pace).

Uses Google Gemini 3.8 Flash TTS with Autonoe voice (warm, relaxed, conversational),
pacing to stay within API rate limits, FFmpeg broadcast loudnorm mastering,
and ambient BGM ducking.
"""

import os
import sys
import json
import base64
import urllib.request
import subprocess
import time
import argparse

def get_api_key():
    if os.environ.get("GEMINI_API_KEY"):
        return os.environ["GEMINI_API_KEY"]
    for env_path in [
        "/Users/jiawenzhu/Developer/restage-design/hackathon-video/.env",
        "/Users/jiawenzhu/Developer/3D Craft/.env",
        "/Users/jiawenzhu/Developer/careervivid/.env"
    ]:
        if os.path.exists(env_path):
            with open(env_path) as f:
                for line in f:
                    if line.startswith("GEMINI_API_KEY="):
                        return line.split("=", 1)[1].strip().strip('"').strip("'")
    raise RuntimeError("GEMINI_API_KEY not found in environment or config files")

ROOT_DIR = "/Users/jiawenzhu/Developer/Little Wallet/commercial-video"
AUDIO_DIR = os.path.join(ROOT_DIR, "audio")
V2_STEMS_DIR = os.path.join(AUDIO_DIR, "v2_stems_tight")
BGM_PATH = "/Users/jiawenzhu/Developer/restage-design/hackathon-video/bgm.mp3"

os.makedirs(V2_STEMS_DIR, exist_ok=True)
os.makedirs(AUDIO_DIR, exist_ok=True)

# 8 Tightened Beats: keeps every feature & anchor phrase, trimmed to naturally finish in ~2:40 at unhurried speed
DEMO_BEATS = [
    {
        "id": "01_problem",
        "title": "The Real Problem",
        "style": "conversational, empathetic, relatable, warm, humorous observation",
        "pause_after": 0.5,
        "text": "Splitting dinner, sharing groceries with roommates, keeping track of who paid for what… it shouldn't feel like a second job. You put down your card, David says 'Just request me on Venmo so I don't forget', and Anna swears she'll pay you back later—then completely forgets. Now you're left searching usernames, or drafting awkward texts trying not to sound petty over twenty bucks. But what happens when you put AI behind the wheel of PayPal?"
    },
    {
        "id": "02_intro",
        "title": "Meet Little Wallet",
        "style": "cheerful, smiling, friendly, confident, delighted product reveal",
        "pause_after": 0.5,
        "text": "Meet Little Wallet. 'Hey, I covered dinner tonight—I'll just drop the link in our chat.' Tap with Apple Pay, and a Shortcut drops the purchase straight into your wallet. Or tap 'Say it' and speak: 'Trader Joe's, twenty-one sixty-five, groceries.' Done. And when you've got a paper receipt? Don't post a blurry photo. Just snap a picture. Little Wallet's vision model reads every line item, calculates exact tax and tip, and lets you assign items with a tap."
    },
    {
        "id": "03_organized",
        "title": "Your Money, Organized",
        "style": "smooth, articulate, relaxed, engaging walkthrough",
        "pause_after": 0.5,
        "text": "Everything you spend organizes into categories with your own emoji. Swipe between months to see where your money went. For recurring apartment bills—like rent or Wi-Fi—set them to repeat once, and they populate automatically. And when it's time to report, export a clean PDF in your favorite colors, with all your receipts attached."
    },
    {
        "id": "04_settle_up",
        "title": "Getting Paid Back",
        "style": "upbeat, witty, celebrating frictionless peer-to-peer links",
        "pause_after": 0.5,
        "text": "Now, the part where group chats usually go to die: actually getting paid back. Open any payment, tap Split the bill, and split it evenly or by item, down to the cent. Then tap Send links. Your friends don't even need the app installed. They just open their link in Safari, see only their share, and pay with PayPal or Venmo in one tap. The money goes straight to you."
    },
    {
        "id": "05_paid_moment",
        "title": "The Paid Moment",
        "style": "clever, impressed, highlighting the live webhook magic with a smile",
        "pause_after": 0.6,
        "text": "And here's our favorite little detail. The exact second Anna taps pay on her phone, PayPal notifies our server, and her status flips from waiting to paid, live on your screen. No manual checks. No guessing."
    },
    {
        "id": "06_penny",
        "title": "Meet Penny",
        "style": "smart, warm, reassuring, authoritative AI assistant with safety guardrails",
        "pause_after": 0.5,
        "text": "Then there's Penny, your on-device AI financial agent. Ask Penny: 'How much did I spend on groceries this month?' and Penny answers from your real payments, not a guess. And for awkward money moments, Penny handles it so you don't have to be the bad guy. If a friend forgets to pay? Penny drafts an official PayPal invoice. Overcharged someone? Penny prepares an instant PayPal refund. Paying back your roommates? Penny lines up a PayPal payout. Every action requires your confirmation—nothing moves without your approval."
    },
    {
        "id": "07_paypal",
        "title": "Built on PayPal",
        "style": "solid, confident, engineering-grade hackathon overview",
        "pause_after": 0.5,
        "text": "Under the hood, Little Wallet brings the PayPal platform directly into native iOS: Orders v2, Invoicing, Payouts, and real-time webhooks on our Render backend. It's live today in the PayPal sandbox."
    },
    {
        "id": "08_signoff",
        "title": "Sign-Off",
        "style": "warm, punchy, memorable, inspiring hackathon conclusion",
        "pause_after": 0.8,
        "text": "No awkward texts. No spreadsheets. No chasing your friends. Little Wallet. Build what's next with PayPal and AI."
    }
]

def find_audio(obj):
    if isinstance(obj, dict):
        for k, v in obj.items():
            if k in ("data", "audio_content", "audioContent") and isinstance(v, str) and len(v) > 200:
                return v
            res = find_audio(v)
            if res: return res
    elif isinstance(obj, list):
        for item in obj:
            res = find_audio(item)
            if res: return res
    return None

def synthesize_clip(api_key, voice, text, style, dest_path, retries=6):
    payload = {
        "model": "gemini-3.8-flash-tts",
        "input": [{
            "type": "user_input",
            "content": [{
                "type": "text",
                "text": text,
                "annotations": [{
                    "type": "speech_metadata",
                    "style": style
                }]
            }]
        }],
        "response_format": {"type": "audio"},
        "generation_config": {
            "speech_config": [
                {"voice": voice}
            ]
        }
    }
    
    data_bytes = json.dumps(payload).encode("utf-8")
    url = f"https://generativelanguage.googleapis.com/v1beta/interactions?key={api_key}"
    
    for attempt in range(retries):
        try:
            req = urllib.request.Request(url, data=data_bytes, headers={"Content-Type": "application/json"})
            with urllib.request.urlopen(req) as resp:
                result = json.loads(resp.read().decode("utf-8"))
                b64 = find_audio(result)
                if b64:
                    with open(dest_path, "wb") as f:
                        f.write(base64.b64decode(b64))
                    return True
        except urllib.error.HTTPError as e:
            if e.code == 429:
                print(f"   ⏳ [429 Rate Limit] Pacing required. Waiting 28s (attempt {attempt+1}/{retries})...")
                time.sleep(28)
                continue
            print(f"   [Attempt {attempt+1}] HTTP Error: {e}")
            time.sleep(5)
        except Exception as e:
            print(f"   [Attempt {attempt+1}] Error: {e}")
            time.sleep(5)
    return False

def build_full_audio(voice="Autonoe"):
    api_key = get_api_key()
    print("==================================================================")
    print(f"🎙️  Synthesizing Demo Audio with Gemini 3.8 Flash TTS ({voice})")
    print("   Pacing: unhurried, natural speed. Target duration: ~2:40 - 2:45")
    print("==================================================================")
    
    stem_files = []
    voice_dir = os.path.join(V2_STEMS_DIR, voice.lower())
    os.makedirs(voice_dir, exist_ok=True)
    
    for i, beat in enumerate(DEMO_BEATS):
        beat_id = beat["id"]
        raw_wav = os.path.join(voice_dir, f"{str(i+1).zfill(2)}_{beat_id}.wav")
        norm_wav = os.path.join(voice_dir, f"{str(i+1).zfill(2)}_{beat_id}_norm.wav")
        pause_wav = os.path.join(voice_dir, f"{str(i+1).zfill(2)}_{beat_id}_pause.wav")
        
        print(f"\n▶️  [Beat {i+1}/{len(DEMO_BEATS)}] {beat['title']} ({beat_id})")
        if not os.path.exists(raw_wav) or os.path.getsize(raw_wav) < 1000:
            print(f"   \"{beat['text'][:65]}...\"")
            ok = synthesize_clip(api_key, voice, beat["text"], beat["style"], raw_wav)
            if not ok:
                raise RuntimeError(f"Failed to synthesize beat {beat_id}")
            print(f"   ✅ Synthesized ({os.path.getsize(raw_wav) // 1024} KB)")
            if i < len(DEMO_BEATS) - 1:
                print("   ⏳ Pacing 21s before next beat to stay comfortably within API quota...")
                time.sleep(21)
        else:
            print("   ⚡ Using cached raw audio.")
            
        # Loudnorm mastering for individual clip
        subprocess.run([
            "ffmpeg", "-y", "-v", "error", "-i", raw_wav,
            "-af", "highpass=f=75,loudnorm=I=-17:TP=-1.5:LRA=11,aresample=48000",
            "-ac", "1", "-ar", "48000", norm_wav
        ], check=True)
        stem_files.append(norm_wav)
        
        # Pause silence generator
        pause_dur = beat.get("pause_after", 0.5)
        subprocess.run([
            "ffmpeg", "-y", "-v", "error", "-f", "lavfi",
            "-i", f"anullsrc=r=48000:cl=mono", "-t", str(pause_dur),
            pause_wav
        ], check=True)
        stem_files.append(pause_wav)

    # Concat all stems
    concat_list_path = os.path.join(voice_dir, "concat_list.txt")
    with open(concat_list_path, "w") as f:
        for p in stem_files:
            f.write(f"file '{p}'\n")
            
    master_wav = os.path.join(AUDIO_DIR, "little_wallet_v2_autonoe_master.wav")
    master_mp3 = os.path.join(AUDIO_DIR, "little_wallet_v2_autonoe_master.mp3")
    
    print("\n🎛️  Concatenating Voiceover Master Track (100% Original Unhurried Pace)...")
    subprocess.run([
        "ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0",
        "-i", concat_list_path, "-c:a", "pcm_s16le", master_wav
    ], check=True)
    subprocess.run([
        "ffmpeg", "-y", "-v", "error", "-i", master_wav,
        "-b:a", "192k", master_mp3
    ], check=True)
    
    dur_str = subprocess.check_output([
        "ffprobe", "-v", "error", "-show_entries", "format=duration",
        "-of", "default=noprint_wrappers=1:nokey=1", master_wav
    ]).decode().strip()
    total_dur = float(dur_str)
    print(f"   ✅ Natural Voiceover Master: {total_dur:.1f}s ({total_dur/60:.2f} min) -> {master_mp3}")
    
    # Mix with BGM directly to little_wallet_v2_autonoe_with_bgm.mp3
    master_mix_mp3 = os.path.join(AUDIO_DIR, "little_wallet_v2_autonoe_with_bgm.mp3")
    if os.path.exists(BGM_PATH):
        print("\n🎵 Mixing with Ambient BGM (Smart Ducking)...")
        # Ducking BGM to 0.035 volume (-28 dB), fade-in 1.5s, fade-out 3s at tail
        filter_str = f"[1:a]volume=0.035,afade=t=in:st=0:d=1.5,afade=t=out:st={max(0, total_dur - 3)}:d=3[bgm];[0:a][bgm]amix=inputs=2:duration=first:dropout_transition=2[out]"
        subprocess.run([
            "ffmpeg", "-y", "-v", "error", "-i", master_wav,
            "-stream_loop", "-1", "-i", BGM_PATH,
            "-filter_complex", filter_str, "-map", "[out]",
            "-b:a", "192k", master_mix_mp3
        ], check=True)
        print(f"   ✅ Broadcast Master with BGM: -> {master_mix_mp3}")
        
    print("\n🎉 Audio Production Successfully Completed!")
    return master_mp3, master_mix_mp3

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Little Wallet Demo Audio Generator")
    parser.add_argument("--voice", default="Autonoe", help="Voice persona")
    args = parser.parse_args()
    build_full_audio(args.voice)
