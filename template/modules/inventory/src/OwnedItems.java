package __PACKAGE__;

import java.util.Collections;
import java.util.EnumMap;
import java.util.HashMap;
import java.util.Map;
import net.runelite.api.Item;
import net.runelite.api.ItemContainer;
import net.runelite.api.gameval.InventoryID;

/**
 * What the account is carrying, wearing, and holding in the bank.
 *
 * <p><b>The bank is only readable once it has been opened.</b> The client does
 * not hold its contents until then. So contents are remembered from the last
 * time a container was seen rather than re-read on demand, and a bank that has
 * never been opened this session is reported as <em>unknown</em> rather than
 * as empty.
 *
 * <p>Those are different claims and the difference matters on screen: "you own
 * none of these" and "I cannot see your bank yet" lead a player to do opposite
 * things. {@link #bankSeen()} is how a caller tells them apart, and anything
 * rendering a count should check it.
 *
 * <p>Maintained from {@code ItemContainerChanged}, never by scanning. The
 * event fires when a container actually changes, which is exactly as often as
 * this needs to update and far less often than a tick.
 */
class OwnedItems
{
	/** The containers worth tracking, by the client's own id for each. */
	enum Container
	{
		BANK(InventoryID.BANK),
		INVENTORY(InventoryID.INV),
		EQUIPMENT(InventoryID.WORN);

		private final int containerId;

		Container(int containerId)
		{
			this.containerId = containerId;
		}

		int containerId()
		{
			return containerId;
		}

		static Container forId(int id)
		{
			for (Container c : values())
			{
				if (c.containerId == id)
				{
					return c;
				}
			}
			return null;
		}
	}

	/**
	 * Last seen contents per container, as item id to quantity.
	 *
	 * <p>Only containers actually seen appear. An absent one is unknown, and
	 * the silence is never treated as an empty container.
	 */
	private final Map<Container, Map<Integer, Integer>> seen = new EnumMap<>(Container.class);

	/**
	 * Records a container the client just reported.
	 *
	 * <p><b>Must run on the client thread.</b>
	 *
	 * @return whether this was a container worth tracking
	 */
	boolean record(ItemContainer container)
	{
		final Container which = Container.forId(container.getId());
		if (which == null)
		{
			return false;
		}

		final Map<Integer, Integer> counts = new HashMap<>();
		for (Item item : container.getItems())
		{
			if (item.getId() > 0 && item.getQuantity() > 0)
			{
				counts.merge(item.getId(), item.getQuantity(), Integer::sum);
			}
		}
		seen.put(which, counts);
		return true;
	}

	/** Forgets everything. Call on logout: the next login may be another account. */
	void clear()
	{
		seen.clear();
	}

	/** Whether any container has been seen yet this session. */
	boolean isEmpty()
	{
		return seen.isEmpty();
	}

	/**
	 * Whether the bank has been opened this session.
	 *
	 * <p>Check this before rendering a total as if it were complete. A zero
	 * that means "not looked yet" and a zero that means "none" look identical
	 * and mislead in opposite directions.
	 */
	boolean bankSeen()
	{
		return seen.containsKey(Container.BANK);
	}

	/** How many of {@code itemId} are in one container. Unknown counts as zero. */
	int countIn(Container container, int itemId)
	{
		return seen.getOrDefault(container, Collections.emptyMap()).getOrDefault(itemId, 0);
	}

	/** How many of {@code itemId} the account has across every seen container. */
	int count(int itemId)
	{
		int total = 0;
		for (Container container : Container.values())
		{
			total += countIn(container, itemId);
		}
		return total;
	}

	/** Whether the account has at least {@code quantity} of {@code itemId}. */
	boolean has(int itemId, int quantity)
	{
		return count(itemId) >= quantity;
	}
}
