const std = @import("std");
const cli = @import("commandline");

const command = cli.Command{
    .name = "greet",
    .description = "A simple greeting application",
    .action = greet,
    .options = &.{
        .{
            .long_name = "name",
            .short_name = "n",
            .description = "Name of the person to greet",
            .is_flag = false,
            .required = false,
        },
        .{
            .long_name = "verbose",
            .short_name = "v",
            .description = "Enable verbose output",
            .is_flag = true,
            .required = false,
        },
    },
};

fn greet(args: *const cli.ParsedArguments) void {
    const name =
        (args.get_value([]const u8, "name") catch null) orelse "World";

    const verbose =
        (args.get_value(bool, "verbose") catch null) orelse false;

    if (verbose) {
        std.debug.print("Executing greet command\n", .{});
    }

    std.debug.print("Hello, {s}!\n", .{name});
}

pub fn main(init: std.process.Init) !void {
    const allocator = init.gpa;
    const arena = init.arena.allocator();

    const argv = try init.minimal.args.toSlice(arena);

    const arguments = try arena.alloc(
        []const u8,
        argv[1..].len,
    );

    for (argv[1..], arguments) |arg, *dest| {
        dest.* = arg;
    }

    const input = try std.mem.join(
        arena,
        " ",
        arguments,
    );

    var parsed = try command.parseArguments(
        init.io,
        allocator,
        input,
    );

    defer parsed.deinit(allocator);

    parsed.invoke();
}
