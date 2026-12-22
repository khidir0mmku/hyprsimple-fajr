import QtQuick
import Quickshell
import Quickshell.Io

// Backend service for creating user themes from a wallpaper image.
// Keeps Process execution out of QML dialog UI components.
Item {
    id: root

    readonly property bool picking: filePickerProcess.running
    readonly property bool creating: createProcess.running

    property string _pendingName: ""

    signal wallpaperPicked(string path)
    signal pickerError(string message)
    signal created(string themeName)
    signal failed(string message)

    function pickWallpaper() {
        if (filePickerProcess.running) return
        filePickerProcess.running = true
    }

    function createTheme(name, wallpaperPath) {
        if (createProcess.running) return
        const cleanName = (name ?? "").trim()
        const cleanPath = (wallpaperPath ?? "").trim()
        if (cleanName === "" || cleanPath === "") {
            root.failed("Enter a theme name and select a wallpaper image.")
            return
        }
        root._pendingName = cleanName
        createProcess.command = [
            Quickshell.env("HOME") + "/.local/bin/fajr-new-theme.sh",
            cleanName,
            cleanPath
        ]
        createProcess.running = true
    }

    Process {
        id: filePickerProcess
        command: [
            "sh",
            "-c",
            "if command -v zenity >/dev/null 2>&1; then "
                + "exec zenity --file-selection --title=\"Select Wallpaper\" "
                + "--file-filter=\"Images | *.jpg *.jpeg *.png *.webp *.JPG *.JPEG *.PNG *.WEBP\"; "
                + "elif command -v kdialog >/dev/null 2>&1; then "
                + "exec kdialog --getopenfilename \"$HOME\" "
                + "\"Images (*.jpg *.jpeg *.png *.webp *.JPG *.JPEG *.PNG *.WEBP)\"; "
                + "else echo \"Install zenity or kdialog to pick a wallpaper file.\" >&2; exit 127; fi"
        ]
        stdout: StdioCollector { id: pickerOut }
        stderr: StdioCollector { id: pickerErr }
        onExited: exitCode => {
            const picked = pickerOut.text.trim()
            const err = pickerErr.text.trim()
            if (exitCode === 0 && picked !== "") {
                root.wallpaperPicked(picked)
            } else if (exitCode !== 0 && err !== "") {
                root.pickerError(err)
            }
        }
    }

    Process {
        id: createProcess
        stdout: StdioCollector { id: createOut }
        stderr: StdioCollector { id: createErr }
        onExited: exitCode => {
            const name = root._pendingName
            root._pendingName = ""
            if (exitCode === 0) {
                root.created(name)
            } else {
                const detail = createErr.text.trim() || createOut.text.trim()
                    || `Theme creation failed (exit ${exitCode}).`
                root.failed(detail)
            }
        }
    }
}
