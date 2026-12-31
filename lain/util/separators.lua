--[[

     Licensed under GNU General Public License v2
      * (c) 2015, Luca CPZ
      * (c) 2015, plotnikovanton

--]]

local wibox = require("wibox")
local gears = require("gears")
local beautiful = require("beautiful")

-- Lain Cairo separators util submodule
-- lain.util.separators
local separators = { height = beautiful.separators_height or 0, width = beautiful.separators_width or 9 }

-- [[ Arrow

-- Right
function separators.arrow_right(col1, col2)
    local widget = wibox.widget.base.make_widget()
    widget.col1 = col1
    widget.col2 = col2

    widget.fit = function(_, _, _)
        return separators.width, separators.height
    end

    widget.update = function(_, _)
        widget.col1 = col1
        widget.col2 = col2
        widget:emit_signal("widget::redraw_needed")
    end

    widget.draw = function(_, _, cr, width, height)
        if widget.col2 ~= "alpha" then
            cr:set_source_rgba(gears.color.parse_color(widget.col2))
            cr:new_path()
            cr:move_to(0, 0)
            cr:line_to(width, height/2)
            cr:line_to(width, 0)
            cr:close_path()
            cr:fill()

            cr:new_path()
            cr:move_to(0, height)
            cr:line_to(width, height/2)
            cr:line_to(width, height)
            cr:close_path()
            cr:fill()
        end

        if widget.col1 ~= "alpha" then
            cr:set_source_rgba(gears.color.parse_color(widget.col1))
            cr:new_path()
            cr:move_to(0, 0)
            cr:line_to(width, height/2)
            cr:line_to(0, height)
            cr:close_path()
            cr:fill()
        end
   end

   return widget
end

-- Left
function separators.arrow_left(col1, col2)
    local widget = wibox.widget.base.make_widget()
    widget.col1 = col1
    widget.col2 = col2

    widget.fit = function(_,  _, _)
        return separators.width, separators.height
    end

    widget.update = function(c1, c2)
        widget.col1 = c1
        widget.col2 = c2
        widget:emit_signal("widget::redraw_needed")
    end

    widget.draw = function(_, _, cr, width, height)
        if widget.col1 ~= "alpha" then
            cr:set_source_rgba(gears.color.parse_color(widget.col1))
            cr:new_path()
            cr:move_to(width, 0)
            cr:line_to(0, height/2)
            cr:line_to(0, 0)
            cr:close_path()
            cr:fill()

            cr:new_path()
            cr:move_to(width, height)
            cr:line_to(0, height/2)
            cr:line_to(0, height)
            cr:close_path()
            cr:fill()
        end

        if widget.col2 ~= "alpha" then
            cr:new_path()
            cr:move_to(width, 0)
            cr:line_to(0, height/2)
            cr:line_to(width, height)
            cr:close_path()

            cr:set_source_rgba(gears.color.parse_color(widget.col2))
            cr:fill()
        end
   end

   return widget
end

-- Between two patterns, pointing left unless told otherwise. When they are
-- too similar to tell the arrow apart, its outline is drawn as well
local function arrow_between(left, right, line_color, line_width, points_right)
    local widget = wibox.widget.base.make_widget()

    local function luminance(pattern)
        local _, r, g, b = pattern:get_rgba()
        return 0.3 * r + 0.6 * g + 0.1 * b
    end

    local similar = math.abs(luminance(left) - luminance(right)) < 0.2

    widget.fit = function(_, _, _)
        return separators.width, separators.height
    end

    widget.draw = function(_, _, cr, width, height)
        local behind, inside = left, right
        if points_right then
            -- Same drawing, mirrored
            behind, inside = right, left
            cr:translate(width, 0)
            cr:scale(-1, 1)
        end

        cr:set_source(behind)
        cr:paint()

        cr:set_source(inside)
        cr:move_to(width, 0)
        cr:line_to(0, height/2)
        cr:line_to(width, height)
        cr:close_path()
        cr:fill()

        if similar then
            cr:set_source(line_color)
            cr:set_line_width(line_width)
            cr:move_to(width - line_width/2, 0)
            cr:line_to(line_width/2, height/2)
            cr:line_to(width - line_width/2, height)
            cr:stroke()
        end
    end

    return widget
end

-- Layout for a tasklist, with an arrow after each task that joins its
-- background with the next one
-- args.bg:         background before the last arrow, if there are no tasks
-- args.bg_next:    background of the widget that follows the tasklist
-- args.bg_prev:    function that returns the background of what precedes the
--                  tasklist, to draw an arrow before the first task, pointing
--                  right (optional)
-- args.line_color: outline between similar backgrounds
-- args.line_width: width of that outline
function separators.tasklist_layout(args)
    local layout     = wibox.layout.flex.horizontal()
    local bg         = gears.color(args.bg)
    local bg_next    = gears.color(args.bg_next)
    local line_color = gears.color(args.line_color)
    local line_width = args.line_width or 1
    local arrows     = {}

    -- Arrow 0 is the one before the first task.
    -- A different widget for each pair of colors, so that a change of
    -- background also redraws the arrow
    local function arrow(i, left, right)
        local key = table.concat({ i, select(2, left:get_rgba()) }, " ") .. " / " ..
                    table.concat({ select(2, right:get_rgba()) }, " ")
        arrows[key] = arrows[key] or arrow_between(left, right, line_color, line_width, i == 0)
        return arrows[key]
    end

    rawset(layout, "layout", function(self, _, width, height)
        local place  = wibox.widget.base.place_widget_at
        local tasks  = self:get_children()
        local size   = separators.width
        local result = {}

        if #tasks == 0 then
            return { place(arrow(1, bg, bg_next), width - size, 0, size, height) }
        end

        local start = 0
        if args.bg_prev then
            start = size
            result[1] = place(arrow(0, args.bg_prev() or bg, tasks[1].bg or bg), 0, 0, size, height)
        end

        for i, task in ipairs(tasks) do
            local x     = start + gears.math.round((i - 1) * (width - start) / #tasks)
            local x_end = start + gears.math.round(i * (width - start) / #tasks) - size
            local right = tasks[i + 1] and (tasks[i + 1].bg or bg) or bg_next

            result[#result + 1] = place(task, x, 0, x_end - x, height)
            result[#result + 1] = place(arrow(i, task.bg or bg, right), x_end, 0, size, height)
        end

        return result
    end)

    return layout
end

-- ]]

return separators
