# Friday Night Funkin': MultiSlice

<p align="center">
  <img src="docs/readme_images/FNF_logo.png" width="500" alt="Friday Night Funkin'">
</p>

<p align="center">
  A community-driven Friday Night Funkin' engine build.
</p>

<p align="center">
  <a href="https://github.com/MultiSliceCrew/MultiSlice/actions">
    <img src="https://img.shields.io/github/actions/workflow/status/MultiSliceCrew/MultiSlice/main.yml?label=Build" alt="Build status">
  </a>
  <a href="https://github.com/MultiSliceCrew/MultiSlice">
    <img src="https://img.shields.io/github/last-commit/MultiSliceCrew/MultiSlice" alt="Last commit">
  </a>
  <a href="https://github.com/MultiSliceCrew/MultiSlice/issues">
    <img src="https://img.shields.io/github/issues/MultiSliceCrew/MultiSlice" alt="Issues">
  </a>
</p>

<p align="center">
  <a href="#about">About</a> 路
  <a href="#features">Features</a> 路
  <a href="#screenshots">Screenshots</a> 路
  <a href="#getting-started">Getting Started</a> 路
  <a href="#modding">Modding</a> 路
  <a href="#multislice-developers">Credits</a>
</p>

---

## About

**MultiSlice** is a community-driven build of [Friday Night Funkin'](https://github.com/FunkinCrew/Funkin), based on its open-source engine.

The project focuses on maintaining and developing a customized version of the engine, with its own build configuration, platform targets, and modding capabilities.

MultiSlice is built with Haxe and the HaxeFlixel ecosystem, following the foundations of the original game.

## Features

- **Multi-platform builds:** CI configuration for Windows, Linux, Android, macOS, and iOS.
- **Mod support:** Polymod-based mod loading.
- **Automatic installs:** Downloaded mods can install by themselves, if you turn it on. See [Installing Mods](docs/INSTALLING_MODS.md).
- **Modding tools:** Chart Editor, Asset Editor (characters, animations and stages) and others, depending on the build configuration.
- **Discord Rich Presence:** Build feature support.
- **Video playback:** Build feature support.
- **Screenshots:** Build feature support.
- **Custom identity:** MultiSlice branding and project configuration.

## Screenshots

<p align="center">
  <img src="docs/readme_images/Menu.png" width="700" alt="MultiSlice menu">
</p>

<p align="center">
  <img src="docs/readme_images/Title_Card.gif" width="500" alt="Title card">
</p>

## Getting Started

### Downloads

Check the project's [GitHub Releases](https://github.com/MultiSliceCrew/MultiSlice/releases) for available builds.

Development builds may also be available through [GitHub Actions](https://github.com/MultiSliceCrew/MultiSlice/actions).

### Building from source

To compile MultiSlice yourself, follow the documentation:

- [General compilation guide](docs/COMPILING.md)
- [Mobile compilation guide](docs/COMPILING_MOBILE.md)

These guides cover the required tools, dependencies, and platform-specific build steps.

## Modding

MultiSlice includes Polymod-based mod support.

For installation instructions, see:

- [Installing Mods](docs/INSTALLING_MODS.md)

To make a mod:

- [Making a mod](docs/MODS.md): the folders, `mod.json`, and how to check and share it
- [Easy mods](docs/EASY_MODS.md): drop pictures, music and charts in a folder
- [Rules](docs/RULES.md): make things happen in a song without code
- [Scripts](docs/HSCRIPT.md): HScript, and also [Lua](docs/LUA.md), [LuaJ](docs/LUAJ.md), [Python](docs/PYTHON.md), [MultiScript](docs/MULTISCRIPT.md) and [compiled scripts (cppia)](docs/CPPIA.md)
- [Advanced mods](docs/ADVANCED_MODS.md): conditions, compatibility with other mods and your own kinds of content
- [Menus](docs/MENUS.md) and [cutscenes](docs/CUTSCENES.md): what the Menu Editor and the Cutscene Editor make
- [Assets](docs/ASSETS.md): how the files of the game are organized

The available modding features can depend on the platform and build configuration.

## Project Configuration

MultiSlice uses `project.hxp` for its project configuration.

Some of its configured values include:

| Setting | Value |
|---|---|
| Project title | MultiSlice |
| Mobile title | MultiSlice |
| Package name | `funkin.multislice` |
| Executable name | `MultiSlice` |
| Version | `0.0.1` |

Build configuration and feature flags can be found in the project configuration files.

---

## MultiSlice Developers

<table align="center">
  <tr>
    <th align="center">Developer</th>
    <th align="center">Role</th>
  </tr>
  <tr>
    <td align="center"><strong>BrenoCooler98</strong></td>
    <td>Head and main programmer of MultiSlice</td>
  </tr>
  <tr>
    <td align="center"><strong>StefanDeluxe93</strong></td>
    <td>Second programmer and helper</td>
  </tr>
</table>

## Contributing

Contributions, bug reports, and suggestions are welcome.

If you find a problem:

1. Check whether it has already been reported.
2. Open an issue with a clear description.
3. Include relevant logs and reproduction steps when possible.

For code contributions, use a fork and submit a pull request.

## Original Project Credits

MultiSlice is based on the open-source work of the **Friday Night Funkin' team**.

Special thanks to:

- [Funkin' Crew](https://github.com/FunkinCrew) 鈥� original game and engine.
- [Haxe](https://haxe.org/) 鈥� programming language.
- [HaxeFlixel](https://haxeflixel.com/) 鈥� game framework.
- [Polymod](https://github.com/larsiusprime/polymod) 鈥� modding framework.

## License

MultiSlice follows the licensing terms of its upstream Friday Night Funkin' source and the licenses of its dependencies.

See the repository's license files for the applicable terms.
