# EzFlow RS Base Shear Scale for ETABS 21 – 23

Made by **Mohamed Ashraf** [![LinkedIn](https://img.shields.io/badge/LinkedIn-Mohamed%20Ashraf-0A66C2?logo=linkedin&logoColor=white)](https://www.linkedin.com/in/mohamed-ashraf174) · MIT License

[اقرأ التعليمات بالعربي](README.ar.md)

An ETABS plugin that scales **response-spectrum load cases** so that their base shear reaches a chosen share of the **static (equivalent lateral force) base shear**. It pairs each RS case with its static case, shows every factor before anything is written, and can undo the last run.

![EzFlow RS Base Shear Scale window](docs/screenshot.png)

## What you need
- Windows and **ETABS 21, 22 or 23**. The installer finds every supported version on the PC and adds the plugin to each one.
- ETABS 22 and 23 run on .NET 8 and ETABS 21 on .NET Framework 4.8, so the package holds one build for each.
- A model with response-spectrum cases and linear static seismic cases, analysed.
- No administrator rights.

## Install
1. Download `EzFlowRSScale-v1.0.zip` from **Releases** on this page.
2. Right-click the file, choose **Extract All**, and open the extracted folder. Do not run the installer from inside the zip.
3. **Close ETABS.**
4. Double-click `Install.bat`. If Windows shows "Windows protected your PC", choose **More info**, then **Run anyway**.
5. When you see the green "Installed" line, open ETABS. The plugin is in **Tools › EzFlow RS Base Shear Scale**.

If a version shows "open it once and close it", that ETABS has never been started on this PC. Start it once, close it, and run `Install.bat` again.

ETABS may show a *Plugin Warning* when you start the plugin. This is its standard message for third-party plugins; choose **Yes** to continue.

To update, close ETABS and run the new `Install.bat`.

## Use
1. **Save a copy of your model.**
2. Run the analysis.
3. Open **Tools › EzFlow RS Base Shear Scale**.
4. Enter the **target** (dynamic ÷ static base shear, %) your code requires, e.g. 100 for ASCE 7-16 / 7-22 or 85 for ASCE 7-10.
5. Check the table. Each response-spectrum case has a row; the plugin guesses its **direction** and its **static case** (e.g. RSX ↔ EX). Change either one from the drop-down lists if needed.
6. Check **V STATIC**, **V RS**, **FACTOR** and **SF NOW → NEW**. Untick any case you do not want to change.
7. Click **Scale N cases**.
8. Run the analysis again and open the plugin: every row should show **Meets target**.

**Locked model:** the plugin asks before unlocking it. Unlocking deletes the analysis results, so run the analysis again after scaling.

**Undo last run** puts back the scale factors the last run replaced. Keep the model at the same path and file name, because the undo is found by them.

## How the factor is calculated
```
target  = (target % ÷ 100) × V static
factor  = target ÷ V RS
new SF  = old SF × factor          (for every component of the case)
```
- **V static** and **V RS** are the peak |FX| (direction X) or |FY| (direction Y) base reactions of the last analysis, in the model's present force unit.
- With **Never scale a case down** ticked (the default), a case already above the target keeps its factors (factor = 1).

**Example:** V static = 4215 kN, V RS = 3388 kN, target 100 %. Factor = 4215 ÷ 3388 = 1.244, so a scale factor of 1.635 becomes 2.034.

**How the pairs are guessed:**
- Direction: from the first component of the RS case: U1 → X, U2 → Y (swapped when its angle is 90°).
- Static case: a linear static case made of *Quake* load patterns whose name contains the same direction letter, e.g. EX, EQX. Cases with eccentricity in the name (EX+e, EX-e) are only used when nothing else matches.

## Tested versions
| ETABS | Build | Status |
|---|---|---|
| 21 | .NET Framework 4.8 | Installs and loads; calculation and writing tested on a simulated model |
| 22, 23 | .NET 8 | Built against the ETABS 22+ API and tested outside ETABS; not yet tested inside ETABS 22 or 23 |

If you use it, please report the result in **Issues**.

## Engineering note
The target percentage, the choice of static case and the method of combining directions come from your design code; the plugin does not choose them. Every component of a case is scaled, including cases that load both U1 and U2. Check the base reactions after the new analysis. The design engineer is responsible for the final values. The software is provided as is, without warranty (see [LICENSE](LICENSE)).

## Problems

| Problem | What to do |
|---|---|
| The plugin is not in the Tools menu | Close ETABS, run `Install.bat` again and check that your version is listed in green |
| "No ETABS 21, 22 or 23 found" | ETABS is installed in a folder the installer does not know. Open an Issue with the folder path |
| "Close ETABS first" | Close every ETABS window. If it still appears, end ETABS in Task Manager |
| "EzFlowRSScale.dll not found" | Extract the whole zip before running `Install.bat` |
| Every row shows **No results** | Run the analysis (from the plugin or from ETABS) |
| A row shows **Pick static case** | No static seismic case matched by name: choose it from the list |
| **Run analysis** fails | Save the model in ETABS first |

For anything else, open an **Issue** with your ETABS version and a screenshot. Do not upload confidential models.

## Uninstall
Close ETABS, open PowerShell in the extracted folder and run:
```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall
```

## Build from source
You need the .NET 8 SDK (or later), ETABS 21 for the `ETABSv1.dll` reference, and a CSI product of 2024 or later (ETABS 22+, SAFE 22+ or SAP2000 26+) for the .NET 8 `CSiAPIv1.dll`.
```powershell
.\build.ps1             # creates dist\net48 (ETABS 21) and dist\net8 (ETABS 22-23)
.\install.ps1           # installs the build; close ETABS first
```

| File | Purpose |
|---|---|
| `src/EtabsData.cs` | Reads load cases and base reactions from ETABS, writes scale factors |
| `src/MainWindow.xaml(.cs)` | Window, pairing and factor calculation |
| `src/Backup.cs` | Undo data |

## Author and license
Mohamed Ashraf, [LinkedIn](https://www.linkedin.com/in/mohamed-ashraf174). Questions and suggestions are welcome through **Issues** or LinkedIn.

Based on an original tool by Bothaina Osama.

Released under the [MIT License](LICENSE): you may use, change and share it, including commercially, as long as the copyright notice is kept.
