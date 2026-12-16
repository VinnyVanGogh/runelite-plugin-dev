import java.nio.file.Path;
import java.util.concurrent.TimeUnit;
import javax.swing.SwingUtilities;

/** The real native publisher and panel reader with a paused, synthetic exec. */
public final class ExecHandoffTest {
	public static void main(String[] args) throws Exception {
		check(args, false);
		check(args, true);
	}

	private static void check(String[] args, boolean success) throws Exception {
		Process child = new ProcessBuilder(args[0], args[1], success ? "success" : "delay")
			.redirectError(ProcessBuilder.Redirect.INHERIT).start();
		Path status = Path.of(args[1], "progress");
		try (var resume = child.getOutputStream()) {
			assert child.getInputStream().read() == 'x' : "no exec attempt";
			ProgressWindow.Lifecycle reader = new ProgressWindow.Lifecycle(2000, 1000);
			for (long now = 1000; now <= 3500; now += 250) {
				ProgressWindow.Status pending = ProgressWindow.read(status);
				assert pending.belongsTo("fixture") && "handoff".equals(pending.state);
				assert reader.tick(pending, child.isAlive(), now) == null : "dismissed during exec";
			}
			resume.write('x');
			resume.flush();
			if (success) {
				assert child.getInputStream().read() == 'y';
				ProgressWindow.Status released = ProgressWindow.read(status);
				assert child.isAlive() && released.belongsTo("fixture") && "handoff".equals(released.state);
				assert reader.tick(released, true, 3750) == null;
				assert "the launcher handed off to java".equals(reader.tick(released, true, 4750));
				resume.write('y');
				resume.flush();
				assert child.waitFor(5, TimeUnit.SECONDS) && child.exitValue() == 0;
				return;
			}
			assert child.waitFor(5, TimeUnit.SECONDS) && child.exitValue() == 1;
			ProgressWindow.Status failure = ProgressWindow.read(status);
			assert failure.belongsTo("fixture") && "failed".equals(failure.state);
			assert reader.tick(failure, false, 3750) == null;
			assert reader.tick(failure, false, 5749) == null;
			assert reader.tick(failure, false, 5750) != null;
			SwingUtilities.invokeAndWait(() -> {
				var panel = new ProgressWindow.Content(null);
				var opened = new StringBuilder();
				ProgressWindow.bindLog(panel.showLog, "fixture.log", opened::append);
				panel.apply(failure, "Fixture", null);
				assert panel.showLog.isVisible();
				panel.showLog.doClick(0);
				assert "fixture.log".contentEquals(opened);
			});
		}
	}
}
