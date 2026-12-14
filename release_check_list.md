# Release check list

- [ ] Bump .version in build.zig.zon
- [ ] Update CHANGELOG.md
- [ ] Run zig build test cleanly
- [ ] Verify .paths in build.zig.zon includes everything consumers need (and nothing extra)
- [ ] Verify the package builds from a clean zig fetch (test in a throwaway project)
- [ ] Push the tag, then create the GitHub Release
- [ ] Make no further changes - consumers fetch directly from the tarball URL