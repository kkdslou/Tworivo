# Security

Tworivo 0.7.x is an early source preview, not a security-audited release.

Please do not post credentials, pairing codes, keys, private ideas or exploitable security details in public issues. Use GitHub's private vulnerability reporting if enabled; otherwise contact the maintainer privately through their project channel at https://t.me/kkdslouprojects (do not send secrets to the public channel).

Known limitations:
- Public endpoint and real-device sync have not been independently tested.
- App password gates the UI; local encryption uses an OS secure-storage key, not the app password.
- Device names, platform and presence metadata are visible to the relay.
- Revoking a device does not remotely erase downloaded copies or rotate workspace keys.
- There is no account recovery, audited E2EE key exchange, automated backup or production abuse monitoring.
- JSON exports and backups contain readable data. Keep them private.
- Do not use the preview as the sole copy of important material.

Before public release: verify platform secure storage, key lifecycle, authorization, conflict recovery, quota usage, rate limits, dependency vulnerabilities and backup recovery. 
