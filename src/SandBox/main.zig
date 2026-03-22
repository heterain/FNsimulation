const std = @import("std");
pub const sdl = @cImport({
    @cDefine("SDL_MAIN_HANDLED", "1");
    @cInclude("SDL3/SDL.h");
});
const vulkan = @cImport({
    @cInclude("vk_engine.h");
});

const flags = sdl.SDL_WINDOW_VULKAN;

pub fn main() !void {
    if (!sdl.SDL_Init(sdl.SDL_INIT_VIDEO)) {
        std.log.err("SDL_Init failed: {s}", .{sdl.SDL_GetError()});
        return error.SdlInitFailed;
    }

    const window = sdl.SDL_CreateWindow(
        "SDL_window_in_zig",
        800,
        600,
        flags,
    ) orelse {
        std.log.err("Failed to create window: {s}", .{sdl.SDL_GetError()});
        return error.SDLWindowCreationFailed;
    };

    // Main Loop
    var running = true;
    while (running) {
        var event: sdl.SDL_Event = undefined;
        while (sdl.SDL_PollEvent(&event)) {
            if (event.type == sdl.SDL_EVENT_QUIT) {
                running = false;
            }
        }
        // Drawing code...
    }

    defer sdl.SDL_DestroyWindow(window);
    defer sdl.SDL_Quit();

    return;
}
