# Little Wallet

A private spending tracker for iPhone and iPad. Tap to pay, and Little Wallet shows what you spent. Type it, say it or scan a receipt for everything else, split bills with friends, and ask Penny where the money went.

No account, no server, no bank login. Payments, receipts and splits stay on your device.

<p align="center"><img src="docs/images/banner.png" alt="Little Wallet card designs in green, cream, coral and black" width="720"></p>

<p align="center">
  <img src="docs/images/01-home.png" alt="Home: spent in December, with a day-by-day line and categories" width="240">
  <img src="docs/images/07-tap.png" alt="A notification: You spent $9.44 at Chipotle" width="240">
  <img src="docs/images/02-activity.png" alt="Activity: every payment by day, with search and filters" width="240">
</p>
<p align="center">
  <img src="docs/images/03-friends.png" alt="Friends: who owes you and how much" width="240">
  <img src="docs/images/04-penny.png" alt="Penny writing reminders to two friends" width="240">
  <img src="docs/images/06-dark.png" alt="Home in dark mode" width="240">
</p>

**Three themes.** In Aquarium, the month fills a tank: the water stays level as you tilt the phone, and the line on the glass is all of last month. In Night Market, each lantern is something you spend on, and glows brighter the more it took.

<p align="center">
  <img src="docs/images/08-aquarium.png" alt="Aquarium theme: December's spending as the water level in a tank of fish" width="240">
  <img src="docs/images/09-night-market.png" alt="Night Market theme: a lantern for each of the top five categories" width="240">
</p>

Screenshots use made-up data.

## What it does

- **Apple Pay taps.** A Shortcuts automation you set up once saves each tap. You see "You spent $9.44 at Chipotle" and the month so far.
- **Type it, say it, scan it.** A big keypad, a spoken sentence ("Uber 18 dollars"), or a receipt photo read on the device, line by line.
- **The month at a glance.** Your spending day by day against last month, and where it went.
- **Bills that repeat.** Rent and subscriptions add themselves when due. Pause or stop them any time.
- **Split the bill.** Evenly or by item, with tax and tip shared fairly and every cent accounted for. Ask friends in Messages, then mark them paid.
- **Penny.** Ask "how much did I spend on groceries?" or "remind everyone". She answers from your payments and writes the message; you send it.
- **Reports.** PDF and other formats, with your choice of colour and logo.

## Good to know

- Little Wallet can't read your Wallet history. Taps depend on Apple's Shortcuts automation, which sometimes sends a tap late, without an amount, or not at all. A tap without an amount is saved, and you're asked for it.
- Online and in-app purchases aren't taps. Add those yourself.
- It can't see money arrive or move money. You mark a friend's share as paid.
- Speech is recognised on the device where iOS supports it for your language. Otherwise Apple's speech service does it.
- Payments are only on your device, so deleting the app deletes them.

## Build it

You need a Mac with Xcode 27 and iOS 17 or later. Open `LittleWallet.xcodeproj` and run the `LittleWallet` scheme, or:

```bash
scripts/test.sh                                   # build and run every test
scripts/shots.sh "iPhone 17" light home activity  # screenshots with made-up data
```

To try it with made-up data, add `-demo-wallet` to the scheme's launch arguments. The project file comes from `project.yml`: run `xcodegen generate` after adding files.

Written in SwiftUI with Swift Charts, App Intents, Vision and Speech. Penny uses Apple's on-device model where there is one, and plain rules everywhere else.

## Working on it

[AGENTS.md](AGENTS.md) has the rules, the code map, the design guide and what comes next. [AGENT-CHANGELOG.md](AGENT-CHANGELOG.md) has the history. The earlier hackathon version is the tag `paypal-hackathon`.

## License

[MIT](LICENSE)
