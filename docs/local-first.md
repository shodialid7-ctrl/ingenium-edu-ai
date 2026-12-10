# Local-first architecture

Android and Windows clients operate without a project server or account. Study cards, exams, document extraction, history and statistics must work offline. AI is optional, disabled by default, and uses user-owned API keys directly with provider HTTPS endpoints. Store keys in OS-backed secure storage, never in source or ordinary preferences. Each AI feature has independent opt-in; confirm external transmission of document contents before sending. No automatic upload or telemetry. Provider charges may apply. Offline features must remain available on network or API failure.

Migration: replace mandatory FastAPI chat endpoint with direct provider clients; implement secure key storage; move document extraction to the client; add feature permissions and tests. Existing backend is legacy until migration is complete.

## Local AI
Support user-configured Ollama, LM Studio and llama.cpp endpoints, with loopback-only defaults and explicit approval for LAN connections. No cloud fallback without consent. Each study feature independently selects offline, cloud or local AI. GGUF import and embedded inference are future platform-specific work. Never transmit cloud credentials to local endpoints. Test offline operation and endpoint failures on Android and Windows.

## Credential storage V0.16
Cloud keys can be explicitly saved, loaded or removed per provider using flutter_secure_storage 10.x. No key is saved automatically. Android requires API 23 or higher; disable or exclude credential storage from Android backups during platform setup. Verify release builds, persistence after restart, provider isolation and deletion on physical Android and Windows. Storage failures must not fall back to plaintext. Chat history remains unencrypted for now.
