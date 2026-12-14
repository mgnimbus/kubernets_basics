# Vim Basics for VS Code Users

In the exam you edit YAML in a terminal. The LF instructions describe vi's insert mode and nano isn't mentioned, so plan on **vim**. You don't need to be fast at vim, only steady. About 30 commands cover every CKA edit.

**Practice on the lab CP node:** run `vimtutor` once (lessons 1–2, about 25 min), then do the drills at the bottom of this page.

## 1 · The one idea: modes

In VS Code, keys always type text. In vim, they do so only in **Insert mode**.

| Mode | How you get there | What the keys do | VS Code analogy |
|---|---|---|---|
| **Normal** (the default) | `Esc` | move, delete, copy, paste | holding Ctrl all the time: every key is a shortcut |
| **Insert** | `i` | type text | normal VS Code editing |
| **Visual** | `v` (chars), `V` (lines), `Ctrl+v` (columns) | select, then act on the selection | Shift+arrows / mouse selection |
| **Command** | `:` | save, quit, search & replace, go to line | Command Palette (Ctrl+Shift+P) |

**Panic button:** when lost, press `Esc` `Esc`. That always takes you back to Normal mode.

> The exam disables the **Insert** key, so use `i` to enter Insert mode.

## 2 · Survival: open, save, quit

| Do | Keys (from Normal mode) |
|---|---|
| Open or create a file | `vi file.yaml` (in the shell) |
| Start typing | `i` |
| Stop typing | `Esc` |
| Save | `:w` Enter |
| Save and quit | `:wq` Enter (or `ZZ`) |
| Quit, discard changes | `:q!` Enter |
| Quit when unchanged | `:q` Enter |

**Swap-file warning** (`E325: ATTENTION … .swp`): another vim has the file open, or a previous one crashed. Press `e` to edit anyway, or `q` to quit. Then delete the stale swap file with `rm .file.yaml.swp`.

## 3 · VS Code → vim translation table

All of these run in Normal mode unless marked *(insert)*.

| VS Code | Vim | Notes |
|---|---|---|
| Ctrl+S | `:w` | |
| Ctrl+Z / Ctrl+Shift+Z | `u` / `Ctrl+r` | undo / redo |
| Ctrl+F, then F3 | `/text` Enter, then `n` (`N` goes back) | `*` searches for the word under the cursor |
| Ctrl+H (replace all) | `:%s/old/new/g` | add `c` at the end to confirm each one: `/gc` |
| Ctrl+G (go to line) | `:42` Enter | for "error at line 42" messages |
| Ctrl+Home / Ctrl+End | `gg` / `G` | top / bottom of the file |
| Home / End | `0` (or `^` for the first non-blank) / `$` | |
| Ctrl+← / Ctrl+→ | `b` / `w` | back / forward one word |
| Page Up / Page Down | `Ctrl+u` / `Ctrl+d` | half a page |
| Ctrl+Shift+K (delete line) | `dd` | `5dd` deletes 5 lines |
| Ctrl+X (cut line) | `dd` | the line goes into the paste register |
| Ctrl+C (copy line) | `yy` | "yank" |
| Ctrl+V (paste) | `p` (below) / `P` (above) | pastes lines from `dd`/`yy` |
| Shift+Alt+↓ (duplicate line) | `yyp` | |
| Alt+↓ / Alt+↑ (move line) | `ddp` / `ddkP` | |
| Tab / Shift+Tab on a selection | `V`, select with `j`, then `>` / `<` | `.` repeats the shift |
| Ctrl+] / Ctrl+[ (indent line) | `>>` / `<<` | moves 2 spaces with the vimrc below |
| Ctrl+/ (comment line) | `I#` then `Esc` | `I` inserts at the line start |
| Comment many lines | `Ctrl+v`, `j` down the lines, `I#`, `Esc` | column insert on every line |
| Ctrl+Backspace (delete word) | `db` (Normal) | **don't** use Ctrl+W in Insert mode: in the exam browser it **closes the tab** |
| Ctrl+D (multi-cursor) | `:%s/old/new/gc` or `Ctrl+v` column edits | vim has no multi-cursor |
| Click to place the cursor | `:set mouse=a` | optional, see the vimrc below |

## 4 · Moving around

| Keys | Moves to |
|---|---|
| `h` `j` `k` `l` | left, down, up, right (arrow keys work too) |
| `w` / `b` / `e` | next word start / previous word start / word end |
| `0` / `^` / `$` | line start / first non-blank / line end |
| `gg` / `G` / `:N` | top / bottom / line N |
| `Ctrl+d` / `Ctrl+u` | half a page down / up |
| `{` / `}` | previous / next blank line, handy for jumping between YAML documents |
| `%` | matching bracket (`{}` `[]` in flow-style YAML) |
| `f:` | the next `:` on this line (`;` repeats) |

**Counts:** a number before a command repeats it. `5j` moves down 5 lines and `3dd` deletes 3 lines.

## 5 · Entering Insert mode: pick where the cursor lands

| Keys | Starts typing… |
|---|---|
| `i` / `a` | before / after the cursor |
| `I` / `A` | at the line start / line end |
| `o` / `O` | on a new line below / above, with the indent copied (`autoindent`) |

## 6 · Editing and deleting

| Keys | Does |
|---|---|
| `x` | delete one character |
| `r` + char | replace one character (e.g. fix `2` → `3` in `replicas: 2`) |
| `dw` / `db` | delete to the next word / back one word |
| `D` (or `d$`) | delete to the end of the line |
| `dd` / `Ndd` | delete the line / N lines |
| `dG` | delete from here to the end of the file (e.g. the `status:` block) |
| `cw` / `ciw` | change a word: delete it and enter Insert mode |
| `C` | change to the end of the line, e.g. put the cursor after `image: ` and retype the value |
| `cc` | change the whole line, keeping the indent |
| `J` | join the next line onto this one |
| `.` | **repeat the last edit**, the most useful key in vim |
| `u` | undo |

**Changing an image value:** `/image` Enter, then `f:` `w` `C`, type `nginx:1.28`, `Esc`.

## 7 · Visual mode (selecting)

| Keys | Does |
|---|---|
| `V` then `j`/`k` | select whole lines |
| `v` then motions | select characters |
| `Ctrl+v` then `j`/`k` | select a column (block) |
| then `d` / `y` / `>` / `<` / `c` | delete / copy / indent / outdent / change the selection |
| `gv` | reselect the previous selection |

## 8 · YAML-specific moves

| Need | Do |
|---|---|
| Paste YAML from the docs without a staircase indent | `:set paste`, `i`, Ctrl+Shift+V, `Esc`, `:set nopaste` |
| Indent a pasted block one level | `V` + select, then `>` (`.` again for another level) |
| Find tabs (YAML forbids them) | `:set list`: tabs show as `^I`. Fix with `:retab` |
| Delete the `status:` block from an exported YAML | `/^status` Enter, then `dG` |
| Delete every line matching a pattern (e.g. empty `resources: {}`) | `:g/resources: {}/d` |
| Add a container port line under an existing one | cursor on it, then `yyp`, then `f:` `w` `C` and the new value |
| Check the indentation of a line | `:set cursorcolumn` shows a vertical guide |

## 9 · Exam vimrc

Type this on each task host that needs editing, as part of the per-host routine in topic 00:

```bash
echo 'set et ts=2 sw=2 ai nu' > ~/.vimrc
```

| Setting | Means |
|---|---|
| `et` (`expandtab`) | Tab inserts spaces |
| `ts=2` (`tabstop`) | a tab displays 2 wide |
| `sw=2` (`shiftwidth`) | `>>` / `<<` / autoindent move 2 spaces |
| `ai` (`autoindent`) | a new line keeps the current indent |
| `nu` (`number`) | line numbers, to match YAML error lines |

**Optional for VS Code users:** add `mouse=a` (`set et ts=2 sw=2 ai nu mouse=a`), which lets you click to place the cursor and scroll with the wheel. The catch: the mouse now selects text inside vim, so to copy text out with Ctrl+Shift+C, hold **Shift** while dragging. Try it in the lab and keep it only if it helps.

## 10 · Drills (on the lab CP node)

Make the practice file:

```bash
k create deploy web --image=nginx:1.27 --replicas=2 --port=80 --dry-run=client -o yaml > web.yaml
vi web.yaml
```

Do each drill without the arrow keys. The target is under 3 min for the whole set.

1. Change `replicas: 2` to `5`.
2. Change the image to `nginx:1.28`.
3. Delete the `resources: {}` line and the `status: {}` line. (kubectl 1.37 no longer writes `creationTimestamp: null`.)
4. Duplicate the `containerPort: 80` line and change the copy to `443`. Fix the `- ` list syntax if needed.
5. Add a label `tier: fe` under both `labels:` blocks (template and metadata).
6. Comment out the `strategy: {}` line.
7. Indent a pasted 3-line `resources:` block to sit under the container.
8. Undo the last 3 changes, then redo them.
9. Save, quit, and `k apply -f web.yaml --dry-run=server` to prove it's valid.

<details><summary>Key sequences</summary>

1. `/replicas` Enter, `$`, `r5`
2. `/image` Enter, `f:`, `w`, `C`, type `nginx:1.28`, `Esc`
3. `:g/resources: {}/d` Enter, then `/^status` Enter, `dd`
4. `/containerPort` Enter, `yyp`, `$`, `ciw`, type `443`, `Esc`
5. `/app: web` Enter (the first match is `metadata.labels`), `o`, type `tier: fe`, `Esc`. Then `n` `n` to skip the selector's `matchLabels` and land in the template labels, and `.` to repeat. `o` on the `app: web` line keeps the child indent.
6. `/strategy` Enter, `I#`, `Esc`
7. Paste with `:set paste` on, then `V` `jj` and `>` as many times as needed (`.` repeats)
8. `uuu`, then `Ctrl+r` three times
9. `:wq` Enter
</details>

Related flashcards: [FLASHCARDS.md → 00, cards 21–23](FLASHCARDS.md#00-terminal-speed).
