# Fortitude: setup on your Mac

## What you need
- A Mac with **Xcode 16 or newer** (free, Mac App Store)
- Your iPhone + cable
- Your Apple ID

---

## Step 1: Open the project
1. Unzip `Fortitude.zip`.
2. Double-click `Fortitude.xcodeproj`.
3. Wait until Xcode stops loading (top bar).

## Step 2: Sign with your Apple ID
1. Xcode menu → **Settings → Accounts** → **+** → Apple ID → sign in.
2. Click the blue **Fortitude** project (top left).
3. Tab **Signing & Capabilities**.
4. **Team** → pick *Your Name (Personal Team)*.

If you see a red error about the **Bundle Identifier**:
change `app.fortitude.personal.k7q2` to something unique,
e.g. `app.fortitude.yourname`.

## Step 3: Try it on the Mac first (Simulator)
1. Top bar: pick any **iPhone** simulator.
2. Press **▶︎ Run** (or ⌘R).
3. The app opens in a fake iPhone on your screen.

## Step 4: Put it on your iPhone
1. Plug in your iPhone. Tap **Trust** on the phone.
2. iPhone: **Settings → Privacy & Security → Developer Mode → On**. Restart.
3. Xcode top bar: pick **your iPhone**.
4. Press **▶︎ Run**.
5. First time only, on the iPhone:
   **Settings → General → VPN & Device Management** → your Apple ID → **Trust**.
6. Press ▶︎ Run again.

## ⚠️ The 7-day rule
With a free Apple ID, the app stops opening after **7 days**.
Fix: plug in, press ▶︎ Run. Your data stays.
(Paid Apple Developer account = 1 year instead.)

---

## What's in the app

| Tab | What it does |
|---|---|
| **Today** | Today's session(s). Tennis + gym on one day = two tabs at the top. 📅 icon = Plan my week. ⇄ = swap today. Gear = Settings. |
| **Library** | 58 exercises with images and form cues. Progressions (easy → hard). |
| **Progress** | Week streak, 12-week grid, history, body weight graph. |
| **Coach** | Pick body part + pain + warning signs → safe / avoid lists. Optional AI. |

### Plan my week (📅 icon on Today)
1. Tap your **tennis days** (default Fri, Sat, Sun).
2. Tap the days you **could** go to the gym.
3. Pick **2, 3 or 4** gym sessions and the **minutes** per day.
4. Pick how busy school is: **Normal / Busy / Exams**.
5. The plan updates right away. **Tap any day** to change it by hand.
6. Tap **Use this plan**.

Optional: type a note ("exam Thursday", "sore legs") and tap **Suggest with AI**.

Time per day changes the workout:
| Minutes | You get |
|---|---|
| 30 | Main exercises + 1 core |
| 45 | No extras |
| 60 | Full session |
| 75–90 | Full + cool-down stretches |

### Look (gear icon)
- **Colour:** Ink (black & white) or Tennis green.
- **App icon:** Ensō, Ensō + 忍, or 忍 (endure). Tap to switch.

### Tips
- **Logging:** sets are pre-filled with last time's numbers. Usually you only tap ✓.
- **Your plan:** gear icon → Weekly plan. The app warns if legs come the day after tennis.
- **Calisthenics level:** gear icon → Calisthenics levels. Or open an exercise → "Make this my level".
- **Own photos:** open any exercise → "Add your own photo". Do this for Lu raises, Cuban press, Y-T-W, Copenhagen plank, pike push-up, scap push-up, sleeper stretch (no free images exist).

### AI coach (optional)
1. Make a key at console.anthropic.com (needs a small prepaid credit).
2. App → gear icon → paste key → Save.
3. Coach tab → Get advice → "Ask AI coach".

The app itself always checks warning signs first. It tells you to see a doctor or physio if needed, with or without AI.

---

## If something goes wrong
- **Build error in red?** Copy the first red message and send it to Claude.
- **Project won't open?** Your Xcode is too old. Update Xcode.

## Folder map
```
Fortitude/
  App/        start of the app + tabs
  Models/     exercises, weekly plan, saved data
  Services/   injury rules, AI, Keychain
  Views/      all screens
  Resources/  exercises.json + images
```
Images: free-exercise-db by yuhonas (public domain).
Logo kanji font: Ma Shan Zheng (SIL Open Font License).
