# proton-lumoria

Proton-Lumoria is a fork of [GE-Proton](https://github.com/GloriousEggroll/proton-ge-custom) by GloriousEggroll. Each release is built from a pinned GE-Proton tag with Lumoria's patches on top. Everything except the patches in `patches/` comes from GE-Proton and the projects it builds on, and their licenses apply.

Report problems with these builds at [rysas/proton-lumoria](https://github.com/rysas/proton-lumoria/issues), not on GE-Proton's or Valve's trackers. GE-Proton doesn't support unofficial builds, so first check whether a problem also happens on the official GE-Proton release with the same version.

### Old Man Brain Notes - When GE-Proton releases

Run `./bump.sh`. It moves `proton-ge-custom` to the tag of GE's latest published release for this branch's Proton version, resets `REVISION` to 1, checks that every patch still applies, and prints the tag to push. If a patch no longer applies, update it against the new GE tag first. Then commit and push the tag:

```sh
./bump.sh
git commit -m "Update to GE-Proton11-13"
git tag -a proton-lumoria-11-13.1 -m "Based on GE-Proton11-13"
git push origin proton-11 proton-lumoria-11-13.1
```

To change only the patches for the same GE version, increase `REVISION`, commit, and push the matching tag, for example `proton-lumoria-11-12.2`.

## Building locally

```sh
./build.sh
./build.sh prepare
./build.sh build
REPO=rysas/proton-lumoria ./release.sh
```

- `./build.sh` prepares and builds, writing the tarball and checksum to `out/`.
- `prepare` makes a patched copy of `proton-ge-custom` in `build/ge-source` and applies the patches there. The submodule itself is never modified, so it always matches its GE tag.
- `build` only builds an already prepared tree.
- `release.sh` uploads a local build with `gh`, as an alternative to the workflow.

## License

- The build scripts and workflows are derived from GE-Proton's and are under the BSD-3-Clause license in `LICENSE.proton`, inherited from GE-Proton and Valve's Proton. `LICENSE` is GE-Proton's top-level notice.
- The patches in `patches/` modify Wine, so they are under Wine's LGPL-2.1-or-later.
- Each release tarball ships Proton's combined `LICENSE`, which bundles every component's license, plus `LICENSE.OFL` for the fonts and `PATENTS.AV1`.
