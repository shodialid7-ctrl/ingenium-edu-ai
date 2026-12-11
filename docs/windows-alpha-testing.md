# Windows Alpha acceptance checklist

Target: Windows 10/11 x64, portable unsigned Release bundle. Do not call this a production installer. Record the build commit and Windows version in the test results.

## Gate 1 — Build
- [ ] Flutter analysis and tests pass for the build commit.
- [ ] Windows release build succeeds; executable, Flutter DLL, data directory and Whisper DLL are present.
- [ ] Download and extract the entire `ingenium-windows-alpha` artifact; keep all files together.

## Gate 2 — Physical Windows PC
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
