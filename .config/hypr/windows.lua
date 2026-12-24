-- =============================================================================
-- windows.lua — window actions with more than one step
--
--   togglePin()      pin on all workspaces, floating first if needed
--   floatCentered()  float at the overlay size, centered (the login terminal)
--   balance()        tiles in equal columns; again = other number of columns
--   barMoved(edge)   floating windows follow the bar (QuickShell calls this)
--
-- Bound in keybinds.lua. LARGE is shared with rules.lua.
-- =============================================================================

local M = {}

-- Overlay-sized windows: share of the monitor (= QuickShell overlayFraction)
M.LARGE = 0.75

local win = hl.dsp.window
local function run(dispatcher) return hl.dispatch(dispatcher) end

local function osd(icon, text)
    run(hl.dsp.exec_cmd("quickshell ipc call shell osdText " .. icon .. " '" .. text .. "'"))
end

-- Hyprland refuses to move, size or pin maximized and fullscreen windows,
-- without a word on screen.
local function leaveFullscreen(w)
    if w.fullscreen == 0 then return end        -- 1 maximized, 2 fullscreen
    run(win.fullscreen({ mode = w.fullscreen == 1 and "maximized" or "fullscreen", action = "unset", window = w }))
end

-- -----------------------------------------------------------------------------
-- Pin
-- -----------------------------------------------------------------------------

-- Tiled windows cannot be pinned: float first. Unpinning puts a window that
-- was tiled back into the tiles of the current workspace.
local tiledBeforePin = {}               -- window address -> true

function M.togglePin()
    local w = hl.get_active_window()
    if not w then return end
    local pin = not w.pinned
    if pin then
        leaveFullscreen(w)
        tiledBeforePin[w.address] = not w.floating or nil
        run(win.float({ action = "enable", window = w }))
    end
    run(win.pin({ action = pin and "enable" or "disable", window = w }))
    if not pin and tiledBeforePin[w.address] then
        tiledBeforePin[w.address] = nil
        run(win.float({ action = "disable", window = w }))
    end
    osd("󰐃", pin and "Pinned" or "Unpinned")
end

-- -----------------------------------------------------------------------------
-- Float centered
-- -----------------------------------------------------------------------------

function M.floatCentered()
    local w = hl.get_active_window()
    local mon = w and w.monitor
    if not mon then return end
    leaveFullscreen(w)
    run(win.float({ action = "enable", window = w }))
    run(win.resize({
        x = math.floor(mon.width / mon.scale * M.LARGE),
        y = math.floor(mon.height / mon.scale * M.LARGE),
        window = w,
    }))
    run(win.center({ window = w }))
end

-- -----------------------------------------------------------------------------
-- Balance
-- -----------------------------------------------------------------------------

local MAX_COLUMNS = 4
-- Outer tiles are one gaps_in (4) wider than inner ones: still equal. Less
-- than one resize step (40).
local TOLERANCE = 10

local function near(a, b) return math.abs(a - b) <= TOLERANCE end

-- n windows over c columns, reading order; the last columns take the extras.
local function distribute(tiles, c)
    local cols, i = {}, 1
    for col = 1, c do
        local size = #tiles // c + (col > c - #tiles % c and 1 or 0)
        cols[col] = table.move(tiles, i, i + size - 1, 1, {})
        i = i + size
    end
    return cols
end

-- The tiles as columns (tiles sorted by x, y), or nil when they do not form
-- any. Second result: columns and the windows in each are equal already.
local function readColumns(tiles)
    local cols, equal = {}, true
    for _, w in ipairs(tiles) do
        local col = cols[#cols]
        if col and near(col[1].at.x, w.at.x) then
            if not near(col[1].size.x, w.size.x) then return nil end
            equal = equal and near(col[1].size.y, w.size.y)
            col[#col + 1] = w
        else
            equal = equal and (not col or near(cols[1][1].size.x, w.size.x))
            cols[#cols + 1] = { w }
        end
    end
    return cols, equal
end

-- Dwindle only splits the focused window, and its split tree cannot be read.
-- So the tree is built again around the focused window: everything else floats
-- for a moment (no frame is drawn in between), then each window is split off
-- with the ratio that leaves equal shares.
local function build(cols, focused)
    -- Build with the focused window first and trade places at the end
    local first = cols[1][1]
    for _, col in ipairs(cols) do
        for i, w in ipairs(col) do
            if w == first then col[i] = focused elseif w == focused then col[i] = first end
        end
    end

    for _, col in ipairs(cols) do
        for _, w in ipairs(col) do
            if w ~= focused then run(win.float({ action = "enable", window = w })) end
        end
    end

    -- Next to the focused window, which keeps `share` - 1 of `share` parts
    local function split(w, side, share)
        run(hl.dsp.layout("preselect " .. side))
        run(win.float({ action = "disable", window = w }))
        if w.floating then              -- refused: larger than its maximum size
            run(hl.dsp.layout("preselect none"))
        else
            run(hl.dsp.layout(("splitratio %.4f exact"):format(2 * (share - 1) / share)))
        end
    end

    for c = #cols, 2, -1 do split(cols[c][1], "r", c) end
    for c, col in ipairs(cols) do
        if #col > 1 then
            local visit = c > 1 and not col[1].floating
            if visit then run(win.swap({ target = col[1], window = focused })) end
            for i = #col, 2, -1 do split(col[i], "d", i) end
            if visit then run(win.swap({ target = col[1], window = focused })) end
        end
    end
    if first ~= focused then run(win.swap({ target = first, window = focused })) end
end

-- Columns that are there are kept and made equal. Without clear columns, or
-- when they are equal already, the windows are spread over a new number.
function M.balance()
    local w = hl.get_active_window()
    local ws = w and w.workspace
    if not ws or ws.has_fullscreen then return end

    local tiles = {}
    for _, t in ipairs(hl.get_workspace_windows(ws)) do
        if not t.floating and not t.hidden then tiles[#tiles + 1] = t end    -- hidden: behind in a group
    end
    if #tiles < 2 then return end
    table.sort(tiles, function(a, b)
        if not near(a.at.x, b.at.x) then return a.at.x < b.at.x end
        return a.at.y < b.at.y
    end)

    local n, most = #tiles, math.min(#tiles, MAX_COLUMNS)
    local cols, equal = readColumns(tiles)
    if not cols or #cols == 1 then
        cols = distribute(tiles, n <= 3 and n or math.min((n + 1) // 2, MAX_COLUMNS))
    elseif equal then
        if most == 2 then return end    -- two windows: nothing else to offer
        cols = distribute(tiles, #cols < most and #cols + 1 or 2)
    end

    if w.floating then
        run(hl.dsp.focus({ window = tiles[1] }))
        build(cols, tiles[1])
        run(hl.dsp.focus({ window = w }))
    else
        build(cols, w)
    end
end

-- -----------------------------------------------------------------------------
-- Bar moved to the other edge ("top" | "bottom")
-- -----------------------------------------------------------------------------

-- Tiles follow the bar's reserved space on their own; floating windows do not.
-- The free area moves by the bar's height, so they all move by that: positions
-- relative to it stay, and flipping back restores them.
function M.barMoved(edge)
    for _, w in ipairs(hl.get_windows({ floating = true })) do
        local mon = w.monitor
        if mon and w.fullscreen == 0 then
            local bar = mon.reserved.top + mon.reserved.bottom   -- same before and after the move
            run(win.move({ x = 0, y = edge == "top" and bar or -bar, relative = true, window = w }))
        end
    end
end

return M
