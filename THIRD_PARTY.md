# Third-party components

The [MIT license](LICENSE) covers Watdex's original source. Other projects keep their own terms.

## Included in locally built APKs

| Dependency | Version | License |
| --- | --- | --- |
| [OkHttp](https://github.com/square/okhttp) by Square | 3.14.9 | [Apache 2.0](licenses/Apache-2.0.txt) |
| [Okio](https://github.com/square/okio) by Square | 1.17.5 | [Apache 2.0](licenses/Apache-2.0.txt) |
| [commonmark-java](https://github.com/commonmark/commonmark-java) including GFM tables and strikethrough | 0.24.0 | [BSD 2-Clause](licenses/commonmark.txt), copyright 2015 Atlassian Pty Ltd |

The build downloads JARs from Maven Central and checks SHA-256 digests. It packages the license texts with the APK. The files in `screens/` are rendered from Watdex views with sample data.

## Separate runtime

The repository and APK do not contain the Codex binaries. The runtime setup downloads the ARM64 musl CLI, code mode host and bubblewrap from the [OpenAI Codex 0.180.0 release](https://github.com/openai/codex/releases/tag/rust-v0.180.0). See [Codex's license](https://github.com/openai/codex/blob/rust-v0.180.0/LICENSE) and [bubblewrap's license](https://github.com/containers/bubblewrap/blob/main/COPYING) for their terms. Installing runtime tools does not provide model access.

## Design references

[SmartCodex](https://github.com/Qualzz/SmartCodex), [Agent Watch](https://github.com/tokko/agent-watch) and [WearAgent](https://github.com/Swart-G/wear-codex) informed the interaction design. Their source code, illustrations and screenshots are not bundled.
