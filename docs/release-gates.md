# Windows 1.0 / Android 2.0 release gates
This is a development checklist, not a declaration that versions have shipped.

- [ ] Flutter analysis and tests pass on the same candidate commit.
- [ ] Windows installer, shortcut, uninstall and actual launch verified.
- [ ] Test Windows 10 and 11, 100–200% display scaling, light/dark/Glass and reduced effects.
- [ ] Test 4 GB RAM without local AI and 8 GB+ with an appropriate external local model; record actual peak memory.
- [ ] Verify local model download, offline document parsing, dictation, backup/restore and cloud consent with test data.
- [ ] Verify all Russian, Uzbek and English labels.
- [ ] Complete threat review and sign the production installer with a trusted certificate.
- [ ] Android debug APK builds for arm64 and x64; test on physical devices, runtime permissions, offline use, navigation and process restart.
- [ ] Android production signing, release packaging, upgrade/migration and device testing before calling it V2.0.

Windows preview EXEs are published only after CI installer smoke checks. Android debug artifacts are not a production release. Local model files and Ollama are not bundled.
