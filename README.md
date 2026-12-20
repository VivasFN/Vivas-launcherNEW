# Vivas Launcher

Vivas Launcher is a community launcher for modded Fortnite (Chapter 2 Season 4). It does not need admin rights.

## Download the app

1. Click the green **Code** button at the top of this page.
2. Click **Download ZIP**.
3. Extract the ZIP file.
4. Open the `VivasLauncher` folder.
5. Double-click **Run Vivas Launcher.bat**.

Windows may show a security warning. Click **More info**, then **Run anyway**.

## Add the game files

Put your modded Fortnite files in the `VivasLauncher` folder, or in the `Modded-Game` folder. The **Launch** button looks for one of these files:

- `FortniteClient-Win64-Shipping.exe`
- `VivasFortnite.exe`
- `Fortnite.exe`

## Update notification

The launcher checks GitHub each time it starts. When a newer version is on GitHub, an update popup opens. Click **Update Now** to download the new files. Then click **Restart Now**.

## Vivas Settings tab

- **Potato Graphics**: sets every graphics quality option to the lowest preset and sets resolution quality to 50 percent, for more FPS. Turn it off to set the graphics back to normal.
- **In-Game Stretch Resolution**: drag the slider to pick the game width, from 1440 (4:3, max stretch) to 1920 (16:9, native). The height stays at 1080.

The launcher saves these settings to the game `GameUserSettings.ini` file. Press **Launch** to apply them in game.

## Files

- `VivasLauncher/VivasLauncher.ps1` - the launcher app (PowerShell and WinForms).
- `VivasLauncher/Run Vivas Launcher.bat` - start file for the launcher.
- `version.json` - the current version that the launcher reads to check for updates.
- `VivasLauncher/README.txt` - short help text.

## How to release a new version

1. Change `$LauncherVersion` in `VivasLauncher/VivasLauncher.ps1`.
2. Change `version` in `version.json` to the same value.
3. Write the changes in `notes`.
4. Commit and push to the `main` branch.

The launcher downloads update files from the `main` branch of this repository.

Not affiliated with Epic Games. Fortnite is a trademark of Epic Games, Inc.
