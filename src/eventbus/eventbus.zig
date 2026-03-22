const std = @import("std");
const fndefine = @import("FNdefine");

const EventTypeID = u64;
const EventHandleID = u64;

const EventType = struct {
    type: EventTypeID,
    BusAlive: bool,
};

const Handel = struct {
    id: EventHandleID,
    type: EventTypeID,
    alive: bool,
};

const EventCallback = *const fn (flags: i8, payloadlen: usize, payload: *anyopaque) callconv(.C) void;

const EventBus = struct {
    const Self = @This();

    callbackfn: std.AutoHashMap(EventTypeID, std.ArrayList(Entry)) = .empty,

    _allocator: std.mem.Allocator,
    _mutex: std.Thread.Mutex = std.Thread.Mutex(),

    _nextID: std.atomic.Value(u64),

    const EventError = error{
        NotFoundEventType,
        HandleDeactivation,
        InvalidPointer,
    };

    const Entry = struct { callback: EventCallback, id: EventHandleID };

    const event_type_register = struct {
        fn hashName(comptime name: []const u8) u64 {
            return std.hash.Wyhash.hash(0, name);
        }

        pub inline fn register(comptime name: []const u8) !EventTypeID {
            return .{
                .id = hashName(name),
            };
        }
    };

    pub fn init(allocator: std.mem.Allocator) Self {
        return .{
            .callbackfn = std.AutoArrayHashMap(EventTypeID, std.ArrayList(Entry)).init(allocator),
            ._allocator = allocator,
        };
    }

    pub fn deinit(self: *Self) !void {
        var it = self.callbackfn.valueIterator();
        while (it.next()) |list| {
            list.deinit(self._allocator);
        }
        self.callbackfn.deinit();
    }

    pub fn subscripe(self: *Self, event_type: EventTypeID, callback: EventCallback) !Handel {
        self._mutex.lock();
        defer self._mutex.unlock();

        const gop = try self.callbackfn.getOrPut(event_type);
        if (!gop.found_existing) {
            gop.value_ptr.* = .empty;
        }
        const handle_ID: EventHandleID = self._nextID.fetchAdd(1, .unordered);
        try gop.value_ptr.append(self._allocator, .{ .callback = callback, .id = handle_ID });

        return .{
            .alive = true,
            .id = .{ .id = handle_ID },
            .type = event_type,
        };
    }

    pub fn emit(self: Self, id: EventType, flags: i8, payloadlen: usize, payload: *anyopaque) !void {
        var callbackfns: std.ArrayList(Entry) = undefined;
        {
            self._mutex.lock();
            defer self._mutex.unlock();
            const gop = try self.callbackfn.getOrPut(id.type);
            if (!gop.found_existing) {
                return EventError.NotFoundEventType;
            } else {
                callbackfns = gop.value_ptr.*;
            }
        }

        for (callbackfns.items) |item| {
            item.callback(flags, payloadlen, payload);
        }
    }

    pub fn unsubscripe(self: Self, event_hadle: *Handel) !void {
        self._mutex.lock();
        defer self._mutex.unlock();

        if (event_hadle) {
            return fndefine.FNerror.InvalidPointer;
        } else {
            event_hadle.*.alive = false;
        }

        const gop = try self.callbackfn.getOrPut(event_hadle.type);

        if (!gop.found_existing) {
            return EventError.HandleDeactivation;
        } else {
            const callbackfns = gop.value_ptr.*;
            for (callbackfns, 0..) |item, index| {
                if (item.id == event_hadle.id) {
                    gop.value_ptr.*.swapRemove(index);
                    break;
                }
            }
        }
    }
};
