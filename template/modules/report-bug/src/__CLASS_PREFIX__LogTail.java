package __PACKAGE__;

import ch.qos.logback.classic.Level;
import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.AppenderBase;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Deque;
import java.util.List;
import org.slf4j.LoggerFactory;

/**
 * Keeps the last few WARN/ERROR lines this plugin logged, in memory only, so a
 * bug report can include them. Attached to this plugin's own package logger,
 * so other plugins' lines never appear. Nothing is written to disk.
 */
final class __CLASS_PREFIX__LogTail extends AppenderBase<ILoggingEvent>
{
	static final int MAX_LINES = 20;

	private final Deque<String> lines = new ArrayDeque<>();

	/** Starts collecting. Pair with {@link #detach()} in shutDown(). */
	static __CLASS_PREFIX__LogTail attach()
	{
		__CLASS_PREFIX__LogTail tail = new __CLASS_PREFIX__LogTail();
		Logger logger = (Logger) LoggerFactory.getLogger("__PACKAGE__");
		tail.setContext(logger.getLoggerContext());
		tail.start();
		logger.addAppender(tail);
		return tail;
	}

	void detach()
	{
		Logger logger = (Logger) LoggerFactory.getLogger("__PACKAGE__");
		logger.detachAppender(this);
		stop();
	}

	@Override
	protected void append(ILoggingEvent event)
	{
		if (!event.getLevel().isGreaterOrEqual(Level.WARN))
		{
			return;
		}
		String line = event.getLevel() + " " + shortName(event.getLoggerName()) + ": " + event.getFormattedMessage();
		if (event.getThrowableProxy() != null)
		{
			line += " [" + event.getThrowableProxy().getClassName() + "]";
		}
		synchronized (lines)
		{
			if (lines.size() == MAX_LINES)
			{
				lines.removeFirst();
			}
			lines.addLast(line);
		}
	}

	List<String> recent()
	{
		synchronized (lines)
		{
			return new ArrayList<>(lines);
		}
	}

	private static String shortName(String logger)
	{
		return logger.substring(logger.lastIndexOf('.') + 1);
	}
}
