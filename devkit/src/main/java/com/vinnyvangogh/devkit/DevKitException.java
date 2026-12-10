package com.vinnyvangogh.devkit;

/** Unchecked error raised when a scenario payload or target plugin cannot be used. */
public final class DevKitException extends RuntimeException
{
	public DevKitException(String message)
	{
		super(message);
	}

	public DevKitException(String message, Throwable cause)
	{
		super(message, cause);
	}
}
