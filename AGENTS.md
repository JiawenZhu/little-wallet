# Little Wallet: instructions for every agent

Little Wallet is a private spending tracker for iPhone and iPad. An Apple Pay tap, a typed amount, a spoken sentence or a receipt photo becomes a payment; the app shows where the month went, splits bills with friends, and Penny answers questions. Payments stay on the device. There is no account, no server and no payment provider.

This file says **how to work** and **what to do next**. [AGENT-CHANGELOG.md](AGENT-CHANGELOG.md) says **what happened**. Read both before changing anything, and update both when you finish.

## 1. Rules

1. **Protect other people's work.** Run `git status` first. Never reset, overwrite or revert changes you didn't make.
2. **Never commit secrets.** `Config/Secrets.xcconfig` is ignored and stays that way. Don't print it. No keys, tokens, `.p8` files, profiles, or personal data. `upload_youtube.js` is untracked on purpose. Commercial video and audio files never go to GitHub.
3. **Never lose a person's payments.** Saved data must keep opening. Don't rename a saved key or a coded field without a fallback and a test in `UpgradeTests`.
4. **Say only what you verified.** Keep simulator, real device, TestFlight and App Store results apart. Demo data isn't proof of a real Apple Pay tap.
5. **PayPal and Venmo were removed on 2026-12-23 at the owner's request.** Don't bring them back, or any server, unless the owner asks. The old version is the git tag `paypal-hackathon`.
6. **The bundle id is `com.jiawenzhu.littlefridge`** (a leftover). Don't change it or the signing. On the owner's phone that id is Little Wallet itself, holding real payments and old Little Fridge data: only update it in place, never delete it, and back up its data first.
7. **Call it Little Wallet**, never Little Fridge.

The owner's iPhone gets a new version only while it is plugged into this Mac, through `scripts/phone.sh` (owner's decision, 2026-12-23). When it isn't, work and test on this Mac and back up to GitHub; that is a complete run. Don't wait for the phone or ask for it.

Only when the owner asks: TestFlight uploads, App Store changes, installs any other way, anything on Render or Devpost, new paid services, new dependencies, deleting saved data, force-pushing.

## 2. The 8-hourly run

One run makes **one** improvement that a person would notice, finishes it, and leaves the repo better documented. Small and finished beats large and half done.

1. **Look.** Read this file and the newest changelog entries. Run `git status` and `git fetch`.
   - Uncommitted changes in tracked files belong to someone else. Leave them alone and work in a separate copy: `git worktree add ../little-wallet-auto origin/main`. Remove that copy at the end only if everything in it was pushed.
   - Local `main` behind `origin/main`: `git pull --ff-only`. If the two have diverged, stop and report it.
2. **Check health.** Run `scripts/test.sh`. If a test fails, fixing that is this run's job.
3. **Choose.** Take the top open item in section 6 that you can finish and verify here. Skip any marked *owner*.
4. **Reproduce or picture it first.** For a bug, write the failing test. For design, take the "before" screenshot.
5. **Change it.** Follow sections 4 and 5. Stay within the item.
6. **Verify.**
   - `scripts/test.sh` ends with `PASSED`.
   - Screenshot each changed screen in light, dark and `accessibility-large`, and on iPad if the layout changed. **Open the pictures and look**: clipped text, low contrast, overlap, wrong numbers.
   - Animation: record the simulator (`xcrun simctl io <id> recordVideo`), look at the frames in order, and check that Reduce Motion still gives a still picture.
   - Use the changed feature the way a person would, not only through tests.
7. **Look for the next problem.** Spend a few minutes on one screen from the rotation in section 7. Add what you find to section 6 with a way to reproduce it.
8. **Write it down.** Tick or remove the item in section 6, add one line to section 8, and add a changelog entry.
9. **Publish.** Review `git diff`, and run the secret check below. Commit to `main` with a plain message, then `git push origin main`. Never force. If tests fail or something can't be verified, don't push it: undo only your own edits, and record what you learned.
10. **Phone, if it's there.** After the push, run `scripts/phone.sh` from the main checkout. `SKIPPED` is fine. `NOT INSTALLED` goes in the report with its reason; don't work around it.

Stop and report instead of guessing when an item needs the owner's decision. If nothing is worth changing, say so in section 8 and stop; don't invent work.

Secret check, after staging and again after committing. It must end with `No secrets found.`:

```bash
python3 scripts/secrets.py
```

## 3. Build, test, look

```bash
scripts/test.sh                                              # build, then every test ("iPhone 17")
REGION=DE scripts/test.sh                                    # the same, as on a phone set to Germany (comma decimals)
scripts/phone.sh                                             # the pushed version onto the owner's iPhone, if plugged in
scripts/shots.sh "iPhone 17" dark home activity friends penny # pictures in build/shots/
scripts/shots.sh "iPhone 17e" light accessibility-large home  # the largest text most people use
WAIT=9 scripts/shots.sh "iPad Pro 11-inch (M5)" light home    # any simulator from `xcrun simctl list devices available`
xcodegen generate                                            # after adding, renaming or deleting a file
```

- Use these scripts rather than plain `xcodebuild test`, which can hang for ten minutes after the tests finish. An older Xcode builds but never starts the tests; the scripts choose the newest one.
- Give one simulator to one `xcodebuild` at a time, and boot one extra simulator at most: three at once pushed the load past 400 and spoiled the pictures.
- At night the Mac sleeps in the middle of a run. Start long commands with `caffeinate -i -s`, in the daytime too: on 2026-12-24 it slept for 17 minutes in the middle of a morning run.
- To test two regions at once, build once, then run `BUILT=1 scripts/test.sh` on two simulators.
- `scripts/test.sh` stops `xcodebuild` early, which can leave `simctl diagnose` running and the Mac slow. If the load stays high, look for it with `pgrep -fl "simctl diagnose"` and stop only those writing to this repo's `build/`.
- Check that a "dark" or large-text picture really is one. On 2026-12-24 the long-running iPhone 17 simulator ignored both settings; a freshly booted iPhone 17e didn't. It had lost its saved preferences: its region was "World" (`en_001`), not US.
- Debug-only launch arguments use made-up data and leave saved data alone: `-demo-wallet`, `-demo-splits`, `-demo-film`, `-open-<screen>`, `-ask-text "a||b"` with `-penny-reset`, `-demo-tap` (runs the real Apple Pay action), `-demo-open-tap` (then opens its notification), `-demo-refund` (a Target refund; with `-open-add`, a new refund, and `-demo-refund-details` for its second page or `-demo-refund-save` to save it), `-demo-changed-split 27.65` (the newest payment, split and then edited), with `-demo-again` or `-demo-again-save` to split it again, or `-demo-remind check|again|anyway` on `friends` to press Remind and answer its question (on `penny`, `again` presses the card's button), `-demo-ask cash|message|reminder` on a split page (opens Ask), with `-demo-ask-open` to press its button; `-demo-delete` (deletes the newest payment, from its own page with `-open-payment`; the split on a split page; a bill on `repeating`), with `-demo-undo` to press Undo three seconds later; `-demo-removed-items` (the newest payment, split by item and paid, then its items removed); for `-demo-ask`, add `-cash-shortcut-ready YES` for the one-tap page or `-demo-cash-setup` for its steps; with `-open-voice`, `-voice-demo "a sentence"` plays it as if spoken and `-voice-text "a sentence"` goes straight to the review page (start the app with `simctl launch` yourself: `EXTRA` splits a sentence at its spaces).
- Notifications must be allowed in that simulator for the tap banner to show.
- Tests that depend on the date take a date. Never write one that passes only this month.

## 4. Where things are

| Area | Files in `Sources/` |
| --- | --- |
| Start, tabs, what's open on top | `LittleWalletApp`, `RootView` (`AppRouter`, + menu) |
| Payments and saving | `Wallet` (`Payment`, `WalletStore`) |
| Apple Pay taps | `PaymentIntents` (`LogPaymentIntent`, `TapReader`, `TapSignal`), `TapNotifier`, `TapSetupSheet` |
| Home | `HomeView`, `MonthPace` (the chart), `MonthSheets` |
| Activity | `ActivityView` (`PaymentFilter`) |
| Adding | `AddPaymentSheet`, `VoiceAddSheet`, `VoiceAgent`, `VoiceListener`, `VoiceMotion`, `ReceiptScanSheet`, `ReceiptReader`, `ReceiptVault` |
| Bills that repeat | `Recurring`, `SettingsSheet` (`RepeatingSheet`) |
| Friends and splits | `SplitSheet`, `SplitService`, `FriendsView`, `FriendPicker`, `GetPaidSheet` (Apple Cash, message, reminder), `CashShortcut` (the one-tap request), `MessagesRequest` |
| Penny | `AskView`, `AskAgent`, `Insights` (answers), `PennyActions` (messages), `PennyMemory` |
| Categories, cards, reports | `Categories`, `CategoriesSheet`, `PayMethods`, `ReportSheet`, `ExpenseReport` |
| Undo | `UndoBar` (`UndoCenter`, `undoBar()`) |
| Look | `Theme` (`AppStyle`, `Palette`), `StylePicker` |
| Living themes | `LivingScene` (canvas, page background), `SceneMotion` (tilt, water and lantern physics), `AquariumScene`, `MarketScene` |

Things that are easy to get wrong:

- **The Apple Pay action can run in its own process.** `WalletStore.save()` merges what's on disk first (`reloadSaved()`). Keep that, or an open app overwrites a tap.
- **`Payment.paidBack` is display only.** `SplitService.netted` fills it in; it is never saved. Totals use `spent`, not `amount`.
- **A refund is a payment with a negative amount** (`isRefund`), dated when the money came back. Its items keep positive prices. Test for a missing amount with `cents == 0`, never `<= 0`, and take a category's share from `grossSpent`, since refunds can leave a category below zero. Refunds can't be split or repeat.
- **Money is integer cents** when shared out (`SplitMath`), so shares always add up.
- **Amounts don't follow the phone's region.** Write them with `dollars`, `wholeDollars` or `money`, which use `Locale.dollars`, and read typed ones with `WalletStore.amount`, which takes "12.50" and "12,50". Dates do follow the region.
- **Spoken numbers go through `VoiceParser.numbersFromWords`**, which also takes the comma out of "$1,250". "And" joins a number only when a price follows: "a hundred and fifty dollars" is $150, "a hundred and two shirts" is $100 and two shirts.
- **iOS hides card details.** A tap gives the shop, amount and card name at most, and sometimes a blank amount or nothing at all. The app can't read Wallet history, and must never claim to.
- **Only Shortcuts can open a filled-in Apple Cash request.** `CashShortcut` runs the person's shortcut, whose first step is `GetCashRequestIntent`. A request is handed over once and lasts five minutes. Don't rename the shortcut or that intent: people's shortcuts point to them. App Intent text can't say "Apple" (App Store Connect may refuse it).
- **Delete through `UndoCenter`**, never straight from the store, so Undo is offered. The payment is gone from saved data at once; its receipt photo waits in `Receipts-deleted` until the offer ends, or the next launch. A page someone can land on after deleting needs `undoBar()`, inside its NavigationStack.
- **Check a share before asking for it.** A payment edited after its split leaves old shares behind (`SplitService.changed`). Friends and the split page ask first (`checksShares`); Penny leaves those bills out and offers to split them again. Any new way to ask needs the same check.
- **A split belongs to its payment through `paymentID`**, not through its items, which can be removed. Pass `payment:` when recording one, and ask with `mark(for: tx)`, `splits(for: tx)` or `belongs(to:)`. Splits from earlier versions get it from `linkPayments` when the app opens.
- **Friends don't need the app.** Nothing sent to a friend names Little Wallet.
- **Penny never sends anything.** She writes a message, and the person sends it in Messages. Numbers come from code, never from the language model.
- **The app can't see money arrive.** A friend's share is paid when the person taps Paid.
- **"Little Fridge" and "venmo" in code** are only old saved keys and the bundle id.

## 5. Design

- Three themes, chosen in Settings: **Classic** (warm paper, deep green, coral), **Aquarium** (Home's card is a tank; its water level is the month's spending, and the line on the glass is all of last month) and **Night Market** (a lantern for each of the top five categories, brighter for more; always dark). Rounded numbers. One clear action per screen.
- Check every screen you change in all three: `STYLE=aquarium scripts/shots.sh …`, `STYLE=market scripts/shots.sh …`. `EXTRA="-demo-tilt 0.2"` rocks the simulator, which has no motion sensors.
- Use `Theme.glass` (through `cardSurface`) for cards on a tab, `Theme.card` elsewhere, and `Theme.onPage` with `readableOnScene()` for words straight on a tab's page. Put `pageBackground(tab)` behind a tab. `ThemeTests` holds every colour pair to 4.5:1.
- On Home's scene, **hold** shows a day and **double-tap** gives a treat: food for the fish, or a wish lantern. `SceneTouches` tells them apart with UIKit recognisers; a SwiftUI tap layer over it blocks the hold. `-demo-treat` double-taps by itself.
- Scenes must stop when out of sight, and be one still picture under Reduce Motion. Shaders are SpriteKit source strings, compiled on the device; a mistake shows as a blank scene, not a build error, so look at a screenshot.
- Theme art comes from `design/themes.sh` (Codex draws it) and `design/cutout.py` (cuts it out into the asset catalog).
- Take colours from `Theme`; each has a light and a dark value. **White text sits on `Theme.fill` or `Theme.hero`, never on `Theme.accent`**, which is pale mint in dark mode.
- Anything drawn on a picture that doesn't change with the mode (cards, reports) needs a fixed colour.
- Use `cardSurface`, `SectionHeader`, `PrimaryButtonStyle`, `PressableStyle` and `readableWidth` before making new ones.
- Tap targets are at least 44 × 44 points. Every icon button has a label. Colour is never the only signal.
- Use text styles, not fixed sizes. At accessibility sizes, rows stack instead of cutting names off.
- Respect Reduce Motion. Outside the living scenes, motion explains a change; it doesn't decorate.
- Write plainly and briefly. Say what happened and what to do next. No jargon, no blame, no false promises.

## 6. What to do next

Highest first. Each item says how to know it's done.

### Fix
- [ ] **Real Apple Pay tap** *(owner)*. Tap a card at a store with the new build and the automation on. Done when the notification and Home show the right shop and amount. If nothing arrives, record the iOS version and what Shortcuts shows.
- [ ] **Filters at large text.** Activity's filter chips are cut off at the edge at `accessibility-large`, and so are the category and card names on Type it's second page ("Groc…", "Tran…"; `EXTRA="-demo-refund-details"`, screen `add`). Done when each is readable and at least 44 points tall.

- [ ] **"Paid back" is cut off in Activity.** At the ordinary text size, a payment friends paid back shows "$10.82 paid back · yo…" (screen `activity`, `EXTRA="-demo-removed-items"`, iPhone 17e). Done when the line reads whole at every size.
- [ ] **Bills and Split at large text.** At `accessibility-large`, Bills that repeat cuts names to "Elect…" and breaks "$84.20" over two lines (screen `repeating`); on Split the bill, the Evenly / By item switch is clipped and "Pay" breaks in two (screen `split`). Done when each reads whole.
- [ ] **Ghost bar at launch.** For a moment after opening, the system's own empty tab bar shows as a pale capsule above ours. Seen in a recording of a plain `-demo-wallet` launch, before and after the Undo change. Done when a recording of the launch has no such frame, on iPhone and iPad.
- [ ] **Refunds by voice or receipt.** Refunds can be typed (+, Type it, Refund), but Say it and Scan have no word for one: "got $20 back from Target" is read as $20 spent, by reading `VoiceAgent`; write the failing test first. Done when Say it offers a refund, and a refund receipt can be saved as one.

- [ ] **Say it, small things.** What you say stays the same size at `accessibility-large` while you talk; the × beside a friend's name on the review page is smaller than 44 points; and its totals read "$1250.00", without the comma the rest of the app writes (`VoiceAddSheet.money`). See them with screen `voice` and `-voice-demo "…"` or `-voice-text "…"`. Done when all three are right.

### Improve
- [ ] **Refund from a payment.** Payment details could offer Refund with the shop, category and card filled in, for all of it or part. Done when that takes two taps and the original stays as it was.
- [ ] **One-tap Apple Cash request on a real phone** *(owner)*. Built, but never run end to end. Make the shortcut from the steps in Ask, Apple Cash, Make it one tap; then request $1 from someone. Done when Apple's request opens with the right friend and amount. Record what the two blanks were called, whether Shortcuts returns to Little Wallet too early, and what a cancelled request reports.
- [ ] **A link for the Apple Cash shortcut** *(owner)*. Once it works, share the shortcut from the phone as an iCloud link and put it in `CashShortcut.link`, so other people add it with one tap instead of six steps.
- [ ] **Penny's requests** open a plain message. Done when they use `GetPaidSheet` too, so Apple Cash is offered everywhere.
- [ ] **Living themes on a real phone**: on an iPhone 17 Pro Max, 8 seconds of Home ran at about 60 frames a second. Still to do: measure battery and heat over ten minutes on Home in Aquarium and Night Market, and on the oldest supported iPhone available. Done when numbers are in the changelog.
- [ ] **When taps stop arriving**, say so. Settings shows the last tap; Home should suggest checking the automation after an unusually long gap for that person, without nagging.
- [ ] **Monthly budget**: one number, shown against the pace line, off until set. Penny can answer "am I on track?".
- [ ] **Backup and restore** to a file the person keeps. Payments live only on one device today. Done when an export restores payments, splits, bills, categories and receipts on a clean install.
- [ ] **Home Screen widget** with the month's total and the last payment. It needs shared storage (an App Group), which touches signing: *owner* first.
- [ ] **iPad**: Activity is one stretched column. Try a list with details beside it.
- [ ] **First launch**: one short screen offering the three ways to add a payment and the tap setup.
- [ ] **Other currencies**: `dollars()`, `Locale.dollars` and the reports assume US dollars, and every region now sees "$".
- [ ] **Try a comma keypad by hand.** On a simulator set to Germany, type "12,50" as a price in Scan, Say it, an item on Type it, and Split. Only the code that reads it is tested. Done when each saves $12.50. Needs someone at the Mac, since the simulator's tap tool refuses unattended runs.
- [ ] **VoiceOver pass** on the chart, split sheet and voice screen.
- [ ] **Big lists**: measure Home and Activity with 5,000 payments; `netted()` runs on every redraw.

### Before the App Store
- [ ] **Privacy policy** *(owner)*. The App Privacy link still opened Little Fridge's policy when last checked. Little Wallet needs its own, and labels that match what the app does now: no server or account. Speech is recognised on the device where iOS supports it, and by Apple otherwise (`VoiceListener`).
- [ ] **Store text and screenshots** *(owner)*. Remove PayPal and Venmo claims, and use the new screens. Check the age rating and content rights.
- [ ] **New TestFlight build** *(owner)*. Build 12 is the old version with PayPal; raise `CURRENT_PROJECT_VERSION` first.
- [ ] **Old server** *(owner)*. `little-wallet.onrender.com` still runs, and the app no longer uses it. Build 12 and the Devpost page do.

## 7. Screens to check, in turn

One per run; move the arrow to the next one.

Home · Activity · Payment details · Type it · Say it · → Scan a receipt · Split the bill · Friends · Penny · Bills that repeat · Categories · Reports and PDF · Apple Pay setup · Settings

Say it was finished on 2026-12-25 with `-voice-demo` and `-voice-text`, which need no microphone, so iOS's speech permission question doesn't cover the page. The iPhone 17 ignores dark and large text; use the iPhone 17e.

Try it empty, with one payment, with many, with long names, with a $0 tap, in dark mode, at large text, on iPad, and with the keyboard up.

## 8. Run log

Newest first, one line each: date, what changed, tests, commit.

- 2026-12-25: Say it reads amounts over a hundred, in words or as "$1,250" (it saved $250), and its review page no longer cuts prices off. 150 tests passed, as US and as Germany.
- 2026-12-25: A split stays with its payment after its items are removed, so "paid back" no longer disappears. 147 tests passed, as US and as Germany.
- 2026-12-25: Reminders stop asking for an old share: when a split payment's amount changed, Friends, the split page and Penny suggest splitting again first. 143 tests passed, as US and as Germany.
- 2026-12-24: Undo for a few seconds after deleting a payment (with its receipt), a split or a repeating bill. 140 tests passed, as US and as Germany.
- 2026-12-24: Amounts read and show the same in every region; "12,50" on a receipt is no longer $1,250. Four tests failed at the start. 135 tests passed, as US and as Germany.
- 2026-12-24: Refunds: typed with Spent/Refund, they lower the month, category, report and Penny's answers. 134 tests passed.
- 2026-12-23: One-tap Apple Cash request through a shortcut; no app name in what friends receive. 123 tests passed.
- 2026-12-23: One Ask page for Apple Cash, a message or a friendly reminder. 116 tests passed.
- 2026-12-23: After an edit changes a split payment's amount, the app says so and splits it again, keeping what friends paid. 112 tests passed.
- 2026-12-23: Double-tap feeds the fish or releases a wish lantern. 105 tests passed.
- 2026-12-23: Aquarium and Night Market themes with a picker in Settings; 11 review bugs fixed. 104 tests passed.
- 2026-12-23: PayPal, Venmo and the server removed; new tabs, dark mode, Activity and Settings; taps show what was spent; 18 review bugs fixed. 94 tests passed.
