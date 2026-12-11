package __PACKAGE__;

import java.awt.Container;
import java.awt.Dimension;
import javax.swing.Icon;
import javax.swing.JLabel;

/**
 * A label that wraps to the width it is given, so the full text can always be read. It never clips and never ends
 * in "...". If a caller really wants a short form on screen, {@link #shortForm} keeps the full text in the tooltip.
 *
 * <p>Plain text only: it is escaped, so a "&lt;" in a name is shown, not parsed. Newlines become line breaks.
 * {@code UiRulesTest} fails the build for a plugin label that cuts its text off.
 */
public class __CLASS_PREFIX__ReadableLabel extends JLabel
{
	/** Used until the label has a width (a parent with none yet). RuneLite's sidebar minus padding. */
	static final int DEFAULT_WIDTH = 200;

	private String full;
	private int bodyWidth = -1;
	private boolean rendering;

	public __CLASS_PREFIX__ReadableLabel(String text)
	{
		this.full = text == null ? "" : text;
		render(DEFAULT_WIDTH);
	}

	/**
	 * Show {@code shown} but keep {@code full} readable on hover. Use only when a design really needs the short
	 * form; the tooltip is not optional here.
	 */
	public static JLabel shortForm(String shown, String full)
	{
		if (full == null || full.trim().isEmpty())
		{
			throw new IllegalArgumentException("shortForm needs the full text for the tooltip");
		}
		JLabel label = new JLabel(shown);
		label.setToolTipText(full);
		return label;
	}

	/** The text as given, whatever the label shows. */
	public String fullText()
	{
		return full;
	}

	@Override
	public void setText(String text)
	{
		// JLabel's constructor calls this before our fields exist; render() sets the html itself.
		if (rendering || full == null)
		{
			super.setText(text);
			return;
		}
		full = text == null ? "" : text;
		render(bodyWidth > 0 ? bodyWidth : DEFAULT_WIDTH);
	}

	@Override
	public void setBounds(int x, int y, int width, int height)
	{
		super.setBounds(x, y, width, height);
		int inner = width - insetsWidth();
		if (inner > 0 && inner != bodyWidth)
		{
			render(inner);
			revalidate();
		}
	}

	@Override
	public Dimension getPreferredSize()
	{
		int width = getWidth() > 0 ? getWidth() - insetsWidth() : parentWidth();
		if (width > 0 && width != bodyWidth)
		{
			render(width);
		}
		return super.getPreferredSize();
	}

	@Override
	public Dimension getMinimumSize()
	{
		return getPreferredSize();
	}

	private int parentWidth()
	{
		Container p = getParent();
		if (p == null || p.getWidth() <= 0)
		{
			return DEFAULT_WIDTH;
		}
		return p.getWidth() - p.getInsets().left - p.getInsets().right - insetsWidth();
	}

	private int insetsWidth()
	{
		Icon icon = getIcon();
		int iconWidth = icon == null ? 0 : icon.getIconWidth() + getIconTextGap();
		return getInsets().left + getInsets().right + iconWidth;
	}

	private void render(int width)
	{
		bodyWidth = width;
		String html = "<html><body style='width:" + width + "px'>" + escape(full) + "</body></html>";
		rendering = true;
		try
		{
			super.setText(html);
		}
		finally
		{
			rendering = false;
		}
	}

	private static String escape(String s)
	{
		return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\n", "<br>");
	}
}
