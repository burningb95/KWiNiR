pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common

/**
 * KWin port: the store behind the left sidebar's Quick Note (up to 5 notes).
 * There is one sidebar per monitor and each keeps its content loaded after closing, so
 * the notes live here once; a copy per sidebar overwrote what another one had saved.
 * The widget keeps only its own view state (which note is shown).
 * Stored in <state>/quicknotes.json, separate from the shared Notepad service.
 */
Singleton {
    id: root

    readonly property int maxNotes: 5
    property var notes: []          // [{ text, pinned, updated }]
    property bool loaded: false

    function pinnedCount(list): int {
        let n = 0
        while (n < list.length && list[n].pinned) n++
        return n
    }

    // Pinned first (stable), at most maxNotes, exactly one blank compose slot while there's room.
    function normalized(list): var {
        const pinned = list.filter(n => n.pinned)
        let seenBlank = false
        const rest = list.filter(n => {
            if (n.pinned) return false
            if ((n.text ?? "") !== "") return true
            if (seenBlank) return false   // erased notes don't pile up as extra blanks
            seenBlank = true
            return true
        })
        let out = pinned.concat(rest).slice(0, root.maxNotes)
        const hasBlank = out.some(n => !n.pinned && (n.text ?? "") === "")
        if (!hasBlank && out.length < root.maxNotes) {
            const pc = root.pinnedCount(out)
            out.splice(pc, 0, { text: "", pinned: false, updated: Date.now() })
        }
        return out
    }

    /** Save once typing pauses. */
    function saveSoon(): void { saveTimer.restart() }

    function save(): void {
        if (!root.loaded) return
        saveTimer.stop()
        const stored = root.notes
            .filter(n => n.pinned || (n.text ?? "") !== "")
            .map(n => ({ text: n.text ?? "", pinned: !!n.pinned, updated: n.updated ?? 0 }))
        store.setText(JSON.stringify({ version: 1, notes: stored }, null, 2))
    }

    Timer {
        id: saveTimer
        interval: 500
        onTriggered: root.save()
    }

    FileView {
        id: store
        path: Qt.resolvedUrl(`${Directories.stateUserPath}/quicknotes.json`)
        printErrors: false
        onLoaded: {
            let list = []
            try {
                const data = JSON.parse(store.text())
                list = Array.isArray(data?.notes) ? data.notes : []
            } catch (e) {
                console.warn("[QuickNotes] unreadable quicknotes.json, starting empty:", e.message)
            }
            root.notes = list
                .filter(n => n && typeof n === "object")
                .map(n => ({ text: String(n.text ?? ""), pinned: !!n.pinned, updated: Number(n.updated) || 0 }))
            root.loaded = true
        }
        onLoadFailed: error => {
            root.notes = []
            root.loaded = true
        }
    }

    Component.onDestruction: if (saveTimer.running) root.save()
}
