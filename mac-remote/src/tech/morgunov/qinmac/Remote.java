package tech.morgunov.qinmac;

import android.app.Activity;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothClass;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothHidDevice;
import android.bluetooth.BluetoothHidDeviceAppSdpSettings;
import android.bluetooth.BluetoothProfile;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.KeyEvent;
import android.widget.TextView;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * A Mac by the phone's own keys: over Bluetooth the phone is a keyboard. Nothing is installed on the Mac.
 * A key goes down on the Mac when it does here and up when it is let go, so holding one repeats as on any keyboard.
 */
public class Remote extends Activity {
    private static final int KEYBOARD = 1, MEDIA = 3;
    /** A keyboard (a byte of modifiers, one key) and media keys (one 16-bit usage). A Mac remembers this from the day it was
     *  paired: after a change here pair them again. */
    private static final byte[] DESCRIPTOR = bytes(
        0x05, 0x01, 0x09, 0x06, 0xA1, 0x01, 0x85, KEYBOARD, 0x05, 0x07,
        0x19, 0xE0, 0x29, 0xE7, 0x15, 0x00, 0x25, 0x01, 0x75, 0x01, 0x95, 0x08, 0x81, 0x02,
        0x19, 0x00, 0x29, 0xFF, 0x15, 0x00, 0x26, 0xFF, 0x00, 0x75, 0x08, 0x95, 0x01, 0x81, 0x00, 0xC0,
        0x05, 0x0C, 0x09, 0x01, 0xA1, 0x01, 0x85, MEDIA,
        0x19, 0x00, 0x2A, 0xFF, 0x03, 0x15, 0x00, 0x26, 0xFF, 0x03, 0x75, 0x10, 0x95, 0x01, 0x81, 0x00, 0xC0);
    private static final int CONTROL_COMMAND = 0x09;

    private final boolean ru = Locale.getDefault().getLanguage().equals("ru");
    private TextView screen;
    private BluetoothAdapter adapter;
    private BluetoothHidDevice hid;
    private BluetoothDevice mac;
    private boolean registered;
    private boolean connected;
    private boolean visible;
    private boolean leaving;
    private boolean restarted;
    private boolean opening;
    private int again;
    /** Which of the paired computers is tried now, while it is not known which one is meant. */
    private int turn;
    /** The keys that are down on the Mac now. */
    private int heldKey, heldMedia;
    /** What is done when the answer waited for while leaving does not come. */
    private Runnable limit;
    private String status = "";

    private static byte[] bytes(int... values) {
        byte[] b = new byte[values.length];
        for (int i = 0; i < b.length; i++) b[i] = (byte) values[i];
        return b;
    }

    private String off() { return say("Bluetooth is off. Any key: turn it on", "Bluetooth выключен. Любая кнопка: включить"); }
    private String say(String en, String russian) { return ru ? russian : en; }

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        screen = new TextView(this);
        screen.setTypeface(Typeface.MONOSPACE);
        screen.setTextSize(14);
        screen.setTextColor(Color.WHITE);
        screen.setBackgroundColor(Color.BLACK);
        screen.setPadding(24, 24, 8, 8);
        setContentView(screen);
        adapter = BluetoothAdapter.getDefaultAdapter();
    }

    @Override protected void onStart() {
        super.onStart();
        visible = true;
        if (leaving) show(say("Looking for the Mac...", "Ищу Mac...")); else open();
    }

    private void open() {
        if (opening || adapter == null) return;
        if (!adapter.isEnabled()) { opening = true; show(say("Turning Bluetooth on...", "Включаю Bluetooth...")); adapter.enable(); turnedOn(20); return; }
        show(say("Looking for the Mac...", "Ищу Mac..."));
        opening = adapter.getProfileProxy(this, new BluetoothProfile.ServiceListener() {
            @Override public void onServiceConnected(int profile, BluetoothProfile proxy) {
                opening = false;
                if (!visible) { adapter.closeProfileProxy(BluetoothProfile.HID_DEVICE, proxy); return; }
                hid = (BluetoothHidDevice) proxy;
                register(4);
            }
            /** Bluetooth has gone off, and with it every answer still waited for. */
            @Override public void onServiceDisconnected(int profile) {
                hid = null; opening = connected = registered = false;
                if (leaving) left(); else if (visible && !restarted) show(off());
            }
        }, BluetoothProfile.HID_DEVICE);
    }

    private void turnedOn(final int tries) {
        later(500, new Runnable() { @Override public void run() {
            boolean on = adapter.isEnabled();
            if (visible && !on && tries > 0) { turnedOn(tries - 1); return; }
            opening = false;
            if (!visible) return;
            if (on) open(); else show(off());
        } });
    }

    /** Android lets one app at a time be a keyboard. When the one before was killed with a connection open, its place stays
     *  taken until Bluetooth is turned off and on. */
    private void register(final int tries) {
        if (hid == null || registered || !visible) return;
        if (hid.registerApp(new BluetoothHidDeviceAppSdpSettings("Qin", "Remote", "Qin", BluetoothHidDevice.SUBCLASS1_KEYBOARD, DESCRIPTOR),
            null, null, getMainExecutor(), events)) return;
        if (tries > 0) { later(500, new Runnable() { @Override public void run() { register(tries - 1); } }); return; }
        if (restarted) { show(say("Another app is the keyboard now", "Клавиатурой сейчас другое приложение")); return; }
        restarted = true;
        show(say("Restarting Bluetooth...", "Перезапускаю Bluetooth..."));
        adapter.disable();
        later(500, new Runnable() {
            private int left = 40;
            @Override public void run() {
                int state = adapter.getState();
                if (state == BluetoothAdapter.STATE_ON && hid == null) { if (visible) open(); return; }
                if (left-- == 0) { restarted = false; if (visible) show(off()); return; }
                // Also after the screen is left: it was on before, and we have turned it off.
                if (state == BluetoothAdapter.STATE_OFF) adapter.enable();
                later(500, this);
            }
        });
    }
    private void later(int ms, Runnable what) { screen.postDelayed(what, ms); }

    /** Only while it is on the screen: nothing may reach the Mac from a pocket. First the connection is closed and only then
     *  the place of the keyboard is given back: the other way round it stays taken. */
    @Override protected void onStop() {
        super.onStop();
        visible = false;
        if (hid == null || leaving) return;
        leaving = true;
        if (connected) {
            release();
            hid.disconnect(mac);
            within(3000, new Runnable() { @Override public void run() { leave(); } });
        } else leave();
    }
    private void leave() {
        if (!registered || hid == null || !hid.unregisterApp()) { left(); return; }
        within(2000, new Runnable() { @Override public void run() { left(); } });
    }
    private void within(int ms, Runnable otherwise) {
        screen.removeCallbacks(limit);
        limit = otherwise;
        if (otherwise != null) later(ms, otherwise);
    }
    private void left() {
        within(0, null);
        if (hid != null) adapter.closeProfileProxy(BluetoothProfile.HID_DEVICE, hid);
        hid = null; opening = connected = registered = leaving = false;
        if (visible) open();
    }

    private final BluetoothHidDevice.Callback events = new BluetoothHidDevice.Callback() {
        @Override public void onAppStatusChanged(BluetoothDevice device, boolean now) {
            registered = now;
            if (leaving) { if (!now) left(); }
            else if (now) { restarted = false; again = 5; connect(); }
        }
        @Override public void onConnectionStateChanged(BluetoothDevice device, int state) {
            if (state == BluetoothProfile.STATE_CONNECTED) {
                mac = device; connected = true; again = 5;
                getPreferences(MODE_PRIVATE).edit().putString("mac", device.getAddress()).apply();
                show(say("Connected", "Связь есть"));
            } else if (state == BluetoothProfile.STATE_DISCONNECTED) {
                connected = false; turn++;
                if (leaving) leave();
                else if (again-- > 0) later(1500, new Runnable() { @Override public void run() { if (visible && !connected && !leaving) connect(); } });
                else show(say("No connection. Any key: try again", "Нет связи. Любая кнопка: ещё раз"));
            }
        }
        @Override public void onGetReport(BluetoothDevice device, byte type, byte id, int size) {
            if (hid != null) hid.replyReport(device, type, id, new byte[2]);
        }
    };

    /** The computer connected last, while it is paired; with none yet, the paired ones in turn. To take another one,
     *  connect to the phone from it. */
    private BluetoothDevice computer() {
        String last = getPreferences(MODE_PRIVATE).getString("mac", "");
        List<BluetoothDevice> all = new ArrayList<>();
        for (BluetoothDevice d : adapter.getBondedDevices()) {
            BluetoothClass c = d.getBluetoothClass();
            if (d.getAddress().equals(last)) return d;
            if (c != null && c.getMajorDeviceClass() == BluetoothClass.Device.Major.COMPUTER) all.add(d);
        }
        return all.isEmpty() ? null : all.get(turn % all.size());
    }
    /** When no computer is paired, the phone lets itself be found. */
    private void connect() {
        if (hid == null || !registered) return;
        mac = computer();
        if (mac == null) {
            show(say("On the Mac: Settings, Bluetooth, this phone, Connect", "На Mac: Настройки, Bluetooth, этот телефон, Подключить"));
            startActivity(new Intent(BluetoothAdapter.ACTION_REQUEST_DISCOVERABLE));
            return;
        }
        show(say("Connecting...", "Соединяюсь..."));
        hid.connect(mac);
    }

    private void show(String now) {
        status = now;
        String name = mac == null || mac.getName() == null ? "Mac" : mac.getName();   // no name while Bluetooth is off
        screen.setText(name + "\n\n" + say(
            "Arrows, OK: as on a keyboard\nBack: Esc\n\n*  quieter       #  louder\n1  space         2  full screen\n3  mute          4  track back\n5  next track    6  play/pause\n8  brighter      9  dimmer\n\n7  next remote\n0  exit",
            "Стрелки, OK: как на клавиатуре\nНазад: Esc\n\n*  тише          #  громче\n1  пробел        2  весь экран\n3  без звука     4  трек назад\n5  трек вперёд   6  пуск/пауза\n8  ярче          9  темнее\n\n7  следующий пульт\n0  выход")
            + "\n\n" + status);
    }

    private static int key(int code) {
        switch (code) {
            case KeyEvent.KEYCODE_DPAD_UP: return 0x52;
            case KeyEvent.KEYCODE_DPAD_DOWN: return 0x51;
            case KeyEvent.KEYCODE_DPAD_LEFT: return 0x50;
            case KeyEvent.KEYCODE_DPAD_RIGHT: return 0x4F;
            case KeyEvent.KEYCODE_DPAD_CENTER: case KeyEvent.KEYCODE_ENTER: return 0x28;
            case KeyEvent.KEYCODE_BACK: return 0x29;
            case KeyEvent.KEYCODE_1: return 0x2C;
            case KeyEvent.KEYCODE_2: return 0x09;   // F, with Control and Command
            default: return 0;
        }
    }
    private static int media(int code) {
        switch (code) {
            case KeyEvent.KEYCODE_STAR: case KeyEvent.KEYCODE_VOLUME_DOWN: return 0xEA;
            case KeyEvent.KEYCODE_POUND: case KeyEvent.KEYCODE_VOLUME_UP: return 0xE9;
            case KeyEvent.KEYCODE_3: return 0xE2;
            case KeyEvent.KEYCODE_4: return 0xB6;
            case KeyEvent.KEYCODE_5: return 0xB5;
            case KeyEvent.KEYCODE_6: return 0xCD;
            case KeyEvent.KEYCODE_8: return 0x6F;
            case KeyEvent.KEYCODE_9: return 0x70;
            default: return 0;
        }
    }
    private void keyboard(int modifiers, int key) { hid.sendReport(mac, KEYBOARD, bytes(modifiers, key)); }
    private void consumer(int usage) { hid.sendReport(mac, MEDIA, bytes(usage & 0xFF, usage >> 8)); }
    private void release() { heldKey = heldMedia = 0; if (connected) { keyboard(0, 0); consumer(0); } }

    @Override public boolean onKeyDown(int code, KeyEvent event) {
        int key = key(code), media = media(code);
        if (key == 0 && media == 0) return code == KeyEvent.KEYCODE_0 || code == KeyEvent.KEYCODE_7 || super.onKeyDown(code, event);
        if (event.getRepeatCount() > 0) return true;
        if (leaving) return true;
        else if (hid == null || !adapter.isEnabled()) open();
        else if (!connected) { again = 5; connect(); }
        else if (key != 0) { heldKey = code; keyboard(code == KeyEvent.KEYCODE_2 ? CONTROL_COMMAND : 0, key); }
        else { heldMedia = code; consumer(media); }
        return true;
    }
    @Override public boolean onKeyUp(int code, KeyEvent event) {
        if (code == KeyEvent.KEYCODE_0 || code == KeyEvent.KEYCODE_7) { moveTaskToBack(true); return true; }
        if (key(code) == 0 && media(code) == 0) return super.onKeyUp(code, event);
        // Only the key that is let go: another one may still be held.
        if (code == heldKey) { heldKey = 0; if (hid != null && connected) keyboard(0, 0); }
        if (code == heldMedia) { heldMedia = 0; if (hid != null && connected) consumer(0); }
        return true;
    }
}
