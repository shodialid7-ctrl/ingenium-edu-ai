# Local-first architecture

Android and Windows clients operate without a project server or account. Study cards, exams, document extraction, history and statistics must work offline. AI is optional, disabled by default, and uses user-owned API keys directly with provider HTTPS endpoints. Store keys in OS-backed secure storage, never in source or ordinary preferences. Each AI feature has independent opt-in; confirm external transmission of document contents before sending. No automatic upload or telemetry. Provider charges may apply. Offline features must remain available on network or API failure.

Migration: replace mandatory FastAPI chat endpoint with direct provider clients; implement secure key storage; move document extraction to the client; add feature permissions and tests. Existing backend is legacy until migration is complete.
