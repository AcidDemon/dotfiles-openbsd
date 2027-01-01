.pragma library

// where the box with a submenu goes in the menu's window: right of the menu, else left of it, else right and only as
// wide as the room there. `top` puts its first row level with the row it belongs to; from there it moves up until it
// ends inside the window, but never above the menu
function place(windowWidth, windowHeight, menuX, menuY, menuWidth, width, height, top, gap) {
    const right = menuX + menuWidth + gap;
    const left = menuX - gap - width;
    const onLeft = right + width > windowWidth && left >= 0;
    return {
        x: onLeft ? left : right,
        y: Math.max(menuY, Math.min(top, windowHeight - height)),
        width: onLeft ? width : Math.max(0, Math.min(width, windowWidth - right)),
        side: onLeft ? "left" : "right"
    };
}
