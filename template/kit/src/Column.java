package __PACKAGE__.kit;

import java.awt.Component;
import java.awt.Dimension;
import javax.swing.Box;
import javax.swing.BoxLayout;
import javax.swing.JComponent;
import javax.swing.JPanel;

/**
 * A vertical stack for sidebar panels. Forces left alignment on every child:
 * Swing's mixed 0.0 (JLabel) and 0.5 (JPanel) default alignments otherwise
 * shift rows past the right edge of a BoxLayout.
 *
 * <p>VENDORED FILE. Do not edit; see KitStyle.
 */
public class Column extends JPanel
{
	private static final int CARD_GAP = 6;

	public Column()
	{
		setLayout(new BoxLayout(this, BoxLayout.Y_AXIS));
		setOpaque(false);
	}

	@Override
	protected void addImpl(Component comp, Object constraints, int index)
	{
		if (comp instanceof JComponent)
		{
			((JComponent) comp).setAlignmentX(Component.LEFT_ALIGNMENT);
		}
		super.addImpl(comp, constraints, index);
	}

	/** Adds a card followed by the standard 6px gap. */
	public Column addCard(JComponent card)
	{
		add(card);
		add(Box.createRigidArea(new Dimension(0, CARD_GAP)));
		return this;
	}
}
