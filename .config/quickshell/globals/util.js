.pragma library

// QML list properties (ObjectModel.values, notification actions) -> plain JS
// array, so filter / find / sort are available.
function arr(list) {
    let a = [];
    for (let i = 0; i < (list ? list.length : 0); i++) a.push(list[i]);
    return a;
}

// "key=value" line -> [key, value], or null.
function kv(line) {
    let i = line.indexOf("=");
    return i < 0 ? null : [line.slice(0, i), line.slice(i + 1).trim()];
}

// Seconds -> "3:07" (track times).
function clock(seconds) {
    if (!(seconds > 0)) return "0:00";
    let s = Math.floor(seconds % 60);
    return Math.floor(seconds / 60) + ":" + (s < 10 ? "0" : "") + s;
}

// Seconds -> "2 h 5 min" / "45 min".
function duration(seconds) {
    let m = Math.round(seconds / 60);
    if (m < 60) return m + " min";
    let h = Math.floor(m / 60);
    return m % 60 ? h + " h " + (m % 60) + " min" : h + " h";
}
