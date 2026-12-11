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

## Quick evening test — Windows
1. Open the repository Actions page, select the newest run with a successful Windows job and download `ingenium-windows-alpha`. The Android job may fail independently.
2. Extract the entire ZIP to a normal user folder. Launch `ingenium_edu_ai.exe`; keep the accompanying DLLs and data directory.
3. Test offline first: import `Question|Answer` rows in Study, complete a review and exam, open a local document, restart and verify persistence.
4. Open AI Model Center, select 4 GB (no local recommendations), then 8 GB / Study (small models), and check coding and summary filters. Select a model or manually create a profile for Ollama, LM Studio or llama.cpp.
5. For optional local AI, install a compatible engine separately, download a small model (e.g. `ollama pull qwen3:1.7b`), and start the engine. Select its exact model ID and loopback endpoint. Confirm each request. No engine or model is installed automatically.
6. In AI chat enter custom instructions, save explicitly, restart and verify restoration; delete, restart and verify deletion. Instructions are unencrypted locally and sent with consent; do not put secrets in them.
7. Disconnect network after model setup, repeat core study and local AI requests. Report model ID, RAM, CPU, GPU, OS, commit, errors and screenshots. 
8. Whisper requires a separately obtained compatible GGML model. Try a short audio clip and record RAM/CPU.
9. Test RU/UZ/EN and theme switching. If a launch error occurs, record its exact message (including missing DLL names). Do not disable Windows protections to launch an unsigned Alpha.

The portable artifact is not a signed installer; Windows 10/11 compatibility and 4/8 GB RAM targets require actual device tests before certification.

## Hardware detection and package integrity
- [ ] In AI Model Center, click Detect installed RAM on Windows. Compare with Task Manager installed memory. The result rounds down to a supported recommendation tier; manual override remains available.
- [ ] Verify that detection failure does not block study or manual model selection. Detection is opt-in and makes no network requests.
- [ ] Verify BUILD.txt identifies the build commit, TESTING.md is present and SHA256SUMS.txt lists the bundled files. Compare a sample file hash with PowerShell Get-FileHash -Algorithm SHA256.
- [ ] Confirm the portable archive includes the executable, Flutter and Whisper DLLs, and Flutter assets. Hashes detect corruption; they do not replace a signed release.
