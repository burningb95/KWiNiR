pragma Singleton
import Quickshell

Singleton {
    id: root
    /**
     * @param { string } summary 
     * @returns { string }
     */
    function findSuitableMaterialSymbol(summary = "") {
        const defaultType = 'chat';
        if (summary.length === 0) return defaultType;

        const keywordsToTypes = {
            'reboot': 'restart_alt',
            'record': 'screen_record',
            'battery': 'power',
            'power': 'power',
            'screenshot': 'screenshot_monitor',
            'welcome': 'waving_hand',
            'time': 'scheduleb',
            'installed': 'download',
            'configuration reloaded': 'reset_wrench',
            'unable': 'question_mark',
            "couldn't": 'question_mark',
            'config': 'reset_wrench',
            'update': 'update',
            'ai response': 'neurology',
            'control': 'settings',
            'upsca': 'compare',
            'music': 'queue_music',
            'install': 'deployed_code_update',
            'input': 'keyboard_alt',
            'preedit': 'keyboard_alt',
            'startswith:file': 'folder_copy', // Declarative startsWith check
        };

        const lowerSummary = summary.toLowerCase();

        for (const [keyword, type] of Object.entries(keywordsToTypes)) {
            if (keyword.startsWith('startswith:')) {
                const startsWithKeyword = keyword.replace('startswith:', '');
                if (lowerSummary.startsWith(startsWithKeyword)) {
                    return type;
                }
            } else if (lowerSummary.includes(keyword)) {
                return type;
            }
        }

        return defaultType;
    }

    /**
     * @param { number | string | Date } timestamp 
     * @returns { string }
     */
    function getFriendlyNotifTimeString(timestamp) {
        if (!timestamp) return '';
        const messageTime = new Date(timestamp);
        const now = new Date();
        const diffMs = now.getTime() - messageTime.getTime();

        // Less than 1 minute
        if (diffMs < 60000)
            return 'Now';

        // Same day - show relative time
        if (messageTime.toDateString() === now.toDateString()) {
            const diffMinutes = Math.floor(diffMs / 60000);
            const diffHours = Math.floor(diffMs / 3600000);

            if (diffHours > 0) {
                return `${diffHours}h`;
            } else {
                return `${diffMinutes}m`;
            }
        }

        // Yesterday
        if (messageTime.toDateString() === new Date(now.getTime() - 86400000).toDateString())
            return 'Yesterday';

        // Older dates
        return Qt.formatDateTime(messageTime, "MMMM dd");
    }

    /**
     * KWin port: app text with nothing left in it that Qt would fetch. Qt Quick's styled/rich
     * text loads http(s) images, so any app or website could make the bar load a remote one the
     * moment a notification arrived (a read receipt / IP leak — verified with a local server).
     * Besides <img>, rich text loads background= attributes and CSS url() / @import, and its
     * parser reads attributes after any "<". So once the text has any of those, every tag is
     * rebuilt: bare formatting, links and local images stay (file paths, file://, inline
     * data:image), other attributes and unknown tags go, a "<" that opens no tag becomes "‹".
     */
    readonly property var _plainTags: ["b", "i", "u", "s", "em", "strong", "small", "big", "sub", "sup", "br", "hr", "p",
        "div", "span", "center", "font", "tt", "code", "kbd", "pre", "ul", "ol", "li", "table", "tr", "td", "th",
        "blockquote", "h1", "h2", "h3", "h4", "h5", "h6"]
    function stripRemoteImages(text) {
        const str = String(text ?? "")
        if (!/<\s*(img|style|link)|(style|background)\s*=/i.test(str)) return str
        const attr = (tag, name) => {
            const m = tag.match(new RegExp("\\s" + name + "\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s\"'>]+))", "i"))
            return m ? String(m[1] ?? m[2] ?? m[3] ?? "").trim().replace(/"/g, "&quot;") : ""
        }
        return str.replace(/<style\b[\s\S]*?<\/style\s*>/gi, "").replace(/<([^<>]*)(>?)/g, (tag, inner, end) => {
            const m = end ? inner.match(/^(\/?)([a-z][a-z0-9]*)(?=[\s\/]|$)/i) : null
            if (!m) return end && /^[!?]/.test(inner) ? "" : "‹" + inner + end
            const name = m[2].toLowerCase()
            if (name === "img") {
                const src = attr(tag, "src")
                if (m[1] || !/^(file:|\/(?!\/)|data:image\/)/i.test(src)) return ""
                const size = ["width", "height"].map(k => [k, attr(tag, k)]).filter(e => /^\d+$/.test(e[1]))
                return `<img src="${src}"${size.map(e => ` ${e[0]}="${e[1]}"`).join("")}>`
            }
            if (name === "a") return m[1] ? "</a>" : `<a href="${attr(tag, "href")}">`
            return _plainTags.includes(name) ? `<${m[1]}${name}>` : ""
        })
    }

    function processNotificationBody(body, appName) {
        let processedBody = body
        
        // Clean Chromium-based browsers notifications - remove first line
        if (appName) {
            const lowerApp = appName.toLowerCase()
            const chromiumBrowsers = [
                "brave", "chrome", "chromium", "vivaldi", "opera", "microsoft edge"
            ]

            if (chromiumBrowsers.some(name => lowerApp.includes(name))) {
                const lines = body.split('\n\n')

                if (lines.length > 1 && lines[0].startsWith('<a')) {
                    processedBody = lines.slice(1).join('\n\n')
                }
            }
        }

        processedBody = stripRemoteImages(processedBody).replace(/<img/gi, '\n\n<img');
        
        return processedBody
    }
}
