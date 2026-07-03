fastlane documentation
----

# Installation

Make sure you have the latest version of the Xcode command line tools installed:

```sh
xcode-select --install
```

For _fastlane_ installation instructions, see [Installing _fastlane_](https://docs.fastlane.tools/#installing-fastlane)

# Available Actions

## iOS

### ios upload_listing

```sh
[bundle exec] fastlane ios upload_listing
```

Upload App Store metadata + screenshots to App Store Connect (no binary, no submit)

### ios upload_metadata_only

```sh
[bundle exec] fastlane ios upload_metadata_only
```

Upload ONLY the text metadata (ASO/SEO) — no screenshots, no binary, no submit

----

This README.md is auto-generated and will be re-generated every time [_fastlane_](https://fastlane.tools) is run.

More information about _fastlane_ can be found on [fastlane.tools](https://fastlane.tools).

The documentation of _fastlane_ can be found on [docs.fastlane.tools](https://docs.fastlane.tools).
