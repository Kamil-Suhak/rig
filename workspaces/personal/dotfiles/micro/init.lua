local SCROLL_COLS = 6

function scrollLeft(bp)
    local v = bp:GetView()
    if v.StartCol > SCROLL_COLS then
        v.StartCol = v.StartCol - SCROLL_COLS
    else
        v.StartCol = 0
    end
    return true
end

function scrollRight(bp)
    local v = bp:GetView()
    v.StartCol = v.StartCol + SCROLL_COLS
    return true
end
