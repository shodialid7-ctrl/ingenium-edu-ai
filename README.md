# ingenium-edu-ai
INGENIUM EDU AI — Open-source AI-powered educational assistant for Android and Windows. Learn without limits.

## Windows system requirements (Alpha targets)

| Component | Core study / optional cloud AI | Optional local AI |
| --- | --- | --- |
| OS | Windows 10 22H2 / Windows 11, x64 | Windows 10 22H2 / Windows 11, x64 |
| System RAM | 4 GB minimum target; 8 GB recommended | 8 GB minimum target for small quantized models; 16 GB recommended |
| CPU | 2 cores target | 4 cores recommended; model dependent |
| Graphics | Integrated graphics sufficient; no dedicated GPU requirement | CPU inference supported by compatible external engines; dedicated GPU optional for acceleration |
| Network | Offline for core study; internet for optional cloud API | Offline after engine and model setup |
| Storage | SSD optional | SSD recommended; model files require additional space |

These are compatibility and optimization targets, not certified benchmarks. Local AI memory requirements vary with model size, quantization, context and other running applications. A compatible local engine is installed and started separately; the app connects over loopback. Whisper currently uses a CPU build. No mandatory GPU drivers, model downloads or cloud accounts for core study. Do not auto-load AI models on startup. Windows 10 compatibility does not imply ongoing OS security support.

See [Windows Alpha acceptance checklist](docs/windows-alpha-testing.md) for the physical-device test matrix.
