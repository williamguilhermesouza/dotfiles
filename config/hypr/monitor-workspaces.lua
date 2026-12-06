-- Per-monitor workspaces for Hyprland 0.56+
--
-- Each physical monitor owns a persistent block of ten workspace IDs:
--   Monitor 1:  1-10
--   Monitor 2: 11-20
--   Monitor 3: 21-30
--
-- The block belongs to the physical monitor, identified by its description,
-- rather than its connector name.
--
-- State:
--   $XDG_STATE_HOME/hypr/monitor-workspaces
--   $XDG_STATE_HOME/hypr/monitor-workspaces.merged

local SLOTS = 10

local state_home = os.getenv("XDG_STATE_HOME")
if not state_home or state_home == "" then
    state_home = (os.getenv("HOME") or "") .. "/.local/state"
end

local STATE_DIR = state_home .. "/hypr"
local STATE_FILE = STATE_DIR .. "/monitor-workspaces"
local MERGED_FILE = STATE_FILE .. ".merged"

local M = { slots = SLOTS }

local blocks = {}   -- physical identity -> block number
local current = {}  -- connector -> physical identity
local merged = {}   -- workspace ID -> original ID and monitor identity

local written = nil

local function shell_quote(value)
    return "'" .. value:gsub("'", "'\\''") .. "'"
end

local function ensure_state_dir()
    os.execute("mkdir -p " .. shell_quote(STATE_DIR))
end

local function load_blocks()
    local file = io.open(STATE_FILE, "r")
    if not file then
        return
    end

    for line in file:lines() do
        local block, connector, identity =
            line:match("^(%d+)\t([^\t]*)\t(.+)$")

        if block then
            blocks[identity] = tonumber(block)

            if connector ~= "" then
                current[connector] = identity
            end
        end
    end

    file:close()
end

local function load_merged()
    local file = io.open(MERGED_FILE, "r")
    if not file then
        return
    end

    for line in file:lines() do
        local id, original, identity =
            line:match("^(%d+)\t(%d+)\t(.+)$")

        if id then
            merged[tonumber(id)] = {
                id = tonumber(original),
                identity = identity,
            }
        end
    end

    file:close()
end

load_blocks()
load_merged()

local function save_merged()
    local ids = {}

    for id in pairs(merged) do
        ids[#ids + 1] = id
    end

    table.sort(ids)

    local lines = {}

    for _, id in ipairs(ids) do
        local entry = merged[id]
        lines[#lines + 1] =
            id .. "\t" .. entry.id .. "\t" .. entry.identity .. "\n"
    end

    local file = io.open(MERGED_FILE, "w")

    if not file then
        ensure_state_dir()
        file = io.open(MERGED_FILE, "w")
    end

    if file then
        file:write(table.concat(lines))
        file:close()
    end
end

local function internal(monitor)
    return monitor.name:match("^eDP")
        or monitor.name:match("^LVDS")
        or monitor.name:match("^DSI")
end

local function connected(gone)
    local monitors = {}

    for _, monitor in ipairs(hl.get_monitors()) do
        if not monitor.is_mirror and monitor.name ~= gone then
            monitors[#monitors + 1] = monitor
        end
    end

    -- Prefer the internal laptop display for the first block.
    table.sort(monitors, function(left, right)
        local left_internal = internal(left) ~= nil
        local right_internal = internal(right) ~= nil

        if left_internal ~= right_internal then
            return left_internal
        end

        return left.id < right.id
    end)

    return monitors
end

local function identities_of(monitors)
    local identities = {}
    local taken = {}

    local function described(monitor)
        local description = monitor.description or ""
        return description ~= "" and description or monitor.name
    end

    -- Preserve identities for monitors still connected on the same connector.
    for _, monitor in ipairs(monitors) do
        local identity = current[monitor.name]

        if identity
            and not taken[identity]
            and identity:gsub(" #%d+$", "") == described(monitor)
        then
            identities[monitor.name] = identity
            taken[identity] = true
        end
    end

    -- Assign identities to newly discovered monitors.
    local ordered = {}

    for _, monitor in ipairs(monitors) do
        ordered[#ordered + 1] = monitor
    end

    table.sort(ordered, function(left, right)
        return left.name < right.name
    end)

    for _, monitor in ipairs(ordered) do
        if not identities[monitor.name] then
            local identity = described(monitor)
            local count = 1

            while taken[identity] do
                count = count + 1
                identity = described(monitor) .. " #" .. count
            end

            identities[monitor.name] = identity
            taken[identity] = true
        end
    end

    current = identities

    return identities
end

local function save(monitors, identities)
    local connector = {}

    for _, monitor in ipairs(monitors) do
        connector[identities[monitor.name]] = monitor.name
    end

    local rows = {}

    for identity, block in pairs(blocks) do
        rows[#rows + 1] = {
            block = block,
            line = block .. "\t"
                .. (connector[identity] or "")
                .. "\t" .. identity,
        }
    end

    table.sort(rows, function(left, right)
        return left.block < right.block
    end)

    local lines = {}

    for _, row in ipairs(rows) do
        lines[#lines + 1] = row.line
    end

    local content = table.concat(lines, "\n") .. "\n"

    if content == written then
        return
    end

    local file = io.open(STATE_FILE, "w")

    if not file then
        ensure_state_dir()
        file = io.open(STATE_FILE, "w")
    end

    if file then
        file:write(content)
        file:close()
        written = content
    end
end

local function free_block()
    local taken = {}

    for _, block in pairs(blocks) do
        taken[block] = true
    end

    local block = 0

    while taken[block] do
        block = block + 1
    end

    return block
end

local function assign(monitors)
    local identities = identities_of(monitors)
    local by_connector = {}

    for _, monitor in ipairs(monitors) do
        local identity = identities[monitor.name]

        if blocks[identity] == nil then
            blocks[identity] = free_block()
        end

        by_connector[monitor.name] = blocks[identity]
    end

    save(monitors, identities)

    return by_connector, identities
end

local function block_of_id(id)
    return (id - 1) // SLOTS
end

local function identity_of_block(block)
    for identity, owned in pairs(blocks) do
        if owned == block then
            return identity
        end
    end

    return nil
end

local function regular(workspace)
    -- Hyprland 0.57+: named workspaces can have id == nil.
    return workspace
        and not workspace.special
        and workspace.id ~= nil
        and workspace.id > 0
end

local function owner(id, monitors, by_connector)
    if not id or id < 1 then
        return nil
    end

    local block = block_of_id(id)

    for _, monitor in ipairs(monitors) do
        if by_connector[monitor.name] == block then
            return monitor
        end
    end

    return nil
end

function M.workspace_id(monitor, slot)
    assert(slot >= 1 and slot <= SLOTS, "Invalid workspace slot")

    local by_connector = assign(connected())

    return (by_connector[monitor.name] or 0) * SLOTS + slot
end

local function home(monitor, block)
    local best = nil

    for _, workspace in ipairs(hl.get_workspaces()) do
        if regular(workspace)
            and block_of_id(workspace.id) == block
            and workspace.monitor
            and workspace.monitor.name == monitor.name
            and (not best or workspace.id < best)
        then
            best = workspace.id
        end
    end

    return best or block * SLOTS + 1
end

local function show(monitor, id)
    local workspace = hl.get_workspace(id)

    if workspace and workspace.monitor
        and workspace.monitor.name ~= monitor.name
    then
        hl.dispatch(hl.dsp.workspace.move({
            workspace = tostring(id),
            monitor = monitor.name,
        }))

        workspace = hl.get_workspace(id)
    end

    if workspace then
        monitor:set_workspace({
            workspace = workspace.name or tostring(id),
        })
    else
        hl.dispatch(hl.dsp.focus({ monitor = monitor.name }))
        hl.dispatch(hl.dsp.focus({ workspace = tostring(id) }))
    end
end

local function settle(monitor, monitors, by_connector)
    local block = by_connector[monitor.name]
    local active = monitor.active_workspace

    if block
        and regular(active)
        and block_of_id(active.id) ~= block
        and owner(active.id, monitors, by_connector)
    then
        show(monitor, home(monitor, block))
    end
end

local function reclaim(monitor, id)
    local workspace = hl.get_workspace(id)

    if not workspace
        or (workspace.monitor and workspace.monitor.name == monitor.name)
    then
        return
    end

    local away = workspace.monitor

    hl.dispatch(hl.dsp.workspace.move({
        workspace = tostring(id),
        monitor = monitor.name,
    }))

    if away then
        local monitors = connected()
        local by_connector = assign(monitors)
        settle(away, monitors, by_connector)
    end
end

local function renumber(workspace, id)
    local old = workspace.id

    hl.dispatch(hl.dsp.workspace.change_id({
        workspace = tostring(old),
        id = id,
    }))

    if merged[old] or merged[id] then
        merged[id] = merged[old]
        merged[old] = nil
        save_merged()
    end
end

local function adopt(workspace, block)
    local wanted =
        block * SLOTS + (workspace.id - 1) % SLOTS + 1

    local candidates = { wanted }

    for slot = 1, SLOTS do
        candidates[#candidates + 1] = block * SLOTS + slot
    end

    for _, id in ipairs(candidates) do
        if not hl.get_workspace(id) then
            renumber(workspace, id)
            return true
        end
    end

    return false
end

local function append_slot(block)
    local highest = block * SLOTS

    for _, workspace in ipairs(hl.get_workspaces()) do
        if regular(workspace)
            and block_of_id(workspace.id) == block
            and workspace.id > highest
        then
            highest = workspace.id
        end
    end

    if highest < block * SLOTS + SLOTS then
        return highest + 1
    end

    for id = block * SLOTS + 1, block * SLOTS + SLOTS do
        if not hl.get_workspace(id) then
            return id
        end
    end

    return nil
end

function M.identities()
    return identities_of(connected())
end

function M.focus(slot, monitor_name)
    assert(slot >= 1 and slot <= SLOTS, "Invalid workspace slot")

    local monitor = monitor_name
        and hl.get_monitor(monitor_name)
        or hl.get_active_monitor()

    if not monitor then
        return
    end

    if not monitor.focused then
        hl.dispatch(hl.dsp.focus({ monitor = monitor.name }))
    end

    local id = M.workspace_id(monitor, slot)

    reclaim(monitor, id)

    hl.dispatch(hl.dsp.focus({
        workspace = tostring(id),
    }))
end

function M.move_window(slot, follow)
    assert(slot >= 1 and slot <= SLOTS, "Invalid workspace slot")

    local window = hl.get_active_window()
    local monitor = hl.get_active_monitor()

    if not window or not monitor then
        return
    end

    local id = M.workspace_id(monitor, slot)

    reclaim(monitor, id)

    hl.dispatch(hl.dsp.window.move({
        workspace = tostring(id),
        follow = follow ~= false,
        window = "address:" .. window.address,
    }))
end

function M.step(delta)
    local monitor = hl.get_active_monitor()

    if not monitor then
        return
    end

    local by_connector = assign(connected())
    local block = by_connector[monitor.name]

    if block == nil then
        return
    end

    local active = monitor.active_workspace
    local slot = 0

    if regular(active) and block_of_id(active.id) == block then
        slot = (active.id - 1) % SLOTS
    end

    local next_slot = ((slot + delta) % SLOTS) + 1

    M.focus(next_slot, monitor.name)
end

function M.reconcile(added, gone)
    local monitors = connected(gone)

    if #monitors == 0 then
        return
    end

    local by_connector, identities = assign(monitors)

    local focused_window = hl.get_active_window()
    local focused_monitor = hl.get_active_monitor()
    local focused_name = focused_monitor and focused_monitor.name

    local changed = false

    local function own_views()
        for _, monitor in ipairs(monitors) do
            local block = by_connector[monitor.name]
            local active = monitor.active_workspace

            -- Named workspaces are not numbered workspaces. Leave them alone.
            local named = active
                and not active.special
                and active.id == nil

            if not named then
                local own = regular(active)
                    and block_of_id(active.id) == block

                local guest = regular(active)
                    and not owner(active.id, monitors, by_connector)
                    and monitor.name ~= added
                    and (active.windows or 0) > 0

                if not own and not guest then
                    show(monitor, home(monitor, block))
                    changed = true
                end
            end
        end
    end

    local function place()
        for _, workspace in ipairs(hl.get_workspaces()) do
            if regular(workspace)
                and workspace.monitor
                and (workspace.windows or 0) > 0
            then
                local home_monitor =
                    owner(workspace.id, monitors, by_connector)

                if home_monitor
                    and home_monitor.name ~= workspace.monitor.name
                then
                    local here = by_connector[workspace.monitor.name]

                    if added or not here or not adopt(workspace, here) then
                        hl.dispatch(hl.dsp.workspace.move({
                            workspace = tostring(workspace.id),
                            monitor = home_monitor.name,
                        }))
                    end

                    changed = true
                end
            end
        end
    end

    local function restore()
        local ids = {}

        for id in pairs(merged) do
            ids[#ids + 1] = id
        end

        table.sort(ids)

        for _, id in ipairs(ids) do
            local origin = merged[id]
            local monitor = nil

            for _, candidate in ipairs(monitors) do
                if identities[candidate.name] == origin.identity then
                    monitor = candidate
                    break
                end
            end

            if monitor then
                merged[id] = nil
                save_merged()

                local workspace = hl.get_workspace(id)

                if regular(workspace) then
                    if not workspace.monitor
                        or workspace.monitor.name ~= monitor.name
                    then
                        hl.dispatch(hl.dsp.workspace.move({
                            workspace = tostring(id),
                            monitor = monitor.name,
                        }))
                    end

                    if block_of_id(origin.id) == by_connector[monitor.name]
                        and not hl.get_workspace(origin.id)
                    then
                        renumber(workspace, origin.id)
                    elseif block_of_id(id) ~= by_connector[monitor.name] then
                        adopt(workspace, by_connector[monitor.name])
                    end

                    changed = true
                end
            end
        end
    end

    local function merge()
        local guests = {}

        for _, workspace in ipairs(hl.get_workspaces()) do
            if regular(workspace)
                and workspace.monitor
                and (workspace.windows or 0) > 0
                and not owner(workspace.id, monitors, by_connector)
                and by_connector[workspace.monitor.name] ~= nil
            then
                guests[#guests + 1] = workspace
            end
        end

        table.sort(guests, function(left, right)
            return left.id < right.id
        end)

        for _, workspace in ipairs(guests) do
            local old = workspace.id
            local block = by_connector[workspace.monitor.name]
            local id = append_slot(block)

            if id then
                local origin = merged[old]
                local identity = identity_of_block(block_of_id(old))

                if not origin and identity then
                    merged[old] = {
                        id = old,
                        identity = identity,
                    }
                end

                renumber(workspace, id)
                save_merged()
                changed = true
            end
        end
    end

    restore()

    if added then
        own_views()
    end

    place()
    merge()
    own_views()

    if changed then
        if focused_window
            and hl.get_window("address:" .. focused_window.address)
        then
            hl.dispatch(hl.dsp.focus({
                window = "address:" .. focused_window.address,
            }))
        elseif focused_name
            and focused_name ~= gone
            and hl.get_monitor(focused_name)
        then
            hl.dispatch(hl.dsp.focus({
                monitor = focused_name,
            }))
        end
    end
end

-- Workspace IDs that were merged into another monitor's block are temporary.
-- Clear their origin records when a new workspace is created under that ID.
hl.on("workspace.created", function(workspace)
    if workspace and workspace.id and merged[workspace.id] then
        merged[workspace.id] = nil
        save_merged()
    end
end)

hl.on("hyprland.start", function()
    -- Windows do not survive a session restart, so merged workspace records
    -- from the previous session are no longer relevant.
    merged = {}
    save_merged()

    M.reconcile()
end)

hl.on("config.reloaded", function()
    M.reconcile()
end)

hl.on("monitor.added", function(monitor)
    M.reconcile(monitor and monitor.name)
end)

hl.on("monitor.removed", function(monitor)
    local name = monitor and monitor.name

    -- Defer until monitor teardown has completed.
    hl.timer(function()
        M.reconcile(nil, name)
    end, {
        type = "oneshot",
        timeout = 1,
    })
end)

return M

