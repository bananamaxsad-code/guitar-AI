---
name: guitar-ai-coach
description: Load when changing Guitar AI local voice coaching, spoken feedback, coaching priority or microphone playback masking.
metadata:
  user-invocable: "false"
---

# Guitar AI Coach

- The MVP coach is local Text-to-Speech plus rule-based feedback. Do not embed an OpenAI secret in the Flutter client.
- Give feedback between attempts, throttle repeated speech and prioritize blocked analysis over minor technique comments.
- Mask known TTS playback from guitar analysis and recommend headphones when needed.
- Never invent an error when camera or microphone confidence is insufficient. Offer an audio-only path when camera is unavailable.
- The optional Supabase Edge Function exchanges text and aggregate counts with the server. Keep it opt-in and distinguish local validation from live deployment.
