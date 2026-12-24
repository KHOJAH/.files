import Quickshell
import Quickshell.Io
import "components"
import "modules"

ShellRoot {
    Bar { id: mainBar; sharedColors: barPalette }

    NowPlayingCard { colors: barPalette; hovered: mainBar.musicHover }

    PowerMenu { colors: barPalette }
    AppLauncher { colors: barPalette }
    QuickNotes { colors: barPalette }
    PkgManager { colors: barPalette }
    ControlCenter { colors: barPalette }
    PdfViewer { colors: barPalette }
    PassPrompt { colors: barPalette }
    Wallshelf { colors: barPalette }
    WorkspaceViewer { colors: barPalette }
    AudioVisualizer { colors: barPalette }
    ActivityDashboard { colors: barPalette }
    QuickSettings { colors: barPalette }
    CaptureBar { colors: barPalette }
    FloatingDock { colors: barPalette }
    VolumeMixer { colors: barPalette }

    Colors { id: barPalette }
}
