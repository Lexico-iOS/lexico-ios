"""One test call to Sarvam text to speech. Saves the audio to sarvam_test.wav.

Run:  .venv/bin/python sarvam_tts_test.py
The key is read from the SARVAM_API_KEY environment variable, or from .env next to this file.
"""
import os
from pathlib import Path

from sarvamai import SarvamAI
from sarvamai.play import save

if "SARVAM_API_KEY" not in os.environ:
    env = Path(__file__).with_name(".env")
    for line in env.read_text().splitlines():
        name, _, value = line.partition("=")
        if name.strip() == "SARVAM_API_KEY":
            os.environ["SARVAM_API_KEY"] = value.strip()

client = SarvamAI(api_subscription_key=os.environ["SARVAM_API_KEY"])

response = client.text_to_speech.convert(
    text="Danny is a dog. Danny is a daring dog. Danny likes to dig.",
    language_code="en-IN",
    model="bulbul:v3",
    speaker="priya",
    pace=0.9,
)

out = Path(__file__).with_name("sarvam_test.wav")
save(response, str(out))
print(f"request_id: {response.request_id}")
print(f"saved {out.name} ({out.stat().st_size} bytes)")
