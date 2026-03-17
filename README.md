# numentext-jupyter

Jupyter notebook viewer and cell execution plugin for [NumenText](https://github.com/numentech-co/numentext).

## Features

- Parse and render `.ipynb` v4 notebooks
- Navigate between cells (Up/Down, j/k)
- Edit cell content (Enter to edit, Escape to navigate)
- Execute code cells via subprocess (Python, R, Julia)
- Insert, delete, and toggle cell types
- Save notebooks back to `.ipynb` format
- Handle image outputs (base64 PNG saved to temp files)

## Installation

### Manual

Clone this repository into your NumenText plugins directory:

```bash
mkdir -p ~/.numentext/plugins
cd ~/.numentext/plugins
git clone https://github.com/numentech-co/numentext-jupyter jupyter
```

### Via NumenText

Use the built-in plugin installer:

```
:plugin install numentext-jupyter
```

## Usage

Open any `.ipynb` file in NumenText. The plugin automatically detects the file
type and displays the notebook in a panel.

### Navigation Mode

| Key           | Action                |
|---------------|-----------------------|
| Up / k        | Previous cell         |
| Down / j      | Next cell             |
| Enter         | Enter edit mode       |
| Shift+Enter   | Execute cell          |
| a             | Insert cell above     |
| b             | Insert cell below     |
| dd            | Delete cell           |
| m             | Toggle code/markdown  |

### Edit Mode

| Key       | Action            |
|-----------|-------------------|
| Escape    | Return to nav     |
| Type      | Insert text       |
| Backspace | Delete character  |
| Enter     | New line          |

### Commands

Available from the command palette (Ctrl+Shift+P):

- `jupyter.run_cell` - Run the current cell
- `jupyter.run_all` - Run all cells
- `jupyter.insert_above` - Insert cell above
- `jupyter.insert_below` - Insert cell below
- `jupyter.delete_cell` - Delete current cell
- `jupyter.toggle_type` - Toggle cell type

## Requirements

- NumenText 1.0.0 or later
- Python 3 (for executing Python notebooks)
- Optional: R / Julia for those notebook types

## License

Apache License 2.0 - see [LICENSE](LICENSE) for details.
