# Troubleshooting

## Verified keyboard shortcuts for V2.8

- `Ctrl+F1`: import into the active block tab
- `Ctrl+F3`: export the active block tab
- `Ctrl+F6`: compile the project

These shortcuts are more reliable than toolbar coordinates on this machine.

## Compile says zero errors but LAD shows invalid networks

The compiler can accept a block while the LAD editor still cannot render one or more networks cleanly.

If the UI shows `无效程序段`:

1. split the AWL into smaller `NETWORK` blocks
2. keep one rung or action per network
3. separate independent `MOV`, `S`, `R`, timer, and output operations
4. reimport and check the LAD view again

## Import succeeds but compile says a call has no matching subroutine

This usually means the subroutine display name drifted during import.

Typical symptom in the output window:

- caller error like `调用指令没有对应的子例程`
- compile list shows `SBR_15 (SBR15)` instead of the expected Chinese block name

Fix:

1. prepare the AWL as local `ANSI/GBK`
2. make the file name match the intended display name, for example `脉冲气动.awl`
3. if needed, update the `SUBROUTINE_BLOCK 显示名:SBRxx` header to the same display name
4. import again into the active tab with `Ctrl+F1`
5. compile again with `Ctrl+F6`

Use [scripts/prepare_200smart_awl_file.ps1](../scripts/prepare_200smart_awl_file.ps1) to normalize encoding and block display name before reimport.

## Exported AWL opens garbled or reimport behaves strangely

V2.8 block exports are local `ANSI/GBK`, not UTF-8.

If you edit an exported file in a UTF-8 editor and then reimport it directly, you can get:

- garbled Chinese block names or comments
- subroutine display-name drift
- unexpected import or compile behavior

Normalize the file back to local `ANSI/GBK` before import.

## Ctrl+F1 or Ctrl+F3 acts on the wrong block

In V2.8, the active editor tab matters more than tree selection for shortcut import and export.

Before using `Ctrl+F1` or `Ctrl+F3`:

1. bring the intended block tab to the foreground
2. then run the shortcut

If you only click the tree and the old tab stays active, the shortcut can operate on the wrong block.

## Import dialog does not appear

Common causes:

- the project window lost focus
- a modal dialog is already open
- the shortcut was sent while another pane had focus

Bring `MWSmart` to the foreground, send `Esc`, then retry.

## Output window cannot be found

The V2.8 helper scripts read the output listbox by UIAutomation id `20260`.

If the output window is closed or docked differently, reopen or show the output pane and retry.
