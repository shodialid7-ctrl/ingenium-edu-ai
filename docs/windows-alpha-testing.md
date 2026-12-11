# Windows Alpha acceptance checklist

Target: Windows 10/11 x64, portable unsigned Release bundle. Do not call this a production installer. Record the build commit and Windows version in the test results.

## Gate 1 — Build
- [ ] Flutter analysis and tests pass for the build commit.
- [ ] Windows release build succeeds; executable, Flutter DLL, data directory and Whisper DLL are present.
- [ ] Download and extract the entire `ingenium-windows-alpha` artifact; keep all files together.

## Gate 2 — Physical Windows PC

### Minimum hardware matrix (not yet validated)
- [ ] Windows 10 22H2 x64, 4 GB system RAM, integrated graphics, 2-core CPU: core study, files, review, exam, persistence and backup.
- [ ] Windows 11 x64, 4 GB system RAM, integrated graphics: same core tests (on supported OS hardware).
- [ ] Windows 10 and 11 x64, 8 GB RAM: small quantized local AI model with a separate CPU-only loopback engine; record exact model, context, latency and peak combined RAM. Avoid assuming all models fit.
- [ ] Optional dedicated GPU: verify acceleration through a compatible external inference engine, not required for app startup or study.
- [ ] Start with no AI engine, API key, model or Internet; verify study remains available and no model loads automatically.
- [ ] On the 4 GB profiles record idle/peak application RAM, total system RAM, CPU, startup time, responsiveness during document import, and repeated use; record any paging or crashes.
- [ ] Test a small Whisper model on CPU independently from the local language model; record peak RAM and transcription latency.

### Functional checks
- [ ] Launch on a standard user account; no administrator privileges needed.
- [ ] Open all six sections: AI, Study, Review, Exam, Files, Stats.
- [ ] Resize window and test the navigation breakpoint at 800 logical pixels.
- [ ] Switch RU, UZ, EN and light/dark themes; restart and verify settings.
- [ ] Import sample cards, complete reviews and exams, verify statistics and restart persistence.
- [ ] Open supported sample documents, including PDF, without uploading them.
- [ ] Export and restore a study backup; confirm keys and chats are excluded.
- [ ] Disconnect Internet: repeat core study actions.
- [ ] Load a trusted multilingual Whisper GGML .bin model from disk; transcribe a sample WAV and record microphone audio offline. Check that missing model or denied microphone permission produces a recoverable error.
- [ ] Test text-to-speech with an installed matching Windows voice.
- [ ] Test optional local AI with a separately running loopback engine; test unavailable-engine handling.
- [ ] Verify optional cloud AI is opt-in and keys are not exposed.
- [ ] Check CPU, RAM, UI responsiveness and crashes during ordinary use and transcription.

## Gate 3 — Distribution
- [ ] Record failures and fix blockers before publishing.
- [ ] Keep the portable bundle intact; do not distribute the EXE alone.
- [ ] Publish a clearly labeled Alpha only after the above checks, with checksums, limitations and instructions.

Initial status: physical Windows checks not yet performed. CI success does not prove device functionality.
