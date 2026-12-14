# Commandline

[![CI](https://github.com/jonchisko/commandline/actions/workflows/zig_action.yml/badge.svg?branch=master)](https://github.com/jonchisko/commandline/actions/workflows/zig_action.yml)
[![Zig](https://img.shields.io/badge/Zig-0.17.0-F7A41D?logo=zig&logoColor=white)](https://ziglang.org/)
[![License](https://img.shields.io/github/license/jonchisko/commandline)](LICENSE)
![Dependencies](https://img.shields.io/badge/dependencies-zero-brightgreen)
![Status](https://img.shields.io/badge/status-WIP-orange)
![Last commit](https://img.shields.io/github/last-commit/jonchisko/commandline)
![Code size](https://img.shields.io/github/languages/code-size/jonchisko/commandline)
[![GitHub stars](https://img.shields.io/github/stars/jonchisko/commandline)](https://github.com/jonchisko/commandline/stargazers)
[![GitHub issues](https://img.shields.io/github/issues/jonchisko/commandline)](https://github.com/jonchisko/commandline/issues)
<!--
[![Latest release](https://img.shields.io/github/v/release/jonchisko/commandline?color=blue)](https://github.com/jonchisko/commandline/releases/latest)
-->

Commandline is a simple commandline parsing library. Still `WIP`. Readme: **TODO**

## How to add the library to your own project

### Fetch the library

Run one of the below commands in your terminal within your Zig project folder.
These commands automatically add the dependency and hash to your build.zig.zon:
```
# Fetch and save to build.zig.zon in one step
zig fetch --save https://github.com/user/my-library/archive/refs/tags/v1.2.0.tar.gz

# Or fetch via git ref
zig fetch --save git+https://github.com/user/my-library#v1.2.0
```

### Adjust the build

Then appropriately adjust your build.zig file:

```zig
pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const exe = b.addExecutable(.{
        .name = "my-app",
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });

    // IMPORTANT: Pull in the library
    const my_library = b.dependency("my_library", .{
        .target = target,
        .optimize = optimize,
    });
    exe.root_module.addImport("my_library", my_library.module("my_library"));

    b.installArtifact(exe);
}
```

## Examples
**Todo** -> link to examples in the folder
**Todo** -> add some examples directly to the readme

## License

This project is licensed under the MIT License.
See the [LICENSE](LICENSE) file for details.
