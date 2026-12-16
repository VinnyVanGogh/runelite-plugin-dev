import java.awt.BorderLayout;
import java.awt.Color;
import java.awt.Component;
import java.awt.Container;
import java.awt.Dimension;
import java.awt.Font;
import java.awt.Graphics2D;
import java.awt.Image;
import java.awt.image.BufferedImage;
import java.io.File;
import java.io.IOException;
import java.nio.channels.FileChannel;
import java.nio.channels.FileLock;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardOpenOption;
import java.util.HashSet;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.function.BooleanSupplier;
import java.util.function.Consumer;
import java.util.function.LongFunction;
import javax.imageio.ImageIO;
import javax.swing.BorderFactory;
import javax.swing.Box;
import javax.swing.BoxLayout;
import javax.swing.ImageIcon;
import javax.swing.JButton;
import javax.swing.JFrame;
import javax.swing.JLabel;
import javax.swing.JPanel;
import javax.swing.JProgressBar;
import javax.swing.SwingUtilities;
import javax.swing.Timer;
import javax.swing.UIManager;

/**
 * The "RuneLite Dev" loading window, started by scripts/dev-loader.sh (--exec, --progress):
 *
 *   java -Dapple.awt.UIElement=true scripts/ProgressWindow.java \
 *        <status file> <icon png> <title> <log> <fail-close seconds> <loader pid>
 *
 * A plain Swing window: a JVM is always there (the client needs one), so there is no
 * Xcode, no new dependency and no compile step (the JDK runs a single source file).
 * It replaced scripts/progress-window.js (osascript + JXA), whose window never appeared
 * on the Board's Mac (2026-12-11).
 *
 * It only reads. The loader rewrites <status file> at every step:
 *
 *   state=building|handoff|done|failed|cancelled   percent=0..100   text=one line
 *   launch=ID shared with exactly one panel via DEV_LOADER_PANEL_ID
 * A different ID retires this reader before it shows another launch's status or log.
 *
 * Missing or unrecognized status gets five seconds to recover. Cancelling closes quietly.
 * building: the text and the bar. done: closes. failed: the text (the failing plugin) and a
 * "Show log" button that opens only the log argument supplied at launch. The window closes
 * after <fail-close seconds>. A native fallback holds the handoff file locked until exec
 * succeeds or failure is published. An unlocked handoff dismisses the panel neutrally.
 * It also closes when the watched process (the last argument) is gone without ever saying failed
 * or done (killed), 60 seconds after the status first said "Starting ...", and 30 minutes after
 * it opened at all, so nothing can leave it up forever.
 *
 * The watched process is the loader, or under RuneLite Dev.app's native launcher the launcher
 * itself (DEV_LOADER_WATCH_PID): the loader exits before the JVM exists, so the launcher keeps
 * the window up on "Starting RuneLite" and writes done when the client's first window is on
 * screen, or failed if the JVM exits before that (scripts/dev-app/launcher.c).
 *
 * Test modes, no display needed (the tests run them with -Djava.awt.headless=true):
 *   --selftest                                   the close rules, printed PASS/FAIL, exit 1 on a failure
 *   --render <png> <state> <percent> <text>      draw the window's content to a PNG, offscreen
 */
public class ProgressWindow {

	/** What the status file says. */
	static final class Status {
		String state = "unavailable";
		String launch = "";
		boolean execPending;

		boolean belongsTo(String expected) {
			return "unavailable".equals(state) || expected.isEmpty() || launch.equals(expected);
		}
		int percent = 0;
		String text = "";
	}

	/** Parses key=value lines; anything unreadable leaves the defaults. Never throws. */
	static Status parse(List<String> lines) {
		Status s = new Status();
		for (String line : lines) {
			int i = line.indexOf('=');
			if (i <= 0) {
				continue;
			}
			String key = line.substring(0, i);
			String val = line.substring(i + 1);
			switch (key) {
				case "state":
					String state = val.trim();
					s.state = List.of("building", "handoff", "done", "failed", "cancelled").contains(state)
						? state : "unavailable";
					break;
				case "percent":
					try {
						s.percent = Math.max(0, Math.min(100, (int) Math.round(Double.parseDouble(val.trim()))));
					} catch (NumberFormatException ignored) {
						// keep the last good value
					}
					break;
				case "launch":
					s.launch = val;
					break;
				case "text":
					s.text = val;
					break;
				default:
					break;
			}
		}
		return s;
	}

	static Status read(Path file) {
		try {
			if (!Files.isRegularFile(file, LinkOption.NOFOLLOW_LINKS)) return new Status();
			Status s = parse(Files.readAllLines(file, StandardCharsets.UTF_8));
			if ("handoff".equals(s.state)) {
				// A delayed exec may still fail. Never wait on the event thread.
				try (FileChannel channel = FileChannel.open(file, StandardOpenOption.READ, LinkOption.NOFOLLOW_LINKS);
				     FileLock lock = channel.tryLock(0, Long.MAX_VALUE, true)) {
					s.execPending = lock == null;
				}
			}
			return s;
		} catch (IOException | RuntimeException e) {
			return new Status();
		}
	}

	/** When the window goes away. Pure: the clock and "is the loader alive" are passed in. */
	static final class Lifecycle {
		static final long HANDOFF_MS = 1_000L;
		static final long STARTING_MS = 60_000L;
		static final long UNAVAILABLE_MS = 5_000L;
		static final long BACKSTOP_MS = 30 * 60_000L;
		static final int DEAD_POLLS = 3;
		final long failCloseMs;
		final long openedAt;
		long failedAt = 0;
		long startingAt = 0;
		long handoffAt = -1;
		long unavailableAt = -1;
		int deadPolls = 0;

		Lifecycle(long failCloseMs, long now) {
			this.failCloseMs = failCloseMs;
			this.openedAt = now;
		}

		/** @return why the window should close now, or null to stay up */
		String tick(Status s, boolean loaderAlive, long now) {
			if ("unavailable".equals(s.state)) {
				if (unavailableAt < 0) unavailableAt = now;
				return now - unavailableAt >= UNAVAILABLE_MS ? "progress status unavailable" : null;
			}
			unavailableAt = -1;
			if ("cancelled".equals(s.state)) {
				return "launch cancelled";
			}
			if ("done".equals(s.state)) {
				return "the loader started the client";
			}
			if ("failed".equals(s.state)) {
				// The loader exits right after writing this; the failure stays up regardless.
				if (failedAt == 0) {
					failedAt = now;
				}
				return now - failedAt >= failCloseMs ? "the failure was shown long enough" : null;
			}
			if (loaderAlive) {
				deadPolls = 0;
			} else if (++deadPolls >= DEAD_POLLS) {
				return "the loader is gone";
			}
			if ("handoff".equals(s.state) && loaderAlive && !s.execPending) {
				if (handoffAt < 0) {
					handoffAt = now;
				}
				return now - handoffAt >= HANDOFF_MS ? "the launcher handed off to java" : null;
			}
			handoffAt = -1;
			if (!s.execPending && s.text.startsWith("Starting")) {
				if (startingAt == 0) {
					startingAt = now;
				}
				if (now - startingAt > STARTING_MS) {
					return "the client took over 60s to start";
				}
			}
			return now - openedAt > BACKSTOP_MS ? "open for 30 minutes" : null;
		}
	}

	/** The window's content. Built the same for the real window and the offscreen render. */
	static final class Content extends JPanel {
		static final int WIDTH = 440;
		final JLabel icon = new JLabel();
		final JLabel label = new JLabel("Updating plugins");
		final JProgressBar bar = new JProgressBar(0, 100);
		final JButton showLog = new JButton("Show log");
		boolean failed = false;

		Content(Image iconImage) {
			super(new BorderLayout(16, 0));
			setBorder(BorderFactory.createEmptyBorder(18, 20, 16, 20));
			if (iconImage != null) {
				icon.setIcon(new ImageIcon(iconImage.getScaledInstance(64, 64, Image.SCALE_SMOOTH)));
			}
			icon.setPreferredSize(new Dimension(64, 64));
			icon.setVerticalAlignment(JLabel.TOP);
			add(icon, BorderLayout.WEST);

			label.setFont(label.getFont().deriveFont(Font.PLAIN, 14f));
			// A fixed box: HTML labels report a preferred width wider than the wrap width.
			Dimension line = new Dimension(WIDTH - 140, 40);
			label.setPreferredSize(line);
			label.setMaximumSize(line);
			label.setVerticalAlignment(JLabel.TOP);
			bar.setIndeterminate(false);
			bar.setStringPainted(false);
			JPanel right = new JPanel();
			right.setOpaque(false);
			right.setLayout(new BoxLayout(right, BoxLayout.Y_AXIS));
			label.setAlignmentX(Component.LEFT_ALIGNMENT);
			bar.setAlignmentX(Component.LEFT_ALIGNMENT);
			showLog.setAlignmentX(Component.LEFT_ALIGNMENT);
			showLog.setVisible(false);
			right.add(label);
			right.add(Box.createVerticalStrut(10));
			right.add(bar);
			right.add(Box.createVerticalStrut(10));
			right.add(showLog);
			add(right, BorderLayout.CENTER);
			setPreferredSize(new Dimension(WIDTH, 120));
			setLine("Updating plugins");
		}

		private void setLine(String text) {
			// HTML so a long failure wraps instead of widening the window; the text is escaped
			// (a plugin name is data).
			String esc = text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;");
			label.setText("<html>" + esc + "</html>");
		}

		/** Applies one status to what is on screen. */
		void apply(Status s, String title, JFrame frame) {
			if (!s.text.isEmpty()) {
				setLine(s.text);
			}
			bar.setValue(s.percent);
			if ("failed".equals(s.state) && !failed) {
				failed = true;
				bar.setVisible(false);
				showLog.setVisible(true);
				label.setForeground(new Color(0xB0, 0x20, 0x20));
				if (frame != null) {
					frame.setTitle(title + " - could not start");
				}
			}
		}
	}

	static Image loadIcon(String path) {
		if (path == null || path.isEmpty()) {
			return null;
		}
		try {
			File f = new File(path);
			// ImageIO cannot read .icns; the app bundle carries icon.png beside it.
			if (path.endsWith(".icns")) {
				File png = new File(f.getParentFile(), "icon.png");
				if (!png.isFile()) {
					return null;
				}
				f = png;
			}
			return f.isFile() ? ImageIO.read(f) : null;
		} catch (IOException | RuntimeException e) {
			return null;
		}
	}

	/** Resolve the original process once. A reused PID cannot revive this watch. */
	static BooleanSupplier watch(long pid, LongFunction<Optional<ProcessHandle>> lookup) {
		if (pid <= 0) return () -> true;
		ProcessHandle owner = lookup.apply(pid).orElse(null);
		if (owner == null) return () -> false;
		var start = owner.info().startInstant();
		return () -> owner.isAlive() && (start.isEmpty() || start.equals(owner.info().startInstant()));
	}

	static void bindLog(JButton button, String logArg, Consumer<String> opener) {
		button.addActionListener(e -> opener.accept(logArg));
	}

	static void openLog(String log) {
		if (log == null || log.isEmpty()) {
			return;
		}
		try {
			new ProcessBuilder("open", log).start(); // macOS; the only platform this window is for
		} catch (IOException | RuntimeException e) {
			try {
				java.awt.Desktop.getDesktop().open(new File(log));
			} catch (IOException | RuntimeException ignored) {
				// nothing else to try
			}
		}
	}

	static void layoutAll(Component c) {
		c.doLayout();
		if (c instanceof Container) {
			for (Component child : ((Container) c).getComponents()) {
				layoutAll(child);
			}
		}
	}

	// ------------------------------------------------------------------ modes

	static void showWindow(String[] a) throws Exception {
		Path statusFile = Paths.get(a[0]);
		Image iconImage = loadIcon(a.length > 1 ? a[1] : "");
		String title = a.length > 2 && !a[2].isEmpty() ? a[2] : "RuneLite Dev";
		String logArg = a.length > 3 ? a[3] : "";
		long failCloseMs = 20_000L;
		if (a.length > 4) {
			try {
				double secs = Double.parseDouble(a[4]);
				if (secs > 0) {
					failCloseMs = (long) (secs * 1000);
				}
			} catch (NumberFormatException ignored) {
				// the default
			}
		}
		long loaderPid = -1;
		if (a.length > 5) {
			try {
				loaderPid = Long.parseLong(a[5].trim());
			} catch (NumberFormatException ignored) {
				// no pid to watch: the status file alone decides
			}
		}
		final BooleanSupplier loaderAlive = watch(loaderPid, ProcessHandle::of);
		final String panel = System.getenv().getOrDefault("DEV_LOADER_PANEL_ID", "");
		if (!read(statusFile).belongsTo(panel)) return;
		final long failMs = failCloseMs;

		try {
			UIManager.setLookAndFeel(UIManager.getSystemLookAndFeelClassName());
		} catch (Exception ignored) {
			// the default look is fine
		}

		SwingUtilities.invokeAndWait(() -> {
			final Content content = new Content(iconImage);
			final JFrame frame = new JFrame(title);
			frame.setDefaultCloseOperation(JFrame.EXIT_ON_CLOSE);
			frame.setContentPane(content);
			frame.setResizable(false);
			frame.setAlwaysOnTop(true);
			frame.pack();
			frame.setLocationRelativeTo(null);
			if (iconImage != null) {
				frame.setIconImage(iconImage);
			}
			bindLog(content.showLog, logArg, ProgressWindow::openLog);
			final Lifecycle life = new Lifecycle(failMs, System.currentTimeMillis());
			Timer timer = new Timer(250, e -> {
				Status s = read(statusFile);
				if (!s.belongsTo(panel)) {
					((Timer) e.getSource()).stop();
					frame.dispose();
					return;
				}
				if (!"unavailable".equals(s.state)) content.apply(s, title, frame);
				String why = life.tick(s, loaderAlive.getAsBoolean(), System.currentTimeMillis());
				if (why != null) {
					System.out.println("ProgressWindow: closing: " + why);
					System.exit(0);
				}
			});
			frame.setVisible(true);
			frame.toFront();
			System.out.println("ProgressWindow: showing=" + frame.isShowing() + " title=" + title);
			timer.start();
		});
		// The Swing event thread keeps the JVM up; main just ends.
	}

	static void render(String[] a) throws Exception {
		// --render <png> <state> <percent> <text> [icon]
		Status s = new Status();
		s.state = a[2];
		s.percent = Integer.parseInt(a[3]);
		s.text = a[4];
		Image icon = loadIcon(a.length > 5 ? a[5] : "");
		BufferedImage[] out = new BufferedImage[1];
		SwingUtilities.invokeAndWait(() -> {
			Content c = new Content(icon);
			c.apply(s, "RuneLite Dev", null);
			Dimension d = c.getPreferredSize();
			c.setSize(d);
			layoutAll(c);
			BufferedImage img = new BufferedImage(d.width, d.height, BufferedImage.TYPE_INT_RGB);
			Graphics2D g = img.createGraphics();
			g.setColor(Color.WHITE);
			g.fillRect(0, 0, d.width, d.height);
			c.printAll(g);
			g.dispose();
			out[0] = img;
		});
		try {
			ImageIO.write(out[0], "png", new File(a[1]));
		} catch (IOException e) {
			throw new RuntimeException(e);
		}
		Set<Integer> colors = new HashSet<>();
		for (int y = 0; y < out[0].getHeight(); y++) {
			for (int x = 0; x < out[0].getWidth(); x++) {
				colors.add(out[0].getRGB(x, y));
			}
		}
		System.out.println("rendered " + a[1] + " " + out[0].getWidth() + "x" + out[0].getHeight() + " colors=" + colors.size());
	}

	static int failures = 0;

	static void expect(String what, Object want, Object got) {
		boolean ok = want == null ? got == null : want.equals(got);
		System.out.println((ok ? "PASS: " : "FAIL: ") + what + (ok ? "" : " (wanted " + want + ", got " + got + ")"));
		if (!ok) {
			failures++;
		}
	}

	static Status st(String state, String text) {
		Status s = new Status();
		s.state = state;
		s.text = text;
		return s;
	}

	static void selftest() throws Exception {
		Status retry = parse(List.of("state=building", "launch=next", "log=second.log"));
		expect("retry belongs to a different launch", false, retry.belongsTo("first"));
		Status replacement = parse(List.of("state=failed", "launch=next-failure", "log=second.log"));
		expect("original retires before failure", false, replacement.belongsTo("next"));
		expect("replacement owns failure", true, replacement.belongsTo("next-failure"));
		expect("original not retired by transient read", true, new Status().belongsTo("first"));
		int[] lookups = {0};
		BooleanSupplier gone = watch(1234, pid -> ++lookups[0] == 1
			? Optional.empty() : Optional.of(ProcessHandle.current()));
		expect("original process gone", false, gone.getAsBoolean());
		expect("no new owner after PID reuse", false, gone.getAsBoolean());
		expect("the loader is resolved once", 1, lookups[0]);
		expect("live watcher", true, watch(ProcessHandle.current().pid(), ProcessHandle::of).getAsBoolean());

		long t0 = 1_000_000L;
		Lifecycle life = new Lifecycle(20_000L, t0);
		expect("building and the loader alive: stays up", null, life.tick(st("building", "Building X (1 of 2)"), true, t0 + 1000));
		expect("done closes it", "the loader started the client", life.tick(st("done", "Starting RuneLite"), true, t0 + 2000));

		Status handoff = st("handoff", "Starting RuneLite");
		life = new Lifecycle(20_000L, t0);
		expect("exec handoff allows a failure", null, life.tick(handoff, true, t0));
		expect("exec handoff closes", "the launcher handed off to java", life.tick(handoff, true, t0 + 1000));
		life = new Lifecycle(20_000L, t0);
		life.tick(handoff, true, t0);
		expect("failed exec keeps the log button", null, life.tick(st("failed", "exec failed"), false, t0 + 1000));

		life = new Lifecycle(20_000L, t0);
		expect("failed: stays up at once", null, life.tick(st("failed", "Building X failed"), true, t0));
		expect("failed: loader already gone, still up", null, life.tick(st("failed", "Building X failed"), false, t0 + 10_000));
		expect("failed: closes after the fail-close seconds", "the failure was shown long enough",
			life.tick(st("failed", "Building X failed"), false, t0 + 20_000));

		life = new Lifecycle(20_000L, t0);
		expect("loader gone, 1st poll: stays up", null, life.tick(st("building", "x"), false, t0));
		expect("loader gone, 2nd poll: stays up", null, life.tick(st("building", "x"), false, t0 + 250));
		expect("loader gone, 3rd poll: closes", "the loader is gone", life.tick(st("building", "x"), false, t0 + 500));

		life = new Lifecycle(20_000L, t0);
		life.tick(st("building", "x"), false, t0);
		life.tick(st("building", "x"), true, t0 + 250);
		life.tick(st("building", "x"), false, t0 + 500);
		expect("a live poll resets the dead count", null, life.tick(st("building", "x"), false, t0 + 750));

		life = new Lifecycle(20_000L, t0);
		expect("Starting: stays up at first", null, life.tick(st("building", "Starting RuneLite"), true, t0));
		expect("Starting for over 60s: closes", "the client took over 60s to start",
			life.tick(st("building", "Starting RuneLite"), true, t0 + 60_001));

		// Native launcher hand-over: the loader has exited, the watched process is the app's
		// launcher, which becomes the client. The window stays until the launcher says done.
		life = new Lifecycle(20_000L, t0);
		expect("hand-over: launcher alive on Starting: stays up", null, life.tick(st("building", "Starting RuneLite"), true, t0 + 10_000));
		expect("hand-over: the launcher's done closes it", "the loader started the client",
			life.tick(st("done", "RuneLite is up"), true, t0 + 12_000));
		life = new Lifecycle(20_000L, t0);
		life.tick(st("building", "Starting RuneLite"), false, t0);
		life.tick(st("building", "Starting RuneLite"), false, t0 + 250);
		expect("hand-over: the JVM failed and the launcher is gone: closes", "the loader is gone",
			life.tick(st("building", "Starting RuneLite"), false, t0 + 500));
		life = new Lifecycle(20_000L, t0);
		expect("hand-over: the launcher's failed shows the failure", null,
			life.tick(st("failed", "RuneLite exited before its window appeared."), false, t0 + 1000));

		life = new Lifecycle(20_000L, t0);
		expect("open for 30 minutes: closes", "open for 30 minutes", life.tick(st("building", "Building X"), true, t0 + 30 * 60_000L + 1));

		Status p = parse(List.of("state=building", "percent=64", "text=Building Quest Route (9 of 11)", "log=/x/app.log", "junk", "=nokey"));
		expect("parse: state", "building", p.state);
		expect("parse: percent", 64, p.percent);
		expect("parse: text", "Building Quest Route (9 of 11)", p.text);
		SwingUtilities.invokeAndWait(() -> {
			Content panel = new Content(null);
			StringBuilder opened = new StringBuilder();
			bindLog(panel.showLog, "/trusted/app.log", opened::append);
			panel.apply(parse(List.of("state=failed", "log=/other/target")), "Test", null);
			panel.showLog.doClick(0);
			expect("status cannot redirect Show log", "/trusted/app.log", opened.toString());
		});
		expect("parse: percent is clamped", 100, parse(List.of("percent=250")).percent);
		expect("parse: a bad percent keeps the default", 0, parse(List.of("percent=abc")).percent);
		Status missing = read(Paths.get("/nonexistent/status"));
		expect("empty status", "unavailable", parse(List.of()).state);
		expect("bad state", "unavailable", parse(List.of("state=other")).state);
		expect("cancellation recognized", "cancelled", parse(List.of("state=cancelled")).state);
		expect("a missing status is not a new build", "unavailable", missing.state);
		life = new Lifecycle(20_000L, t0);
		expect("transient read error tolerated", null, life.tick(missing, true, t0));
		expect("valid poll recovers", null, life.tick(st("building", "Build"), true, t0 + 250));
		expect("next outage starts a new grace period", null, life.tick(missing, true, t0 + 6000));
		expect("unreadable status closes promptly", "progress status unavailable", life.tick(missing, true, t0 + 12_000));
		expect("clean cancellation dismisses", "launch cancelled", life.tick(st("cancelled", "Cancelled"), false, t0));
	}

	public static void main(String[] a) throws Exception {
		if (a.length >= 1 && a[0].equals("--selftest")) {
			selftest();
			System.exit(failures == 0 ? 0 : 1);
		}
		if (a.length >= 5 && a[0].equals("--render")) {
			render(a);
			System.exit(0);
		}
		if (a.length < 1) {
			System.err.println("usage: ProgressWindow <status file> <icon png> <title> <log> <fail-close seconds> <loader pid>");
			System.exit(2);
		}
		showWindow(a);
	}
}
