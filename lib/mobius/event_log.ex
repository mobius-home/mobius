defmodule Mobius.EventLog do
  @moduledoc """
  API for working with the event log
  """

  alias Mobius.{Event, EventsServer, JSONExport}

  @typedoc """
  Options to query the event log

  * `:from` - the unix timestamp (in seconds) to start listing events from
  * `:to` - the unix timestamp (in seconds) to list events until
  * `:instance` - the Mobius instance to query (defaults to `:mobius`)
  * `:group` - only list events that belong to this event group
  """
  @type opt() ::
          {:from, integer()}
          | {:to, integer()}
          | {:instance, Mobius.instance()}
          | {:group, atom()}

  @doc """
  List the events in the event log
  """
  @spec list([opt()]) :: [Event.t()]
  def list(opts \\ []) do
    instance = opts[:instance] || :mobius
    EventsServer.list(instance, opts)
  end

  @doc """
  Return the event log as a JSON document

  This is the way to get the event log off the device, for example to send
  it to a server. It takes the same options as `list/1`.

  The document is an object with a format `"version"`, currently `1`, and
  the list of `"events"`, oldest first:

  ```json
  {
    "version": 1,
    "events": [
      {
        "name": "network.connected",
        "group": "default",
        "timestamp": 1764576000,
        "session": "2a9b1f6e-7d0c-4c4e-9d5a-0f1e2d3c4b5a",
        "measurements": {"duration": 120},
        "tags": {"interface": "wlan0"}
      }
    ]
  }
  ```

  Atoms are written as strings. Measurement and tag values that JSON cannot
  represent, such as tuples or pids, are written as their `inspect/1` text.
  """
  @spec to_json([opt()]) :: binary()
  def to_json(opts \\ []) do
    opts
    |> list()
    |> JSONExport.events()
    |> IO.iodata_to_binary()
  end

  @doc """
  Save the current state of the event log to disk

  The configured compression level for the instance is applied by the events
  server when it writes the file.
  """
  @spec save([opt()]) :: :ok | {:error, reason :: term()}
  def save(opts \\ []) do
    instance = opts[:instance] || :mobius

    EventsServer.save(instance)
  end

  @doc """
  Clear the event log

  Empties the in-memory event log and removes the persisted event log file
  for the instance.
  """
  @spec clear([opt()]) :: :ok
  def clear(opts \\ []) do
    instance = opts[:instance] || :mobius
    EventsServer.clear(instance)
  end
end
