# adb safety net (optional, recommended)

## Why
The InkPalm Plus has no key combination for recovery or fastboot: the only way back to stock is
`adb reboot fastboot`. A freshly wiped KompaktOS starts with USB debugging **off**. So if the
display stays blank after flashing, you cannot reach the phone without opening the case.

The safety net makes adb work on the first boot after the wipe, with your computer already
trusted and without touching the screen.

## How to use it
The commands below assume your baked image is called `baked.img`, in the folder you run them from.

1. Bake the system image as usual (README, step 3).
2. Make sure your computer has an adb key (this creates `~/.android/adbkey.pub` if it is missing):
   ```bash
   adb devices
   ```
3. Add the safety net (from the repo folder; it uses `~/.android/adbkey.pub`, or pass another `.pub` file as a second argument):
   ```bash
   tools/add_adb_safety_net.sh baked.img
   ```
4. Continue with `build_super.py` and flashing. Ideally test it in a DSU first (below).

After flashing, leave USB debugging and Developer options **on**: turning them off switches adb off again.

## Test it before you wipe (optional, DSU)
A DSU boots the image once, next to stock, with a fresh empty data partition, like after `-w`.
On stock Android 11, with adb authorised:
1. Enable the DSU installer and copy the image to the phone:
   ```bash
   adb shell setprop persist.sys.fflag.override.settings_dynamic_system true
   ```
   ```bash
   gzip -1 -k baked.img
   ```
   ```bash
   adb push baked.img.gz /sdcard/Download/
   ```
2. Start the install (the image size is filled in for you):
   ```bash
   adb shell am start-activity -n com.android.dynsystem/com.android.dynsystem.VerificationActivity -a android.os.image.action.START_INSTALL -d file:///storage/emulated/0/Download/baked.img.gz --el KEY_SYSTEM_SIZE $(wc -c < baked.img) --el KEY_USERDATA_SIZE 4294967296
   ```
3. Wait until the install has finished (about 10 minutes). This command waits and prints
   `install finished` when it is done:
   ```bash
   until adb logcat -d | grep -q INSTALL_COMPLETED; do sleep 15; done; echo install finished
   ```
4. Boot into the DSU. (Moaan's notification shade hides the DSU notification, so this uses adb.)
   ```bash
   adb shell am startservice -n com.android.dynsystem/.DynamicSystemInstallationService -a com.android.dynsystem.ACTION_REBOOT_TO_DYN_SYSTEM
   ```
5. **Don't touch the screen.** Wait for adb to come back, then check it works:
   ```bash
   adb wait-for-device shell id
   ```
   The test passed if this prints `uid=2000(shell) ...`.
6. Go back to stock (a DSU boot is one-shot, so a normal reboot returns to stock):
   ```bash
   adb reboot
   ```
7. Once stock has started, remove the DSU and tidy up:
   ```bash
   adb wait-for-device shell am startservice -n com.android.dynsystem/.DynamicSystemInstallationService -a com.android.dynsystem.ACTION_DISCARD_INSTALL
   ```
   ```bash
   adb shell rm /sdcard/Download/baked.img.gz
   ```
   ```bash
   adb shell setprop persist.sys.fflag.override.settings_dynamic_system false
   ```

## What it changes
- `/adb_keys` becomes a regular file holding your adb public key (root:root 0644, label
  `u:object_r:system_file:s0`). On KompaktOS it is a symlink to a file that does not exist on the
  stock product partition. adbd reads `/adb_keys` as well as its usual key list, so the key
  survives a wipe.
- `persist.sys.usb.config=adb` is added to `/system/build.prop`, so adbd starts early in boot,
  before the Android framework. adb then works even if the framework crashes or the display is dead.

`ro.adb.secure` is not changed: only your key is trusted.

## Security
- Whoever has your private key (`~/.android/adbkey`) gets an adb shell over USB, with no prompt and
  even with the screen locked. The shell user can install apps, read shared storage and grant
  permissions. If the GSI's `su` answers the shell user (check with `adb shell su -c id`), that is root too.
  Keep that key file private.
- Revoking USB debugging authorisations on the phone does not remove `/adb_keys`. Only reflashing
  without the safety net does.
- `adbkey.pub` ends with a `user@host` comment, which is copied into the image. Don't share an
  image that has your key in it.

## Tested
InkPalm Plus V09, KompaktOS 1.2 Global Vanilla, first in a fresh DSU and then on the real flash,
with no screen interaction:
- `adb devices` showed `device` about 50 s after reboot, and `adb shell id` worked.
- Android 16's Trade-In Mode was not active (`persist.adb.tradeinmode` empty), and USB debugging
  showed as on (`settings get global adb_enabled` = 1).
- Still the same after the setup wizard and after a reboot.
- `adb reboot fastboot` reached fastbootd.

Pitfalls: never set `persist.adb.tradeinmode=-1` (Android 16 then stops adbd), and the stock vendor
init stops adbd when `persist.sys.adb_enable=0`.

## Another way into fastbootd
If `adb reboot fastboot` ever fails, go through U-Boot fastboot instead:
```bash
adb reboot bootloader
```
```bash
fastboot reboot fastboot
```
U-Boot fastboot reports `unlocked: no`, which is normal there. To leave U-Boot fastboot without
flashing, use `fastboot continue` (`fastboot reboot` does nothing there).
