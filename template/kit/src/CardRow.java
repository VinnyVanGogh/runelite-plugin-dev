package __PACKAGE__.kit;

import java.awt.Graphics2D;
import java.util.List;

/**
 * One line of an overlay card, described rather than drawn. A plugin declares
 * rows from its tick snapshot; layout lives here so every plugin's rows have
 * the same rhythm (standard section 3).
 *
 * <p>VENDORED FILE. Do not edit; see KitStyle.
 */
public abstract class CardRow
{
	/** Height once drawn into the given width. */
	public abstract int height(Graphics2D g, int width);

	/** Draws the row with its top-left at (x, y). */
	public abstract void draw(Graphics2D g, int x, int y, int width);

	/** The narrowest width this row can be drawn at without losing meaning. */
	public int minimumWidth(Graphics2D g)
	{
		return 0;
	}

	/** Total height of rows including the gaps between them. */
	public static int stackHeight(Graphics2D g, List<CardRow> rows, int width)
	{
		int total = 0;
		for (CardRow row : rows)
		{
			total += row.height(g, width) + KitStyle.ROW_GAP;
		}
		return rows.isEmpty() ? 0 : total - KitStyle.ROW_GAP;
	}
}
