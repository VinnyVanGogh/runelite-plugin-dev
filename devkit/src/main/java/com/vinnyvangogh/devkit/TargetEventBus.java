package com.vinnyvangogh.devkit;

import net.runelite.client.eventbus.EventBus;

/**
 * Private EventBus that delivers synthetic scenario events to a single target plugin instance.
 * Uses RuneLite's public EventBus.register/unregister API with zero reflection, so bystander
 * plugins subscribed to the client's shared EventBus never receive targeted scenario events.
 */
public final class TargetEventBus
{
	private final EventBus privateBus = new EventBus();
	private Object registeredTarget;

	public synchronized void postTo(Object targetPlugin, String targetLabel, Object event)
	{
		if (targetPlugin == null)
		{
			throw new DevKitException("target plugin '" + targetLabel
				+ "' is not running; enable it or switch target to 'All plugins'");
		}
		if (targetPlugin != registeredTarget)
		{
			clear();
			privateBus.register(targetPlugin);
			registeredTarget = targetPlugin;
		}
		privateBus.post(event);
	}

	public synchronized Object currentTarget()
	{
		return registeredTarget;
	}

	public synchronized void clear()
	{
		if (registeredTarget != null)
		{
			privateBus.unregister(registeredTarget);
			registeredTarget = null;
		}
	}
}
