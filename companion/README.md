# Tartarus Deck Companion for Windows

[Download the compiled Windows x64 companion](https://github.com/UnguIate/tartarus/releases/latest/download/TartarusDeckCompanion-Windows-x64.zip)

Use this optional app with a Tartarus V2 Pro in analogue stick mode. It measures the direction your thumb naturally pushes forward and shows the corrected direction beside it. You can also send the corrected stick to WoW with Tartarus Deck 1.48.0 or newer.

![A right-leaning physical stick input and the corresponding straight-ahead corrected input at the same strength.](forward-guide.png)

## Set your forward direction

1. Download the Windows ZIP above, choose **Extract All**, then open **TartarusDeckCompanion.exe**. The Windows x64 build includes its .NET runtime.
2. In Synapse, set the thumbstick to **Analogue**. Leave the keypad connected. The blue **Physical** dial shows the stick as Windows reads it.
3. Choose **Set my forward**. Let the stick centre, then hold it steadily in your comfortable forward position. The green **Corrected** dial should now point straight up. You can fine-tune the offset using the numeric field.

Calibration and the two dials work without a virtual controller driver. The app saves the angle locally in `%LOCALAPPDATA%\Tartarus Deck\forward-angle.txt`.

## Use the corrected stick in WoW

1. Install the publisher's signed **ViGEmBus 1.22.0** driver if you want steering. This is the project's final release. The desktop app starts with steering disconnected. [Official driver](https://github.com/nefarius/ViGEmBus/releases/tag/v1.22.0) · [Upstream support status](https://docs.nefarius.at/projects/ViGEm/End-of-Life/)
2. In WoW, enable gamepad input and choose the add-on's **Analog preset**. With your character stopped and out of combat, disconnect any other Xbox 360 controllers or emulators. Type **`/tartarus pair`** to start pairing.
3. In the companion, choose **Enable steering** and let the stick centre. Within 60 seconds, return to WoW and type **`/tartarus pair`** again to confirm. Test forward, right and a partial push in a safe spot. You can also use the pairing button under **Compass → Stick calibration**.
4. Minimize or close the window to keep playing. Double-click the gold keypad in the Windows notification area to reopen it, or launch the app again. Right-click the tray icon for **Disconnect steering** or **Exit companion**. To return to your previous controller selection, type **`/tartarus unpair`** and choose **Disconnect steering** in the companion. Repeat pairing after a WoW reload, a new session or a reconnect.

The public app supports analogue input. Choose ESDF, WASD or a digital D-pad directly in the add-on and Synapse. Automatic Synapse profile switching and four-way key translation are outside this public build. If another Tartarus helper is already running, exit it before opening this app.

## Build and test

On 64-bit Windows with PowerShell 7 and the .NET 10 SDK, run from the repository root:

```powershell
./companion/package.ps1 -OutputDirectory ./dist
```

Packaging runs the offline checks on the executable extracted from the finished ZIP. These cover forward capture, rotation at different stick strengths, control pass-through and conflicting controller states. Physical steering requires a real keypad, the driver and a WoW pairing.
