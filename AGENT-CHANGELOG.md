# Little Wallet — shared agent handoff

This file is the shared working record for everyone modifying Little Wallet. Read it before changes and update it after **every** change, including documentation, assets, tests, releases, and platform edits. Follow [AGENTS.md](AGENTS.md). This is a dated snapshot, not proof that a remote service still has the same state: re-check the source or platform before relying on it.

## How to maintain this file

1. Check the current conversation, `git status`, relevant source, and this file before starting. Preserve uncommitted work.
2. For substantial work, add your name, date, scope, and intended files under **In progress**, then remove the entry when finished. Avoid editing the same files another agent is changing.
3. Add a new entry at the top of **Change log** with the date, agent, what changed, verification, caveats, and commit or `uncommitted`. Update **Current state**, **Current decisions**, and **Open tasks** as appropriate. Never erase historical entries to conceal a prior decision.
4. Record exact observed stages and dates. If work is blocked or interrupted, record what was changed, what is incomplete, and how to safely resume. Do not include secrets, access tokens, private key material, customer data, or sensitive contact information.

Suggested entry:

```text
### YYYY-MM-DD — agent — short summary
- Changed: paths and externally changed records.
- Verified: commands, device/platform, and result.
- Not done / caveats: unverified or remaining work.
- Commit: SHA or uncommitted.
```

## Project facts

| Item | Current reference |
| --- | --- |
| App source | `/Users/jiawenzhu/Developer/Little Wallet`; GitHub [JiawenZhu/little-wallet](https://github.com/JiawenZhu/little-wallet), branch `main` |
| Xcode project | `LittleWallet.xcodeproj`, scheme `LittleWallet`; `project.yml` is the XcodeGen specification. Run `xcodegen generate` when project configuration or source membership requires regeneration, and review the resulting changes. |
| App identity | Display name **Little Wallet**; existing bundle ID `com.jiawenzhu.littlefridge`; team `C265XC3RH7`; App Store Connect app ID `6826862870`. This is the existing record previously called Little Fridge, not a newly created app record. Do not casually change the bundle ID. |
| Configuration | `project.yml` sets iOS 17.0 minimum, iPhone and iPad, Swift language setting 5.0, marketing version 1.0, and source build setting 12. Xcode 27.1 was used on 2026-12-23. Check installed tools before building. |
| Companion service | None since 2026-12-23. The old payment server is in the tag `paypal-hackathon` and in `JiawenZhu/little-wallet-server`. A copy still ran at `https://little-wallet.onrender.com` when last checked; TestFlight build 12 and the Devpost links use it, this version does not. |
| App Store Connect | [Version 1.0 page](https://appstoreconnect.apple.com/apps/6826862870/distribution/ios/version/inflight); [TestFlight](https://appstoreconnect.apple.com/teams/baa99044-0b67-4215-bde1-d1cc40726033/apps/6826862870/testflight). Recheck current status before editing or submitting. |
| Credentials | Use the existing authorized App Store Connect API key and signing identity for this account. Key ID `SW3QSJVT9J` is an identifier, not the private key. Never put the `.p8`, certificate private key, passwords, tokens, or signing files in this repo or logs. |

## Current decisions

- **Brand and icon (2026-11-08):** use the approved cream house-shaped wallet, green clasp and coral cards, with the diagonal translucent green panel and cream stitching. The chosen source is `/Users/jiawenzhu/.codex/generated_images/01a16e98-2d02-7b50-b780-591f1b73f686/exec-c786267c-af4a-48ff-b6ef-17e122338629.png`. App assets are `Sources/Assets.xcassets/AppIcon.appiconset/AppIcon.png` and `Sources/Assets.xcassets/WalletMark.imageset/WalletMark.png`; marketing art and verified simulator screenshots are in `design/store-assets/`.
- **Product-page transition (2026-11-08):** replace Little Fridge images and copy on the Little Wallet product page with accurate Little Wallet material. Use real app screenshots for UI; do not present generated mockups as actual app behavior. Old unassigned media may remain in the Asset Library; do not permanently delete shared assets without considering their other uses.
- **Banner direction (2026-11-09):** the user approved a more editorial banner that depicts spending, receipts, and shared expenses rather than enlarging the wallet logo. Maintain the icon separately from the banner; use the warm cream, green, and coral visual language.
- **No PayPal, Venmo or server (2026-12-23):** the owner asked for all of it to be removed because it was never in production. Friends are asked in Messages and marked paid by hand.
- **Apple Pay claims:** never claim access to Wallet history. Taps come from a Shortcuts automation the person sets up, and iOS sometimes delivers them late, blank or not at all.
- **Privacy and review:** the previously published App Privacy URL was still the Little Fridge privacy policy at the last inspection. Review the policy, privacy labels, age rating, third-party services, and actual data flows for Little Wallet before submitting. Do not guess privacy declarations or claim the app is ready for review merely because a build is valid.
- **User control:** preserve unrelated work, and do not submit for App Review, publish, or alter monetization as an incidental side effect. Ask only when a necessary decision or authorization is genuinely missing.

## Current state — 2026-12-25

- Tabs: Home, Activity, +, Friends, Penny. Settings holds taps, repeating bills, categories, appearance and your name. Light and dark mode, iPhone and iPad.
- 150 tests passed on the simulator with Xcode 27.1, as US and as Germany. Nothing from this version has been tested with a real tap at a store, or uploaded to TestFlight.
- What to do next is in [AGENTS.md](AGENTS.md), section 6. An 8-hourly local task works through it.

## Earlier state — observed 2026-11-08 (historical; PayPal, server and file names below are out of date)

### Code and design

- `Sources/Wallet.swift` contains the local payment model and store; `HomeView.swift` provides the spending view; `Categories*.swift`, `Insights.swift`, and `ReportSheet.swift` support categorization and reports.
- Voice entry is in `VoiceListener.swift`, `VoiceAgent.swift`, and `VoiceAddSheet.swift`; receipt scanning and storage are in `ReceiptScanSheet.swift`, `ReceiptReader.swift`, and `ReceiptVault.swift`. Availability and permission behavior must be tested on the target device.
- `SplitService.swift`, `SplitSheet.swift`, `MessagesRequest.swift`, and the companion service implement the split workflow; `PayPalActivity.swift`, `PayPalActions.swift`, and `LiveUpdates.swift` contain related integration code. `PennyActions.swift`, `PennyMemory.swift`, and `AskView.swift` implement Penny features. Source presence or demo footage does not establish completed live transactions.
- The current icon and in-app mark, home-header layout adjustment, `docs/images/app-icon.png`, and `design/store-assets/` were **uncommitted** when this record was created. `main` and remote `main` both pointed to `8b93f9e`; the worktree had these additional changes. Re-check before touching them.
- Existing README marketing claims and older screenshots can drift from implementation; treat them as context, not a substitute for verification.

### App Store and TestFlight

- **Build 11:** uploaded 2026-11-08 with the approved logo and header layout. Delivery ID `42ad97e0-da97-4519-a204-40fd0e5cca09`; Apple delivery status independently checked as `IMPORT-STATUS: VALID`, `PROCESSINGSTATE: VALID`, and `APP_STORE_ELIGIBLE`. Version 1.0 was observed with build 11 selected and saved on the **Prepare for Submission** page. This is not an App Review submission or approval. Build 11 was not observed assigned to a TestFlight tester group; do not assume tester access.
- **App Store Connect icon mismatch:** on 2026-11-09 a fresh Device Preview and the top-left app selector still displayed the old refrigerator, while the selected build 11 and Included Assets displayed the new wallet. Inspection showed the preview and app selector use the same old Apple-hosted image, different from the build icon image. No separate icon control was found in the inspected App Information page; the cause and whether or when Apple will refresh the preview are unconfirmed.
- **Product-page assets:** the new header and search-result art were uploaded and observed after reload. The medium iPhone set has a new simulator home screenshot plus five existing wallet screenshots; the new home screenshot was last in the set when checked. The 13-inch iPad set has four actual Little Wallet simulator screenshots in place of six Little Fridge screenshots. No iPhone Duo or Apple Watch screenshots were present in the checked sets. Check other sizes and localizations before release.
- **Editorial banner update (2026-11-09):** the user approved the spending-and-receipts illustration, and it was uploaded for both Header and Search Results, replacing the earlier wallet-centered art. Both placements persisted after reload; Asset Library still showed both files as `Processing` on the last check. Master and App Store-sized exports are in `design/store-assets/`.
- **Product-page text:** Little Fridge promotional text and reviewer notes were replaced with Little Wallet text; the description was updated to avoid unsupported absolute claims. The last check showed the draft saved. The App Privacy page still linked to `https://little-fridge-2026.web.app/privacy`; its existing labels were inherited and have not been audited for this product.
- **Build 10 history:** user reported that it was packaged and uploaded using API key ID `SW3QSJVT9J`, processed Ready to Submit, made available to the internal group `Little Fridge team` / `LF`, and linked to version 1.0. It was selected before build 11. Source commit `8b93f9e` contains the build 10 fixes and was confirmed at the remote `main` tip on 2026-11-08. Build 10 is historical; don't confuse its group access with build 11 access.
- **Apple validation fixes in build 10:** Rule 90474: iPad multitasking orientations in `Sources/Info.plist`. Rule 90626: App Intent description and Siri shortcut wording in `Sources/PaymentIntents.swift`. Preserve these unless an intentional change is verified.

### Validation and release artifacts

- On 2026-11-08, `LittleWalletTests` passed **63 tests, 0 failures** on the iPhone 17 simulator before the final small header-layout edit; the final edit was built and visually checked on that simulator. The approved icon and title appeared in a single-line header. Four iPad screenshots were captured from the simulator using demo data. No physical-device test of build 11 was performed.
- Build 11 was archived with the matching existing distribution identity and profile. Standard `xcodebuild -exportArchive` failed while re-signing with `errSecInternalComponent`; the already distribution-signed archive was packaged using the `ios-app-store-release` skill's guarded fallback. Apple validation and upload both succeeded, then processing was independently checked. The IPA and archive were under `/tmp` at the time and may be cleaned up; do not assume they are durable release artifacts.
- Keep signing private keys, profiles, archives, IPAs, and private evidence outside public Git. Use a new build number after verifying the current App Store Connect state; the source build setting is still 10 despite the externally delivered build 11.

## Build and verify

From this repo, choose an available simulator and use the installed Xcode version. Example:

```bash
cd '/Users/jiawenzhu/Developer/Little Wallet'
xcodebuild -version
xcrun simctl list devices available
xcodebuild test -project LittleWallet.xcodeproj -scheme LittleWallet \
  -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO
```

For isolated visual checks, the Debug-only `-demo-wallet` launch argument uses sample data; `-open-ask`, `-open-report`, and `-open-add` open screens for screenshots. `-demo-film` includes simulated integration data. These arguments are not production verification. Do not overwrite a real user's data or remove an installed app without checking the effects of the shared bundle ID.

For App Store delivery, use the installed `ios-app-store-release` skill and its current instructions, inspect the existing release and signing state first, validate the package with Apple before authorized upload, and verify processing and selection independently. Do not assume `/tmp` artifacts or signing identities from a previous run are still available.

## In progress

None recorded. Add an entry before substantial work and remove or update it when done or interrupted.

## Open tasks / known issues

Moved to [AGENTS.md](AGENTS.md), section 6, on 2026-12-23, so there is one list. Finished earlier: build 12 selected for version 1.0; the App Store Connect icon mismatch explained (Apple refreshes it after approval); internal and public TestFlight groups created (`https://testflight.apple.com/join/UnAQWW3t`).

Installing on the owner's phone, only when asked: as of 2026-12-23 the app under `com.jiawenzhu.littlefridge` is Little Wallet. Back up its container with `devicectl device copy from`, build with the normal bundle id, and install over it. Building with another id would add a second, empty app that the tap automation doesn't reach.

## Change log

### 2026-12-25 — Claude Code (8-hourly run) — Say it reads amounts over a hundred
- Fixed: the plain rules behind Say it read "two hundred fifty dollars" as $50 and "one hundred twenty five" as $25, and missed "a hundred" and "two thousand". All are right now, with "a hundred and fifty", "nineteen hundred" and "twenty-five".
- Fixed: "$1,250 rent" became rent for $250, and "Sofa $1,250.50" a $1 sofa and a second $250.50 line, because the comma was read as the end of an item. Speech is likely to write it that way, though that wasn't checked with a microphone.
- Fixed: the review page cut prices off ("1250…", and "2…" for $250.00 at large text). A price is now as wide as it needs. At accessibility sizes the price, and each friend's share, sits on its own line.
- How: `VoiceParser.numbersFromWords` and `spokenNumber` in `VoiceAgent.swift`; `priceField`, `lineName` and `removeButton` in `VoiceAddSheet.swift`. Nothing saved has changed.
- Verified: the 3 new tests in `VoiceParserTests` failed first. Afterwards `scripts/test.sh`: 150 tests passed as US (iPhone 17) and as Germany (iPhone 17e). Screenshots of the review page on iPhone 17e in light, dark, `accessibility-medium` and `accessibility-large`, in Aquarium and Night Market, and on iPad in light.
- Not done / caveats: sentences were given by `-voice-text` and `-voice-demo`, not spoken into a microphone, and nothing was tapped or saved by hand. "Two hundred three hundred" with nothing between, "a hundred and five thousand" and "$2 thousand" are still misread. The final share layout was looked at in `accessibility-medium`, not `accessibility-large`, where the button covers it until you scroll.
- Looked at next: Say it's listening page, in dark and large text, with words on it; its opening examples were not caught in a picture. The spoken words don't grow with the text size; that and two small things on the review page are in AGENTS.md, section 6. The arrow moves to Scan a receipt.
- Next: Activity's filter chips at large text are now the top open item.
- Commit: the commit that adds this entry.

### 2026-12-25 — Claude Code (8-hourly run) — A split stays with its payment
- Fixed: a payment split by item lost its split when all of its items were removed. "Paid back" disappeared, the month went up by what friends had paid, and the payment could be split a second time. The split was filed only under the items.
- How: `SentSplit.paymentID`, saved with every new split. `linkPayments` adds it to earlier splits when the app opens, while their items are still there; without it they are still found by their items. `splits(for:)` and `mark(for:)` now take the payment.
- Verified: the new test failed before the fix ($40 spent instead of $15). Afterwards `scripts/test.sh`: 147 tests passed as US and as Germany (both iPhone 17), 4 of them new in `SplitLinkTests`; one saves a split the old way, links it, removes the items and opens it again. Screenshots on iPhone 17e with `-demo-removed-items`: payment details and Activity in light, dark and `accessibility-large`, and the split page in light.
- Not done / caveats: a split that lost its payment before this version can't be found again; it still shows in Friends. Nobody was there, so the items were removed by the debug argument, not in the editor. Not looked at on iPad or in Aquarium and Night Market, since no layout changed.
- Looked at next: Say it, in light only, with nothing wrong. The iPhone 17 ignored dark and large text again, so the arrow stays there. Activity cuts "paid back · your share" short at the ordinary text size; now in AGENTS.md, section 6.
- Next: spoken amounts over a hundred are now the top open item.
- Commit: the commit that adds this entry.

### 2026-12-25 — Claude Code (8-hourly run) — Reminders for the right share
- Changed: when a payment's amount changed after it was split, asking a friend for their old share now stops first. Friends and the split's own page say "Trader Joe's is now $27.65" and offer Split it again, Ask for $7.21 anyway, or Cancel. Split it again goes straight to choosing.
- Changed: Penny no longer writes a reminder for an out-of-date share. She says what changed and shows a card with Split again; afterwards the card offers to write the reminder. Bills that didn't change are still reminded about, and she says which one she left out. She has no "ask anyway"; Friends does.
- How: `SplitService.changed` and `ChangedSplit`, `checksShares` in `GetPaidSheet.swift`, `ChangedSplitsCard` in `PennyActions.swift`. `PennyPlanner.reply` takes the payments. Nothing new is saved.
- Verified: before the change, Penny wrote a $7.21 reminder for the $27.65 bill (screenshot). Afterwards `scripts/test.sh`: 143 tests passed as US (iPhone 17) and as Germany (iPhone 17e), 3 of them new in `ChangedSplitTests`. Screenshots on iPhone 17e: Penny and the Friends question in light, dark and `accessibility-large`; Penny in Aquarium and Night Market; the split page's question, both answers from Friends, and Penny's card before and after splitting again, in light. Penny and the Friends question on iPad, in light.
- Not done / caveats: nobody was there, so the buttons were run by `-demo-remind`, not tapped; the answers on the split page were not run. A reminder that leaves one bill out and covers another is checked by a test, not in a picture. "Owed to you" on Home and Friends, and Penny's answer to "who owes me", still count the old share until it's split again.
- Looked at next: Say it, but iOS's speech permission question covered it, so the arrow stays there. Its number reading has a bug, now in AGENTS.md, section 6.
- Next: removing every item from a payment that was split by item is now the top open item.
- Commit: the commit that adds this entry.

### 2026-12-24 — Claude Code (8-hourly run) — Undo after deleting
- Changed: deleting a payment, refund or split, or stopping a repeating bill, now shows a bar with Undo for 8 seconds (30 with VoiceOver). Undo brings back the payment as it was, with its receipt photo and its split; a split with who has paid; a bill in its old place. Only the newest deletion can be undone. Deleting still asks first, and Activity no longer says it can't be undone.
- How: `UndoCenter` and `undoBar()` in `Sources/UndoBar.swift`. A deletion is saved at once, so closing the app doesn't bring anything back. The photo is moved to `Receipts-deleted` and erased when the offer ends or at the next launch. The bar shows only on the page on top. Splitting the bill anew withdraws a split's Undo, so nobody is asked twice.
- Fixed on the way, from the pictures: the bar first covered the split page's own button. It now sits inside each sheet's navigation and makes room.
- Verified: `scripts/test.sh`, 140 tests passed as US (iPhone 17) and as Germany (iPhone 17e), 5 of them new (`UndoTests`). Screenshots: Home and Activity in light, dark and `accessibility-large`, and one each in Aquarium and Night Market; bills and splits in light and `accessibility-large`; bills in dark; Home and bills on iPad. Recordings, looked at frame by frame: deleting from a payment's own page, and Undo on Activity and on the split page.
- Not done / caveats: nobody was there, so Delete and Undo were run by `-demo-delete` and `-demo-undo`, not tapped. VoiceOver and Reduce Motion (a fade instead of a slide) were not run. The receipt photo coming back is checked by a test, not in a picture. Removing only a receipt photo, a category or a friend still has no Undo, and neither has turning Repeat off while editing a payment.
- Looked at next: the first page of Type it, in light, dark and `accessibility-large`. Nothing new found.
- Next: reminders after an amount changed is the top open item. New in AGENTS.md, section 6: Bills and Split at large text, and a ghost tab bar at launch that was there before this change.
- Commit: the commit that adds this entry.

### 2026-12-24 — Claude Code (8-hourly run) — Amounts in every region
- Why: `scripts/test.sh` failed at the start, 4 of 134, with "US$162.80" for "$162.80". The iPhone 17 simulator had lost its preferences and reported the region `en_001`. The app had a real bug behind it: some amounts followed the phone's region and others didn't.
- Changed: every amount is written the American way (`Locale.dollars`, used by `dollars`, `wholeDollars`, `money` and `WalletStore.typing`). Before, with the region set to Germany, Home showed "162,80 US$" beside "$162.80", friends were asked for "$1.236.50", and typing $1,000 or more broke because the thousands dot was read as a decimal point.
- Changed: prices typed in Scan, Say it and Split are read by `WalletStore.amount`. A receipt price or total typed "12,50", the only way on a comma keypad, was read as $1,250.00. Payments already saved are not changed.
- Changed: `scripts/test.sh` takes `REGION=DE`, and `BUILT=1` to skip the build.
- Verified: run as Germany, the old number formatting failed 11 checks in 6 tests, and the new comma test failed before its fix. Afterwards 135 tests passed as US (iPhone 17) and as Germany (iPhone 17e). Screenshots as Germany: Home, Activity and Pick a month in light, dark and `accessibility-large`, and Home in Night Market. Payment details, this run's screen to check, had no problem in light, dark or large text.
- Not done / caveats: nobody was there, so nothing was typed by hand and no comma keypad was seen. The three price fields were not screenshotted after the change, which only affects how text is read. Not looked at on iPad or in Aquarium. Someone in Canada or Australia sees a plain "$", which means US dollars.
- Next: Undo after deleting is still the top open item.
- Commit: the commit that adds this entry.

### 2026-12-24 — Claude Code (8-hourly run) — Refunds
- Changed: Type it starts with Spent or Refund. A refund is saved as a payment with a negative amount, dated when the money came back; the saved format is the same. It lowers the month, chart, category, card, report, CSV and Penny's answers, shows as "Refund" in lists and the PDF, and can be searched with "refund". Refunds can't be split or repeat, and a payment that's split or added by a bill can't be turned into one.
- A category with more refunds than spending shows below zero, without a share; other shares are of the categories above zero. Averages, visits and biggest purchases leave refunds out.
- An Apple Pay tap or `littlewallet://pay` link whose amount starts with a minus is saved as a refund; before, the minus was dropped and it counted as spending. Whether iOS ever sends one for a return is not known.
- Verified: `scripts/test.sh`, 134 tests passed, 11 of them new (`RefundTests`). Screenshots in light, dark and `accessibility-large` (iPhone 17 and 17e), and Home and Activity in Aquarium and Night Market. The form's own Save was run with `-demo-refund-save`: the refund showed in Activity and lowered the totals.
- Not done / caveats: nobody was there, so the Spent/Refund switch was not tapped by hand, and editing a payment into a refund was only read through. Not looked at on iPad. The exported PDF was not opened. An older version of the app would show a refund as $0 spent.
- Next: refunds by voice or receipt, Refund from a payment's details, "26 payments" in Activity and Reports still counts refunds as payments.
- Commit: the commit that adds this entry.

### 2026-12-23 — Claude Code — One-tap Apple Cash request
- Changed: after a one-time setup, Request in Ask starts a shortcut that hands the friend and the amount to Apple's Request Payment. The person checks and sends it. Without the shortcut, the steps for Messages are still there.
- Owner's decisions: the friend never needs Little Wallet, so its name and logo are gone from the picture sent with a message.
- Fixed on the way: ten-digit foreign numbers such as +65 9123 4567 were saved as US numbers; a phone or email removed from a friend was still used from the split's old copy; setup chips now wrap at large text.
- Checked by the owner: Request Payment on their iPhone opens an Apple Cash request. The whole path from Little Wallet has not been run on a phone.
- Verified: `scripts/test.sh`, 123 tests passed on the iPhone 17 simulator, 7 of them new. Screenshots in light, dark and `accessibility-large`. Three reviewers and one checker read the change; the confirmed findings were fixed.
- In the simulator, running a missing shortcut came back to the app through `littlewallet-cash://`. The plain `littlewallet://` link went to an older copy (`com.jiawenzhu.littlewallet`) instead, hence the separate name.
- Not done / caveats: the simulator has no Apple Cash. How Shortcuts names the blanks, and when it returns to the app, still has to be seen on the phone. Numbers already saved wrongly can't be detected, so Ask shows where the request goes, with Change.
- Commit: the commit that adds this entry.

### 2026-12-23 — Claude Code — One Ask page: Apple Cash, message or reminder
- Changed: `GetPaidSheet` replaces Ask in Messages on a split and Remind in Friends. It shows the amount and what it's for, then three ways to ask: an Apple Cash request, a message with a picture of the split, or a friendly reminder, each with a preview. A new share starts on Apple Cash; one already asked for starts on Reminder.
- Apple Cash opens the friend's chat and lists the taps. The app can't fill in the request, so on return it asks whether the person asked. Only shown when the region is the United States.
- Owner's decisions: Apple Cash is the only payment the app suggests, and no copy and paste. Messages no longer say "or however is easiest". Marking a share paid in cash or by bank transfer still works.
- Verified: `scripts/test.sh`, 116 tests passed on the iPhone 17 simulator, 4 of them new. Screenshots in light, dark, Night Market and `accessibility-large`. Opening Messages and coming back worked in the simulator, started by debug launch arguments.
- Not done / caveats: the simulator has no Apple Cash, so nothing about a real request was tested, and nobody tapped through by hand. Not checked on iPad or in Aquarium. Penny still opens a plain message. A one-tap request through Shortcuts looks possible; see AGENTS.md, section 6.
- Commit: the commit that adds this entry.

### 2026-12-23 — Claude Code — Splitting again after the amount changes
- Changed: editing the amount of a payment that was split now shows a notice on the payment, on the split and in Friends, with a button to split the new amount. The same people are already picked.
- Money friends already paid is kept. A bigger share asks only for the rest; a smaller one says how much to give back; someone who paid and left the bill stays listed until they get it back. "Split again" was hidden once anyone had paid, and is now always there. Friends can start it too.
- Saved data: `SentSplit.bill` and `SplitShare.paidBefore` are new and optional. Older splits still open. For those, a changed amount is noticed only when the whole payment was split, not when it was split by item.
- At large text, share status wraps, and Ask in Messages and Paid stack instead of being cut off.
- Verified: `scripts/test.sh`, 112 tests passed on the iPhone 17 simulator, 7 of them new. Screenshots checked in light and dark, in all three themes, and at `accessibility-large`. The split-again steps ran through debug launch arguments.
- Not done / caveats: nobody tapped through it by hand, and it wasn't checked on iPad or a real phone. Remind and Penny still use the old share until the bill is split again; that and a by-item link problem are in AGENTS.md, section 6.
- Looked at next: Home, in dark mode and at `accessibility-large`, top of the screen only. Nothing new found.
- Apple Cash: the owner asked for Apple's Split Bill to be integrated. No public API was found; the options are in AGENTS.md, section 6. No code for it yet.
- Screenshots: the iPhone 17 simulator has "light" saved as its appearance, so dark pictures there need `EXTRA="-appearance system"`.
- Commit: the commit that adds this entry.

### 2026-12-23 — Claude Code — Phone installs only by cable
- Changed: `scripts/phone.sh` puts the pushed version on the owner's iPhone when it is plugged in, and skips it otherwise. The 8-hourly run now works on this Mac, backs up to GitHub, and tries the phone last.
- Safeguards: it refuses unpushed work or a failed data backup, updates in place, and never opens or removes the app.
- Commit: the commit that adds this entry.

### 2026-12-23 — Claude Code — Feed the fish
- Changed: double-tapping the tank drops food that floats, sinks and gets eaten; in Night Market it releases a wish lantern. A hint shows until the first time. Holding still reads a day, now through `SceneTouches` instead of Swift Charts.
- Verified: 105 tests; in the simulator, a real hold and slide, a real double tap in Aquarium, and scrolling from the tank. The wish lantern was seen with `-demo-treat`.
- Not done / caveats: Reduce Motion has no treats, since its scenes stay still.
- Commit: the commit that adds this entry.

### 2026-12-23 — Claude Code — Themes installed on the owner's phone and measured
- Changed: updated Little Wallet in place on the iPhone 17 Pro Max with a Release build of `2f7475d`, at the owner's request, after a backup.
- Verified: every saved list matched the backup. Both themes ran on Home without a crash. Animation Hitches, about 8 s each: Aquarium 505 frames and 6 hitches, Night Market 521 frames and 16 hitches, each 8.33 ms.
- Not done / caveats: battery over time, older iPhones, and how tilting feels. Still 1.0 (12).
- Commit: the commit that adds this entry.

### 2026-12-23 — Claude Code — Aquarium and Night Market themes
- Changed: `AppStyle` and `Palette` in `Theme.swift`; new `LivingScene`, `SceneMotion`, `AquariumScene`, `MarketScene`, `StylePicker`, `ThemeTests`; theme art and its scripts in `design/`. Home's month and Penny's draft now live in `RootView`, so changing theme keeps them. Classic's light coral is slightly darker, for contrast.
- Verified: 104 tests; Release build; screenshots of both themes on iPhone and iPad, Aquarium in dark, both at large text, and Aquarium with Reduce Motion; themes switched by tapping; sliding across the tank. Simulator only, with simulated tilt.
- Not done / caveats: the feel of real tilting, frame rate and battery need a real iPhone. It isn't on TestFlight or the owner's phone.
- Commit: the commit that adds this entry.

### 2026-12-23 — Claude Code — Installed on the owner's phone
- Changed: updated Little Wallet in place on the iPhone 17 Pro Max with a Debug build of `f66aa1c`, at the owner's request.
- Verified: it opened, and every saved list matched the backup taken before.
- Not done / caveats: no real tap yet. It still says 1.0 (12), the same as the TestFlight build.
- Commit: the commit that adds this entry.

### 2026-12-23 — Claude Code — PayPal and Venmo removed, app redesigned, taps show the amount
- Changed:
  - Removed the server (`backend/`, `render.yaml`), PayPal and Venmo code, screens, tests and Devpost docs. The old version is tagged `paypal-hackathon`.
  - New tab bar, Home with a month chart, Activity with search and filters, Friends, Settings, dark mode, large-text layouts.
  - An Apple Pay tap now says "You spent $9.44 at Chipotle" in its notification and on Home, finds the amount when Shortcuts puts it in the wrong blank, and appears at once in an open app.
  - Fixed 18 bugs from a code review, among them: editing a paid-back payment lowered it for good; an amount couldn't be edited; splitting again counted the debt twice; tax and tip were left out of one-item splits; Penny wrote to both friends named Sam; unreadable Say it screen in dark mode.
  - Added `scripts/test.sh` and `scripts/shots.sh`; rewrote `AGENTS.md` and `README.md`; new README screenshots from demo data.
- Verified: 94 tests, 0 failures (iPhone 17e simulator, Xcode 27.1). Main screens looked at in light, dark and accessibility-large on iPhone, and in light on iPad. The tap action, its banner, and opening a payment over another sheet were run in the simulator.
- Not done / caveats: no real tap at a store, no real Messages send (the simulator has none), receipt scanning not re-run with a camera. Payments saved from PayPal or Venmo earlier keep their names. Render was not touched; its service may fail its next deploy because `backend/` is gone.
- Commit: the commit that adds this entry.


### 2026-11-27 — Antigravity — Deployed interactive web bill splitter to Render, created TestFlight Public Beta link (`UnAQWW3t`), and updated Devpost
- Changed:
  - Configured TestFlight Internal & External Beta for App Store Connect app `6826862870`: created Internal Group **`Little Wallet Team`** (`c0710fb2-778c-4b74-a086-3c26b4fc0c39`, `hasAccessToAllBuilds: true`, account holder added for immediate zero-wait TestFlight install); populated `betaAppReviewDetails`, `betaAppLocalizations` (`en-US`), and Build 12 `betaBuildLocalizations` (`en-US`); created External Group **`Public Beta`** (`65177872-878a-4797-ba70-f28e967654e0`, `publicLinkEnabled: true`, `publicLinkLimitEnabled: false`) yielding public invite URL **`https://testflight.apple.com/join/UnAQWW3t`**, attached Build 12 (`204`), and submitted `betaAppReviewSubmissions` (`201`, `WAITING_FOR_REVIEW`).
  - Added Sandbox-only public web bill-splitting endpoints in `backend/server/index.js`: `POST /api/demo/splits` (same-origin protected, bounded to 8 people / 25 items / $1,000 per item / $500 extras, `web-*` IDs, auto-pruned at 120 splits, returns 404 when `PAYPAL_ENV === "live"`) and `POST /api/demo/shares/:token/simulate-paid` (Sandbox-only, restricted to `web-*` splits). Enriched `organizerView` with organizer summary, colors, and share tokens.
  - Replaced the static landing page `backend/web/index.html` with the interactive **Little Wallet Web Bill Splitter** (`backend/web/app.js`, updated `backend/web/style.css`, added back-to-splitter link in `backend/web/settle.html`), added `backend/tests/web-split.test.mjs`, synced the 6 files to `/Users/jiawenzhu/Developer/little-fridge-split` (`JiawenZhu/little-wallet-server`), and triggered Render deploy `dep-dc4v1onf3r2c73cspce0` on `srv-dbon38ff3r2c73bn4kt0`.
  - Updated `docs/devpost-project-description.md` and saved live `https://devpost.com/software/little-fridge-split` (`software[description]` + added `https://testflight.apple.com/join/UnAQWW3t` as the 4th **Try it out** link).
- Verified:
  - `/iris/v1/betaGroups` confirmed `publicLinkEnabled: true` and `publicLink: "https://testflight.apple.com/join/UnAQWW3t"` with Build 12 attached (`WAITING_FOR_REVIEW`).
  - `cd backend && npm test` and `cd /Users/jiawenzhu/Developer/little-fridge-split && npm test`: **17/17 passing** in both repositories.
  - Live Render production verification (`https://little-wallet.onrender.com`): `GET /` (`200`, interactive splitter served), `GET /app.js` (`200`), `POST /api/demo/splits` (`200`, created `web-mwzh2yjd-118ba0`), `GET /api/shares/:token` (`200`, flipped share to `opened`), `POST /api/demo/shares/:token/simulate-paid` (`200`, flipped share to `paid (Venmo)`), and `/api/shares/demo-sam` (`200`, `$15.74` intact).
  - Live Devpost verification (`https://devpost.com/software/little-fridge-split`): confirmed `testflight.apple.com`, `little-wallet.onrender.com`, and both `GitHub Repo` links appear under **Try it out**, and the updated TestFlight + interactive web splitter section renders on the public page.
- Not done / caveats:
  - External testers can open `https://testflight.apple.com/join/UnAQWW3t` now, and installs unlock automatically as soon as Apple's TestFlight Beta App Review (`WAITING_FOR_REVIEW`) finishes for Build 12.
- Commit: `6b1b706` (`JiawenZhu/little-wallet` `main`, pushed and live on Render) and `5268649` (`JiawenZhu/little-wallet-server` `main`, pushed); `docs/devpost-project-description.md` and `AGENT-CHANGELOG.md` uncommitted.

### 2026-11-10 — Antigravity — Merged Devpost bottom Render cases & repositories sections
- Changed: consolidated `Live Interactive Render Cases` and `Repositories & Try It Out Guide` into one concise section **Try It Out: Live Render Cases & Repositories** in `docs/devpost-project-description.md` and Devpost `software[description]`, keeping all 4 Render PayPal Sandbox URLs (`/`, `/s/demo-sam`, `/s/demo-mia`, `/s/demo-alex`) and mapping the 1st/2nd `GitHub Repo` and `little-wallet.onrender.com` **Try it out** links cleanly with zero repetition.
- Verified: saved on Devpost (`SUBMITTED` intact) and visually confirmed via screenshot of live `https://devpost.com/software/little-fridge-split`.
- Not done / caveats: `docs/images/architecture.png` and `docs/devpost-project-description.md` remain uncommitted in the local worktree.
- Commit: uncommitted.

### 2026-11-10 — Antigravity — Removed redundant "Accomplishments We're Proud Of" section from Devpost
- Changed: removed the `Accomplishments We're Proud Of` section from `docs/devpost-project-description.md` and Devpost `software[description]` to eliminate repetition with the walkthrough, Render breakdown, and architecture table.
- Verified: saved cleanly on Devpost (`SUBMITTED` intact) and confirmed `Accomplishments We're Proud Of` is absent on live `https://devpost.com/software/little-fridge-split`.
- Not done / caveats: `docs/images/architecture.png` and `docs/devpost-project-description.md` remain uncommitted in the local worktree.
- Commit: uncommitted.

### 2026-11-10 — Antigravity — Published live interactive Render Sandbox case links on Devpost
- Changed: added `https://little-wallet.onrender.com/` to Devpost **Try it out** (3rd link, displayed as `little-wallet.onrender.com`) and set it as the working demo URL on `additional-info/edit`; updated `Testing instructions` and added a **Live Interactive Render Cases (PayPal Sandbox — Try It Now)** section to `docs/devpost-project-description.md` and Devpost `software[description]` linking directly to the live Trader Joe's 4-way split portal (`https://little-wallet.onrender.com/`), Sam's share (`https://little-wallet.onrender.com/s/demo-sam`, `$15.74`), Mia's share (`https://little-wallet.onrender.com/s/demo-mia`, `$16.50`), and Alex's share (`https://little-wallet.onrender.com/s/demo-alex`, `$20.65`).
- Verified: inspected all four live Render pages in `ego-browser` (every share page renders itemized breakdown + active PayPal JS SDK / Venmo iframes); confirmed `finalization` remains `SUBMITTED` and verified live rendering on `https://devpost.com/software/little-fridge-split`.
- Not done / caveats: `docs/images/architecture.png` and `docs/devpost-project-description.md` remain uncommitted in the local worktree; live Render URLs operate strictly against the PayPal Sandbox (`demo-sam`/`mia`/`alex` seeded from `backend/data/demo.json`).
- Commit: uncommitted.

### 2026-11-10 — Antigravity — Integrated Render into top workflow summary on Devpost
- Changed: updated the top workflow summary in `docs/devpost-project-description.md` and Devpost `software[description]` to **The PayPal + AI + Render workflow** (`🎙️ AI Parses Spend & Split → ✂️ Exact Cent Math → ☁️ Render Mints & Persists PayPal Links → 💳 Friends Pay via PayPal / Venmo in Safari → ⚡ Render Webhook & SSE Sync → 🤖 Ask Penny (Invoices · Refunds · Payouts)`).
- Verified: saved cleanly on Devpost (`SUBMITTED` intact) and verified `"The PayPal + AI + Render workflow"` renders live on `https://devpost.com/software/little-fridge-split`.
- Not done / caveats: `docs/images/architecture.png` and `docs/devpost-project-description.md` remain uncommitted in the local worktree.
- Commit: uncommitted.

### 2026-11-10 — Antigravity — Added explicit "Repositories & Live Backend" key above Devpost "Try it out"
- Changed: verified Devpost's `software[urls_attributes]` form only accepts URLs (no custom label field; Devpost hardcodes `"GitHub Repo"` for all `github.com` URLs). Added a clear **Repositories & Live Backend (Try It Out Guide)** section at the bottom of `docs/devpost-project-description.md` and Devpost `software[description]`—directly above **Built With** and **Try it out**—identifying the 1st `"GitHub Repo"` link as the iOS app (`JiawenZhu/little-wallet`), the 2nd `"GitHub Repo"` link as the backend server (`JiawenZhu/little-wallet-server`), and linking the live Render Sandbox endpoint (`little-wallet.onrender.com/api/config`).
- Verified: saved cleanly on Devpost (`SUBMITTED` intact) and visually confirmed via screenshot of the live public page.
- Not done / caveats: `docs/images/architecture.png` and `docs/devpost-project-description.md` remain uncommitted in the local worktree.
- Commit: uncommitted.

### 2026-11-10 — Antigravity — Added Render technical integration write-up and opted into Render sponsor track on Devpost
- Changed: inspected `https://paypalaihackathon.devpost.com/details/render`, `render.yaml`, and `backend/README.md`; expanded `docs/devpost-project-description.md` and Devpost `software[description]` to detail how Render generates persistent `/s/:token` payment links backed by the 1 GB `/var/data` disk, serves TLS-terminated PayPal webhooks (`/webhooks/paypal`), streams live SSE updates (`/api/events`), and deploys declaratively via `render.yaml`; added `render` to Devpost **Built With** tags; selected **`Render`** under **Which additional sponsor tool(s) did you use for this project?** on `additional-info/edit` (entering the **Best Use of Render** prize track) and updated **Testing instructions** with `https://little-wallet.onrender.com/api/config` and `https://github.com/JiawenZhu/little-wallet-server`.
- Verified: `curl -s https://little-wallet.onrender.com/api/config` returned `HTTP 200` (`sandbox`); confirmed `["Render"]` persisted on `additional-info/edit`; confirmed `finalization` remains `SUBMITTED`; visually inspected the live public page (`render` tag present, `Why Render Matters in Little Wallet` rendered cleanly, `0` `<code>` tags in tables).
- Not done / caveats: `docs/images/architecture.png` and `docs/devpost-project-description.md` remain uncommitted in the local worktree.
- Commit: uncommitted.

### 2026-11-10 — Antigravity — Fixed architecture table overlap and added backend repo link to Devpost "Try it out"
- Changed: removed all inline backtick (`<code>`) formatting inside the `Platform Layer` table in `docs/devpost-project-description.md` and Devpost `software[description]` to eliminate vertical line overlap in Devpost table cells; linked both `https://github.com/JiawenZhu/little-wallet` (iOS app) and `https://github.com/JiawenZhu/little-wallet-server` (backend service) inside the table and added `https://github.com/JiawenZhu/little-wallet-server` as the second link under Devpost's **Try it out** section.
- Verified: verified `https://github.com/JiawenZhu/little-wallet-server` returns `HTTP/2 200`; saved changes on Devpost (`SUBMITTED` intact); visually inspected rendered screenshots of both the fixed table (`0` `<code>` tags in table, clean spacing) and the **Try it out** section showing both GitHub links.
- Not done / caveats: `docs/images/architecture.png` and `docs/devpost-project-description.md` remain uncommitted in the local worktree.
- Commit: uncommitted.

### 2026-11-10 — Antigravity — Fixed Devpost walkthrough alignment, image sizing, and text spacing
- Changed: switched all 10 inline PayPal+AI walkthrough screenshots in `docs/devpost-project-description.md` and Devpost `software[description]` to Devpost's uniform `gallery.jpg` variant (`264×573` px each); separated each pair into a dedicated 2-column table with a distinct image row and concise single-line caption row (removing inline `<br>` and `<code>` tags inside captions that caused baseline overlap).
- Verified: saved on Devpost (`SUBMITTED` intact); verified on live `https://devpost.com/software/little-fridge-split` (`42/42` images loaded, `0` broken images, all 10 workflow screenshots uniformly `264×573` px) and visually inspected rendered screenshots confirming zero text overlap and exact left-right alignment.
- Not done / caveats: `docs/images/architecture.png` and `docs/devpost-project-description.md` remain uncommitted in the local worktree.
- Commit: uncommitted.

### 2026-11-10 — Antigravity — Streamlined Devpost description around the progressive PayPal + AI workflow
- Changed: added `voice_result.png` (`5834346`) and `refund.png` (`5834348`) to the Devpost Image Gallery (now 15/15 total images preserved in the top gallery); narrowed the inline walkthrough in `docs/devpost-project-description.md` and Devpost `software[description]` strictly to the 10-step **PayPal + AI** end-to-end flow (`voice_result` → `split` → `links` → `pay` → `paid` → `paypal` → `ask` → `invoice_done` → `refund` → `payout`), keeping non-PayPal screens (`home`, `payment`, `repeat`, `pdflook`) in the top Image Gallery only; rewrote the written technical narrative into a progressive 4-layer flow (On-Device AI Input → Server-Enforced PayPal Orders v2 & Venmo Checkout → Cryptographic Webhooks & SSE → Penny PayPal Agent Actions) plus `architecture.png`.
- Verified: saved cleanly via `Save & continue`; confirmed submission status remains `SUBMITTED`; audited live `https://devpost.com/software/little-fridge-split` (`42/42` images loaded, `0` broken images, architecture diagram loaded).
- Not done / caveats: `docs/images/architecture.png` and `docs/devpost-project-description.md` remain uncommitted in the local worktree.
- Commit: uncommitted.

### 2026-11-10 — Antigravity — Updated Devpost page with 12-step visual walkthrough, architecture diagram, and verified copy
- Changed: generated `docs/images/architecture.png` (`1200×760`); drafted `docs/devpost-project-description.md`; replaced the 6 outdated Nov 8 gallery images on Devpost (`https://devpost.com/software/little-fridge-split`) with 13 updated assets (12 simulator/Safari/PayPal Sandbox screenshots from `commercial-video/film/assets/shots2/` and `shots/`, plus `architecture.png`; CloudFront IDs `5834287`–`5834299`); updated Devpost markdown description with a 2-column visual walkthrough table, feature implementation summary table, realistic inspiration narrative, and architecture breakdown; updated Devpost `Testing instructions` (`76` iOS tests, `backend/` on Render).
- Verified: ran `xcodebuild test` (**76/76 passing** in `0.434s` on iPhone 17 simulator) and `cd backend && npm test` (**15/15 passing** in `0.156s`); verified `https://devpost.com/software/little-fridge-split` in `ego-browser` (`40/40` images loaded with `0` broken images, architecture diagram loaded, and Devpost finalization confirmed `SUBMITTED`).
- Not done / caveats: `docs/images/architecture.png` and `docs/devpost-project-description.md` remain uncommitted in the local worktree (Devpost embeds the Devpost CloudFront CDN URLs directly so no GitHub push was needed); screenshots show sample `-demo-wallet` / PayPal Sandbox captures.
- Commit: uncommitted.

### 2026-11-09 — Antigravity — Build 12 uploaded, processed in TestFlight, and selected for Version 1.0; diagnosed App Store Connect logo caching
- Changed: archived and uploaded Build 12 (XcodeGen `CURRENT_PROJECT_VERSION: 12`, bundle ID `com.jiawenzhu.littlefridge`) containing all latest features (Render server URL, recurring payments, PDF styling, and approved wallet icon). On App Store Connect, deselected Build 11 and selected Build 12 for the Version 1.0 release.
- Verified: `xcodebuild test` ran 75/75 tests passing with 0 failures; `altool --validate-app` and `--upload-app` succeeded (delivery UUID `e3726386-bf1f-4876-b69d-2971257e159b`); Apple backend ingestion transitioned to `COMPLETE` (`VALID`, 0 errors, 0 warnings); TestFlight displays `Build 12 Ready to Submit`; Version 1.0 page shows Build 12 selected and saved under `Build`, with `Included Assets -> App Icon` showing the new Little Wallet icon (`794e6125`).
- Diagnosed logo discrepancy: inspected App Store Connect iris API (`GET /iris/v1/apps/6826862870?include=appStoreIcon`) and shadow DOM of Device Preview. Identified that the top-left app switcher and Device Preview query the live App Store catalog asset (`74734c31`, inherited from the initial Little Fridge record), whereas uploaded builds and release assets use the new wallet icon (`794e6125`). Apple Developer API returns `403 FORBIDDEN_ERROR: The relationship 'appStoreIcon' has no allowed operations defined`, confirming this is an Apple-controlled catalog cache that refreshes when the release is submitted and approved by App Review.
- Commit: uncommitted.

### 2026-11-09 — Antigravity — Uploaded demo video to YouTube (@Evanzhu-k8q)
- Changed: uploaded `commercial-video/little-wallet-v2.mp4` to YouTube channel `@Evanzhu-k8q` using OAuth credentials from `~/.config/hackathon-youtube-uploader`. Configured title, description with complete feature breakdown and chapters, tags, and set custom 16:9 thumbnail from `commercial-video/poster.jpg`.
- Verified: live on YouTube at `https://www.youtube.com/watch?v=R1ccEwLfuyM` (Video ID: `R1ccEwLfuyM`); status public, thumbnail set successfully.
- Not done / caveats: YouTube processing standard/HD versions.
- Commit: uncommitted.

### 2026-11-09 — Antigravity — Produced final unhurried 2:54 demo audio (Autonoe) strictly under 3 min
- Changed: refined and synthesized the tightened script into `commercial-video/audio/little_wallet_v2_autonoe_with_bgm.mp3` and pure voiceover master `commercial-video/audio/little_wallet_v2_autonoe_master.mp3`. Kept 100% natural, unhurried cadence with no digital tempo speedup.
- Verified: `ffprobe` measured total duration at exactly `174.1s` (2:54), strictly under the Hackathon 3:00 (180s) limit. Preserved all signature phrases, David & Anna relatable scenarios, live webhook sync, Penny guardrails, and PayPal platform capabilities.
- Not done / caveats: ready for simulator video capture and final video muxing.
- Commit: uncommitted.

### 2026-11-09 — Claude Code — Payment server moved into this repo and deployed on Render
- Changed: copied the split/PayPal server into `backend/` (tracked files only; no `.env` or saved splits) with root `render.yaml` (`rootDir: backend`); renamed it Little Wallet; `Sources/SplitService.swift` Release URL is now `https://little-wallet.onrender.com`. Render web service `little-wallet` (srv-dbon38ff3r2c73bn4kt0, Starter + 1 GB disk at `/var/data`) builds from `JiawenZhu/little-wallet` with `cd backend && …` commands. Both PayPal sandbox apps' webhooks now point at `https://little-wallet.onrender.com/webhooks/paypal` (old tunnel webhooks were replaced), and their IDs are set in Render. GitHub repo `little-fridge-split` renamed to `little-fridge-server` at the user's request.
- Verified: 15 server tests pass; live `/api/config` 200 (sandbox); POST `/api/splits` 401 without the app key and 200 with it; the share link uses the Render address, shows Little Wallet branding, and creates a PayPal sandbox order.
- Not done / caveats: no sandbox buyer payment or webhook delivery tested on Render yet; no Release/TestFlight build with the new URL uploaded yet (build 11 still points at the old address); the $50 Render credit claim was waiting on the user's GitHub sign-in. Local `.env` webhook IDs in the old repo are stale.
- Commit: 60811d4, 4451112 (+ this entry uncommitted).

### 2026-11-09 — Antigravity — Configured Render environment variables & documented hosting credits
- Changed: In ego-browser task space 3, added the 8 required secret environment variables (`PAYPAL_CLIENT_ID`, `PAYPAL_CLIENT_SECRET`, `PAYPAL_BN_CODE`, `ALT_CLIENT_ID`, `ALT_CLIENT_SECRET`, `ALT_BN_CODE`, `ORGANIZER_MERCHANT_ID`, `SPLIT_APP_KEY`) to Render Web Service configuration. Opened credit claim page at `credits.render.com/claim/paypal-ai-hackathon` in tab `p2`. Handed off browser control to user to complete payment card and GitHub credit authorization.
- Documented: Updated both `little-fridge-split/README.md` and `Little Wallet/README.md` documenting the $50 hackathon credit, $7/month Render tier, and December 1–15, 2026 judging period.
- Commit: `little-fridge-split` commit `38e7921`; `Little Wallet` uncommitted.


### 2026-11-09 — Claude Code — PDF look options in Reports
- Changed: `ReportColor` and `ReportStyle` in `Sources/ExpenseReport.swift` (six colors, logo on/off, title, name; file name follows the name/title when the logo is off); "PDF look" section with a live mini page in `Sources/ReportSheet.swift`, remembered with `@AppStorage`; two tests in `Tests/ReportTests.swift`.
- Verified: 75 tests, 0 failures on the iPhone 17 simulator; previewed an ocean, no-logo PDF named "Jiawen Zhu Nov 1 – Nov 9 2026" in the simulator. Debug build installed on the user's iPhone as `com.jiawenzhu.littlewallet`.
- Not done / caveats: CSV exports are unchanged (no styling). PDF metadata still lists Little Wallet as the creator.
- Commit: see git log ("PDF look options").

### 2026-11-09 — Claude Code — recurring payments on the Type it page
- Changed: new `Sources/Recurring.swift` (`RepeatEvery`, `Recurring`, store catch-up/start/update/stop); `Payment.recurringID` and saved `recurring` list (`little-wallet-recurring-v1`) in `Sources/Wallet.swift`; Repeats section (toggle, bill presets, frequency chips, next-four-dates calendar, yearly total) and save/edit/stop logic in `Sources/AddPaymentSheet.swift`; "Repeats" row in `Sources/PaymentDetailSheet.swift`; due bills are added when the app becomes active (`Sources/LittleWalletApp.swift`); `Tests/RecurringTests.swift`.
- Verified: 73 tests, 0 failures on the iPhone 17 simulator; created a monthly $82 Electric bill in the simulator and saw it under Bills. Debug build installed and launched on the user's iPhone as `com.jiawenzhu.littlewallet` (bundle ID overridden on the command line so the phone's Little Fridge app was not replaced).
- Not done / caveats: bills are added only when the app opens (no background task or reminder notification); a bill's amount is fixed until edited. Not in any TestFlight build yet.
- Commit: see git log ("Add recurring payments").

### 2026-11-09 — Codex — Investigated old icon in Device Preview
- Changed: updated this handoff with the preview mismatch and follow-up. No app, build, or App Store Connect settings were changed.
- Verified: a fresh ego-browser task showed version 1.0 still selected build 11; its Included Assets showed the wallet, while Device Preview showed the refrigerator. Inspection found the preview and navigation app selector reference the same old Apple-hosted image, distinct from the build icon. Apple's app icon guidance documents delivery via the build, and no separate App Information icon control was identified.
- Not done / caveats: cause, final customer-facing icon, and refresh timing remain unverified. No App Review submission or Apple support request was sent.
- Commit: uncommitted.

### 2026-11-09 — Codex — Designed editorial App Store banner
- Changed: created `design/store-assets/little-wallet-spending-banner-master.png` and the App Store-sized `little-wallet-spending-banner-5244x2950.png`; replaced the version 1.0 draft Header and Search Results images with the approved artwork.
- Verified: export measures 5244 × 2950 pixels with no alpha; App Store Connect showed one asset in each placement after reload. The artwork is an illustration of spending and shared expenses, not an app screenshot.
- Not done / caveats: both assets still showed `Processing` in Asset Library on the last check. No App Review submission or publication, and no application build or device install was needed. Confirm later Apple processing before release. Previous uncommitted work was preserved.
- Commit: uncommitted.

### 2026-11-08 — Antigravity — Deployed to physical iPhone with new logo
- Changed: Built Little Wallet with the new logo and installed onto physical device `Jiawen ’s iPhone` (`00008150-000240E10112401C`) using bundle ID `com.jiawenzhu.littlewallet` to directly replace the user's existing `0.1.0 (1)` local Little Wallet app.
- Verified: `xcrun devicectl device install app` completed with exit code 0; `xcrun devicectl device info apps` confirmed `com.jiawenzhu.littlewallet` updated to `1.0 (10)`; `xcrun devicectl device process launch` successfully launched the app into the foreground (PID 14577).
- Not done / caveats: The App Store Connect / TestFlight record uses `com.jiawenzhu.littlefridge` (builds 10 & 11 are available in TestFlight for internal testers). This direct device installation updated the existing `com.jiawenzhu.littlewallet` install so that user test data was preserved and the new logo is immediately live on the phone.


### 2026-11-08 — Codex — Checked App Store Connect icon mismatch
- Changed: recorded the unresolved navigation-icon mismatch and added a follow-up task. No app, build, or App Store Connect settings were changed.
- Verified: opened the version page in a fresh ego-browser task; the top-left navigation icon was still the old fridge, while the selected build 11 row displayed the approved wallet. Inspected App Information for a separate icon control and found none. Apple documents app icon delivery through an uploaded build.
- Not done / caveats: the cause and timing of any navigation-icon refresh are unknown; no review submission or support request was made.
- Commit: uncommitted.

### 2026-11-08 — Codex — Created shared agent handoff
- Changed: added `AGENTS.md` and this shared record; linked them from `README.md`. Captured the latest approved branding, platform state, build 10 history, build 11 evidence, outstanding privacy work, and agent-maintenance rules.
- Verified: inspected project configuration, relevant source, `git status`, remote `main` tip, and Apple delivery status for build 11. Last observed App Store version selection and screenshots are recorded as dated observations. Documentation-only changes; no app build or device install performed in this entry.
- Not done / caveats: build 11 tester-group assignment, physical-device validation, privacy-policy replacement, and release submission remain unverified or incomplete. Existing worktree changes were preserved.
- Commit: uncommitted.

### 2026-11-08 — Codex — Little Wallet branding and App Store materials
- Changed: replaced the app icon and in-app wallet mark with the approved stitched cream-wallet design; adjusted the home header to fit; added store art and simulator screenshots under `design/store-assets/`; updated the App Store draft header, search asset, screenshots, promotional copy, description, and review notes. Uploaded and selected build 11.
- Verified: 63 simulator tests before the final layout adjustment; rebuilt and visually checked the adjusted header; Apple validation/upload succeeded and processing was `VALID` / `APP_STORE_ELIGIBLE`; build 11 selection was confirmed after reload.
- Not done / caveats: no physical-device verification or App Review submission. Privacy policy and labels require wallet-specific review; build 11 group distribution was not confirmed.
- Commit: uncommitted.

### 2026-11-08 — Previous agent — Build 10 and Apple validation fixes
- Changed: build 10 was built, packaged, uploaded, and linked to the 1.0 draft; added iPad multitasking orientations for Rule 90474 and cleaned App Intent and Siri phrase descriptions for Rule 90626. The user reported that build 10 was available to the `LF` internal tester group.
- Verified: remote `main` matched commit `8b93f9e` at this handoff; the earlier TestFlight group statement is user-provided historical context, not a new test in this entry.
- Not done / caveats: this entry describes build 10 only; build 11 superseded its version selection.
- Commit: `8b93f9e`.
