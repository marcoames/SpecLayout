# SpecLayout

SpecLayout is a World of Warcraft addon that assigns independent Cooldown Manager and Edit Mode layouts to Primary and Secondary talent groups.

## Features

- Separate Cooldown Manager profile for each talent group.
- Separate Edit Mode layout for each talent group.
- Automatic application after talent group changes.
- Profiles persist in `SpecLayoutDB` across UI reloads and game restarts.
- Safe combat handling for pending CDM activation.

## Installation

Copy the `SpecLayout` folder into:

```text
World of Warcraft\_forever_\Interface\AddOns\
```

The installed folder must contain:

```text
SpecLayout\
├── SpecLayout.toc
└── SpecLayout.lua
```

## Configuration

Open WoW AddOns settings and select **SpecLayout**. Use the rows to choose one Cooldown Manager layout and one Edit Mode layout for each talent group.

## Testing

`SpecLayout_test.lua` uses an isolated Lua mock and is not loaded by the addon.

Install Lupa in a local virtual environment:

```powershell
py -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
```

Run the test:

```powershell
.\.venv\Scripts\python.exe -c "from lupa import LuaRuntime; r=LuaRuntime(unpack_returned_tuples=True); r.execute(open('SpecLayout_test.lua','rb').read().decode('utf-8'))"
```

## Repository Files

- `SpecLayout.toc` - addon metadata and loading declaration.
- `SpecLayout.lua` - addon implementation.
- `SpecLayout_test.lua` - isolated development test.
- `.gitignore` - excludes local Python and editor files.
