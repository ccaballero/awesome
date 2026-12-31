--[[

     Licensed under GNU General Public License v2

--]]

local helpers = require("lain.helpers")
local spawn   = require("awful.spawn")
local timer   = require("gears.timer")
local wibox   = require("wibox")
local awesome = awesome

-- Volume of the default audio output (PulseAudio or PipeWire)
-- lain.widget.volume
-- Waits for "pactl subscribe" events instead of polling

local function factory(args)
    args           = args or {}

    local volume   = { widget = args.widget or wibox.widget.textbox() }
    local settings = args.settings or function() end
    local cmd      = "LC_ALL=C; export LC_ALL; pactl get-sink-volume @DEFAULT_SINK@; pactl get-sink-mute @DEFAULT_SINK@"
    local pid

    function volume.update()
        helpers.async_with_shell(cmd, function(stdout)
            volume_now = {
                level = tonumber(stdout:match("(%d+)%%")), -- nil without an output
                muted = stdout:match("Mute: yes") ~= nil
            }

            widget = volume.widget
            settings()
        end)
    end

    -- Group bursts of events into a single update
    local pending = timer({ timeout = 0.05, single_shot = true, callback = volume.update })

    local function subscribe()
        local ret = spawn.with_line_callback({ "env", "LC_ALL=C", "pactl", "subscribe" }, {
            stdout = function(line)
                -- "server" events tell that the default output changed
                if (line:match("on sink #") or line:match("on server")) and not pending.started then
                    pending:start()
                end
            end,
            exit = function()
                -- The audio server went away: try again later
                pid = nil
                timer.start_new(5, function()
                    subscribe()
                    volume.update()
                    return false
                end)
            end
        })
        pid = type(ret) == "number" and ret or nil
    end

    -- Do not leave the process behind when Awesome restarts
    awesome.connect_signal("exit", function()
        if pid then awesome.kill(pid, 15) end
    end)

    subscribe()
    volume.update()

    return volume
end

return factory
