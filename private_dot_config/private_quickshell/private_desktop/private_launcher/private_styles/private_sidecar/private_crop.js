.pragma library

// niri shares no id with the toplevel protocol, so app id and title pair them up
// ponytail: windows with the same app id and title all get the first one's layout
function niriWindow(toplevel, windows) {
    if (!toplevel) return null;
    return windows.find(w => w.app_id === toplevel.appId && w.title === toplevel.title) ?? null;
}

// the window's rectangle in the output's captured frame (logical px), or null when the frame
// does not show it: another output, an inactive workspace, or more than half off screen.
// niri 26.04 sends tile_pos_in_workspace_view for floating windows only and no view offset,
// so tiled windows never get a rectangle
function windowRect(window, workspaces, output, width, height) {
    const layout = window?.layout;
    const tile = layout?.tile_pos_in_workspace_view;
    if (!tile) return null;
    const workspace = workspaces.find(w => w.id === window.workspace_id);
    if (!workspace || workspace.output !== output || !workspace.is_active) return null;
    const x = tile[0] + layout.window_offset_in_tile[0];
    const y = tile[1] + layout.window_offset_in_tile[1];
    const w = layout.window_size[0];
    const h = layout.window_size[1];
    const left = Math.max(0, x);
    const top = Math.max(0, y);
    const right = Math.min(width, x + w);
    const bottom = Math.min(height, y + h);
    if (right <= left || bottom <= top || (right - left) * (bottom - top) < w * h / 2) return null;
    return { x: left, y: top, width: right - left, height: bottom - top };
}
