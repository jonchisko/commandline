//! By convention, root.zig is the root source file when making a package.
const std = @import("std");
const Io = std.Io;

/// This is a documentation comment to explain the `printAnotherMessage` function below.
///
/// Accepting an `Io.Writer` instance is a handy way to write reusable code.
pub fn printAnotherMessage(writer: *Io.Writer) Io.Writer.Error!void {
    try writer.print("Run `zig build test` to run the tests.\n", .{});
}

pub fn add(a: i32, b: i32) i32 {
    return a + b;
}

pub const ParseError = error{
    UnknownCommand,
    MissingRequiredOption,
    MissingOptionValue,
    UnknownOption,
    IncorrectOrder,
};

pub const OptionError = error{
    UnsupportedType,
    NotFound,
};

const HelpOption = Option{
    .description = "Display help information for current command",
    .short_name = "h",
    .long_name = "help",
    .required = false,
    .is_inherited = true,
    .is_flag = true,
};

pub const Command = struct {
    name: []const u8,
    description: []const u8,
    action: *const fn (*const ParsedArguments) void,
    options: []const Option = &.{},
    commands: []const Command = &.{},

    const Self = @This();

    pub fn parseArguments(self: *const Self, io: Io, allocator: std.mem.Allocator, tokens: []const []const u8) !ParsedArguments {
        var position: usize = 0;
        var current_command = self;
        var options_seen: bool = false;
        var all_options: std.ArrayList(Option) = .empty;
        errdefer {
            for (all_options.items) |*option| {
                if (option.is_set) {
                    option.deinit(allocator);
                }
            }

            all_options.deinit(allocator);
        }

        // There are no tokens, it just the main command
        if (tokens.len == 0) {
            return ParsedArguments{
                .io = io,
                .options = all_options,
                .command = current_command,
            };
        }

        // Add only inherited options
        try add_command_options(allocator, current_command.options, &all_options, true);
        try add_help_option(allocator, &all_options);

        while (position < tokens.len) {
            const token = tokens[position];
            if (is_option(token)) {
                // On first option, add all non-inherited options for the now known last sub command
                if (!options_seen) {
                    try add_command_options(allocator, current_command.options, &all_options, false);
                }

                try process_option(allocator, token, tokens[0..], &all_options, &position);
                options_seen = true;
            } else if (!options_seen) {
                const previous_command = current_command;

                for (current_command.commands) |*command| {
                    if (std.mem.eql(u8, command.name, token)) {
                        current_command = command;
                    }
                }

                // We did not update the command, meaning, given string is not a command
                if (previous_command == current_command) {
                    return ParseError.UnknownCommand;
                }

                // Add only inherited options, we don t know if this is the last sub command or not
                try add_command_options(allocator, current_command.options, &all_options, true);

                position += 1;
            } else {
                // It s not an option and we already have seen options settings, it s some word (either some unprocessed value or a misplaced command),
                // but it should not be given after options were already given
                return ParseError.IncorrectOrder;
            }
        }

        if (!all_required_options_set(&all_options)) {
            return ParseError.MissingRequiredOption;
        }

        return ParsedArguments{ .io = io, .options = all_options, .command = current_command };
    }

    fn is_option(token: []const u8) bool {
        return std.mem.startsWith(u8, token, "--") or std.mem.startsWith(u8, token, "-");
    }

    fn add_command_options(allocator: std.mem.Allocator, defined_options: []const Option, all_options: *std.ArrayList(Option), inherited_only: bool) !void {
        for (defined_options) |*option| {
            if (!inherited_only and !option.is_inherited or inherited_only and option.is_inherited) {
                try all_options.append(allocator, option.get_clone());
            }
        }
    }

    fn add_help_option(allocator: std.mem.Allocator, all_options: *std.ArrayList(Option)) !void {
        try all_options.append(allocator, HelpOption);
    }

    fn process_option(allocator: std.mem.Allocator, option_name: []const u8, tokens: []const []const u8, all_options: *const std.ArrayList(Option), position: *usize) !void {
        for (all_options.items) |*option| {
            if (std.mem.eql(u8, std.mem.trimStart(u8, option_name, "-"), option.long_name) or std.mem.eql(u8, std.mem.trimStart(u8, option_name, "-"), option.short_name orelse "")) {
                option.is_set = true;
                if (option.is_flag) {
                    position.* = position.* + @as(usize, @intCast(1));
                    return;
                }

                if (position.* + @as(usize, @intCast(1)) < tokens.len) {
                    // This prevents usage of negative numbers, just greedily take the value, it s gona return an error on obtaining the value and the user can handle it there
                    // if (is_option(tokens[position.* + @as(usize, @intCast(1))])) {
                    //     return ParseError.MissingOptionValue;
                    // }

                    option.value = try allocator.dupe(u8, tokens[position.* + @as(usize, @intCast(1))]);
                    position.* = position.* + @as(usize, @intCast(2));

                    return;
                } else {
                    return ParseError.MissingOptionValue;
                }
            }
        }

        return ParseError.UnknownOption;
    }

    fn all_required_options_set(all_options: *const std.ArrayList(Option)) bool {
        var result = true;
        for (all_options.items) |*option| {
            if (std.mem.eql(u8, option.long_name, "help") and option.is_set) {
                return true;
            }

            result &= !option.required or option.required and option.is_set;
        }

        return result;
    }
};

pub const Option = struct {
    description: []const u8,
    short_name: ?[]const u8 = null,
    long_name: []const u8,
    required: bool,
    is_flag: bool,
    is_inherited: bool = false,
    is_set: bool = false,
    value: ?[]const u8 = null,

    const Self = @This();

    pub fn get_value(self: *const Self, comptime T: type) !?T {
        if (self.is_flag and T == bool) {
            return self.is_set;
        }

        if (self.value) |value| {
            return switch (@typeInfo(T)) {
                .int => try std.fmt.parseInt(T, value, 0),
                .float => try std.fmt.parseFloat(T, value),
                else => blk: {
                    if (T == []const u8) {
                        break :blk value;
                    }
                    break :blk OptionError.UnsupportedType;
                },
            };
        }

        return null;
    }

    fn deinit(self: *Self, allocator: std.mem.Allocator) void {
        if (self.value) |val| {
            allocator.free(val);
        }
        self.value = null;
    }

    /// Slices, refered to the constant bytes (string slices) are still owned by the original option.
    fn get_clone(self: *const Self) Option {
        return Option{
            .description = self.description,
            .short_name = self.short_name,
            .long_name = self.long_name,
            .required = self.required,
            .is_flag = self.is_flag,
            .is_set = self.is_set,
            .value = self.value,
        };
    }
};

pub const ParsedArguments = struct {
    io: Io,
    options: std.ArrayList(Option),
    command: *const Command,

    const Self = @This();

    pub fn deinit(self: *Self, allocator: std.mem.Allocator) void {
        for (self.options.items) |*option| {
            option.deinit(allocator);
        }

        self.options.deinit(allocator);
    }

    pub fn invoke(self: *const Self) void {
        if (self.find_option(HelpOption.long_name)) |option| {
            if (option.get_value(bool) catch false) |value| {
                if (value) {
                    self.display_help() catch |err| {
                        std.log.err("Error writing help option information: {any}", .{err});
                    };
                    return;
                }
            }
        }

        self.command.action(self);
    }

    pub fn get_value(self: *const Self, comptime T: type, option_name: []const u8) !?T {
        if (self.find_option(option_name)) |option| {
            return option.get_value(T);
        }

        return OptionError.NotFound;
    }

    fn find_option(self: *const Self, option_name: []const u8) ?*Option {
        for (self.options.items) |*option| {
            if (std.mem.eql(u8, option.long_name, option_name) or std.mem.eql(u8, option.short_name orelse "", option_name)) {
                return option;
            }
        }

        return null;
    }

    fn display_help(self: *const Self) !void {
        var stdout_buffer: [1024]u8 = undefined;
        var stdout_file_writer: Io.File.Writer = .init(.stdout(), self.io, &stdout_buffer);

        try stdout_file_writer.interface.print("Run `zig build test` to run the tests.\n", .{});
    }
};

// Tests

fn fn_test_action(pa: *const ParsedArguments) void {
    std.log.warn("\n{s}: in_test_action\n", .{pa.command.name});
}

fn get_simple_command_with_two_options() Command {
    const cmd = Command{
        .name = "main_command",
        .description = "Main command description",
        .options = &.{
            Option{
                .long_name = "first_option",
                .description = "First option for main command description",
                .is_flag = true,
                .required = true,
            },
            Option{
                .long_name = "second_option",
                .short_name = "s",
                .description = "First option for main command description",
                .is_flag = false,
                .required = false,
            },
        },
        .action = fn_test_action,
    };

    return cmd;
}

fn get_command_with_subcommand_and_options() Command {
    const sub_sub_command_first = Command{
        .name = "sub_sub_command_first",
        .description = "Sub sub command first description",
        .options = &.{
            Option{
                .long_name = "first_option",
                .description = "First option for sub sub command description",
                .is_flag = false,
                .required = false,
            },
            Option{
                .long_name = "second_option",
                .description = "Second option for sub sub command description",
                .is_flag = true,
                .required = true,
            },
            Option{
                .long_name = "third_option",
                .description = "First option for sub sub command description",
                .is_flag = false,
                .required = true,
            },
        },
        .action = fn_test_action,
    };

    const sub_command_first = Command{
        .name = "sub_command_first",
        .description = "Sub command first description",
        .options = &.{
            Option{
                .long_name = "first_option",
                .description = "First option for sub command description",
                .is_flag = true,
                .required = true,
            },
        },
        .action = fn_test_action,
        .commands = &.{
            sub_sub_command_first,
        },
    };

    const sub_command_second = Command{
        .name = "sub_command_second",
        .description = "Sub command second description",
        .options = &.{
            Option{
                .long_name = "first_option",
                .description = "First option for sub command description",
                .is_flag = false,
                .required = false,
            },
        },
        .action = fn_test_action,
    };

    const cmd = Command{
        .name = "main command",
        .description = "Main command description",
        .options = &.{
            Option{
                .long_name = "first_option",
                .description = "First option for main command description",
                .is_flag = true,
                .required = true,
            },
            Option{
                .long_name = "second_option",
                .short_name = "s",
                .description = "First option for main command description",
                .is_flag = false,
                .required = false,
            },
        },
        .action = fn_test_action,
        .commands = &.{
            sub_command_first,
            sub_command_second,
        },
    };

    return cmd;
}

test "Flag help success" {
    const cmd = get_simple_command_with_two_options();
    const allocator = std.testing.allocator;
    const io = std.testing.io;

    const arg_tokens = [_][:0]const u8{
        "--help",
    };

    var result = try cmd.parseArguments(io, allocator, &arg_tokens);
    defer result.deinit(allocator);
}

test "Flag first_option success" {
    const cmd = get_simple_command_with_two_options();
    const allocator = std.testing.allocator;
    const io = std.testing.io;

    const arg_tokens = [_][:0]const u8{
        "--first_option",
    };

    var result = try cmd.parseArguments(io, allocator, &arg_tokens);
    defer result.deinit(allocator);

    const first_option_value = try result.get_value(bool, "first_option") orelse false;
    try std.testing.expect(first_option_value);
}

test "Flag required option not given fail" {
    const cmd = get_simple_command_with_two_options();
    const allocator = std.testing.allocator;
    const io = std.testing.io;

    const arg_tokens = [_][:0]const u8{
        "-s",
        "-10",
    };

    const result = cmd.parseArguments(io, allocator, &arg_tokens);

    try std.testing.expectError(ParseError.MissingRequiredOption, result);
}

test "Flag first_option no shortname fail" {
    const cmd = get_simple_command_with_two_options();
    const allocator = std.testing.allocator;
    const io = std.testing.io;

    const arg_tokens = [_][:0]const u8{
        "-f",
        "--second_option",
        "-10",
    };

    const result = cmd.parseArguments(io, allocator, &arg_tokens);

    try std.testing.expectError(ParseError.UnknownOption, result);
}

test "Flag second_option not given success" {
    const cmd = get_simple_command_with_two_options();
    const allocator = std.testing.allocator;
    const io = std.testing.io;

    const arg_tokens = [_][:0]const u8{
        "--first_option",
    };

    var result = try cmd.parseArguments(io, allocator, &arg_tokens);
    defer result.deinit(allocator);

    const second_option_value = try result.get_value(i32, "second_option") orelse 0;
    try std.testing.expect(second_option_value == 0);
}

test "Flag second_option given success" {
    const cmd = get_simple_command_with_two_options();
    const allocator = std.testing.allocator;
    const io = std.testing.io;

    const arg_tokens = [_][:0]const u8{
        "--first_option",
        "-s",
        "-10",
    };

    var result = try cmd.parseArguments(io, allocator, &arg_tokens);
    defer result.deinit(allocator);

    const second_option_value = try result.get_value(i32, "second_option") orelse 0;
    try std.testing.expect(second_option_value == -10);
}

test "Flag both_options given success" {
    const cmd = get_simple_command_with_two_options();
    const allocator = std.testing.allocator;
    const io = std.testing.io;

    const arg_tokens = [_][:0]const u8{
        "--first_option",
        "--second_option",
        "-10",
    };

    var result = try cmd.parseArguments(io, allocator, &arg_tokens);
    defer result.deinit(allocator);

    const first_option_value = try result.get_value(bool, "first_option") orelse false;
    const second_option_value = try result.get_value(i32, "second_option") orelse 0;

    try std.testing.expect(first_option_value);
    try std.testing.expect(second_option_value == -10);
}

test "Flag interchanging format success" {
    const cmd = get_simple_command_with_two_options();
    const allocator = std.testing.allocator;
    const io = std.testing.io;

    const arg_tokens = [_][:0]const u8{
        "-first_option",
        "--s",
        "-10",
    };

    var result = try cmd.parseArguments(io, allocator, &arg_tokens);
    defer result.deinit(allocator);

    const first_option_value = try result.get_value(bool, "first_option") orelse false;
    const second_option_value = try result.get_value(i32, "second_option") orelse 0;

    try std.testing.expect(first_option_value);
    try std.testing.expect(second_option_value == -10);
}

test "Invoke command with options success" {
    const cmd = get_simple_command_with_two_options();
    const allocator = std.testing.allocator;
    const io = std.testing.io;

    const arg_tokens = [_][:0]const u8{
        "-first_option",
        "--s",
        "-10",
    };

    var result = try cmd.parseArguments(io, allocator, &arg_tokens);
    defer result.deinit(allocator);

    result.invoke();
}

test "Invoke command with no options success" {
    const cmd = get_simple_command_with_two_options();
    const allocator = std.testing.allocator;
    const io = std.testing.io;

    const arg_tokens = [_][:0]const u8{};

    var result = try cmd.parseArguments(io, allocator, &arg_tokens);
    defer result.deinit(allocator);

    result.invoke();
}

test "Invoke sub command with no options success" {
    const cmd = get_command_with_subcommand_and_options();
    const allocator = std.testing.allocator;
    const io = std.testing.io;

    const arg_tokens = [_][:0]const u8{
        "sub_command_first",
    };

    var result = try cmd.parseArguments(io, allocator, &arg_tokens);
    defer result.deinit(allocator);

    result.invoke();
}

test "Invoke sub sub command with no options success" {
    const cmd = get_command_with_subcommand_and_options();
    const allocator = std.testing.allocator;
    const io = std.testing.io;

    const arg_tokens = [_][:0]const u8{
        "sub_command_first",
        "sub_sub_command_first",
    };

    var result = try cmd.parseArguments(io, allocator, &arg_tokens);
    defer result.deinit(allocator);

    result.invoke();
}

test "Flag option incorrect input with extra command" {}

test "Flag option incorrect input with extra option" {}

test "Flag option incorrect input with extra value" {}

test "Nonexistent option" {}
