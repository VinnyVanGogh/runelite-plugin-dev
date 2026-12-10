package com.vinnyvangogh.devkit;

import java.util.Arrays;
import java.util.List;
import net.runelite.api.Item;
import net.runelite.api.ItemContainer;
import net.runelite.api.Node;

/** Immutable ItemContainer backed by a fixed array of Items for synthetic container events. */
public final class SyntheticItemContainer implements ItemContainer
{
	private final int containerId;
	private final Item[] slots;

	public SyntheticItemContainer(int containerId, List<Item> items)
	{
		this.containerId = containerId;
		this.slots = items.toArray(new Item[0]);
	}

	@Override
	public int getId()
	{
		return containerId;
	}

	@Override
	public Item[] getItems()
	{
		return Arrays.copyOf(slots, slots.length);
	}

	@Override
	public Item getItem(int slot)
	{
		if (slot < 0 || slot >= slots.length)
		{
			return null;
		}
		return slots[slot];
	}

	@Override
	public boolean contains(int itemId)
	{
		return find(itemId) >= 0;
	}

	@Override
	public int count(int itemId)
	{
		int total = 0;
		for (Item item : slots)
		{
			if (item.getId() == itemId)
			{
				total += item.getQuantity();
			}
		}
		return total;
	}

	@Override
	public int size()
	{
		return slots.length;
	}

	@Override
	public int count()
	{
		int present = 0;
		for (Item item : slots)
		{
			if (item.getId() >= 0)
			{
				present++;
			}
		}
		return present;
	}

	@Override
	public Node getNext()
	{
		return null;
	}

	@Override
	public Node getPrevious()
	{
		return null;
	}

	@Override
	public long getHash()
	{
		return containerId;
	}

	@Override
	public int find(int itemId)
	{
		for (int i = 0; i < slots.length; i++)
		{
			if (slots[i].getId() == itemId)
			{
				return i;
			}
		}
		return -1;
	}
}
