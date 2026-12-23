# Instructions for every agent working on Little Wallet

1. Before changing anything, read [AGENT-CHANGELOG.md](AGENT-CHANGELOG.md), especially its current state, decisions, open tasks, and newest entries. Check `git status` and any more specific instructions for the files you will touch.
2. This repository is the Little Wallet iOS source of truth. Preserve existing and other agents' work; do not reset, overwrite, or revert unrelated changes. Coordinate before working on the same files or release.
3. After every change, update `AGENT-CHANGELOG.md`: add a dated entry, update current state and open tasks, record validation and limitations, and identify any uncommitted work. Keep entries brief and link to details when useful. Documentation-only changes should be logged too.
4. Verify claims against the current code and live platform state. Clearly distinguish local builds, simulator or device tests, uploaded builds, TestFlight distribution, selected App Store versions, review submissions, and public releases. Do not represent sandbox or demo data as production proof.
5. Protect private keys, credentials, provisioning profiles, user data, and payment information. Do not commit secrets or print credential contents. Use existing signing and credentials; do not change signing configuration or publish, submit, send messages, commit, or push unless authorized for the current task.
6. Little Wallet currently uses the legacy bundle identifier `com.jiawenzhu.littlefridge` and the same App Store Connect record previously used for Little Fridge. Installing a build with that identifier can replace an existing app on a device. Check the target and user intent before installing or changing identifiers; never wipe app data to make a test work.
7. Run checks appropriate to the change and record the exact outcome. Do not claim an install, payment, submission, deployment, or live result that you did not verify. For documentation-only work, a build or device install is not required.

User instructions in the active conversation take precedence over these project instructions.
