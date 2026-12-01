defmodule Mobius.EventLog.Persistence do
  @moduledoc false

  # The on-disk format of the event log file. This is not an export format:
  # it is only ever read back by the Mobius instance that wrote it. To get
  # the event log off the device use `Mobius.EventLog.to_json/1`.

  alias Mobius.Event

  require Logger

  @format_version 1
  @default_compression_level 9

  @doc """
  Encode a list of events for the event log file

  Options:

  * `:compression_level` - the zlib level (`0..9`) used to compress the
    payload, defaults to `9`. `0` disables compression.
  """
  @spec encode([Event.t()], compression_level: 0..9) :: binary()
  def encode(events, opts \\ []) do
    compression_level = opts[:compression_level] || @default_compression_level
    bin = :erlang.term_to_binary(events, [{:compressed, compression_level}])

    <<@format_version, bin::binary>>
  end

  @doc """
  Decode the contents of an event log file
  """
  @spec decode(binary()) :: {:ok, [Event.t()]} | {:error, atom()}
  def decode(<<@format_version, event_log_bin::binary>>) do
    case :erlang.binary_to_term(event_log_bin) do
      events when is_list(events) ->
        {:ok, drop_invalid_events(events)}

      _other ->
        {:error, :corrupt_event_log}
    end
  rescue
    ArgumentError -> {:error, :corrupt_event_log}
  end

  def decode(_binary) do
    {:error, :invalid_binary_format}
  end

  # Entries recorded under a different `Event` struct shape (or damaged on
  # disk) decode to terms that no longer match the current struct, so drop
  # them rather than letting them crash callers downstream.
  defp drop_invalid_events(events) do
    {valid, invalid} = Enum.split_with(events, &valid_event?/1)

    if invalid != [] do
      Logger.warning("[Mobius] Dropping #{length(invalid)} invalid persisted event log entries")
    end

    valid
  end

  defp valid_event?(%Event{} = event), do: Map.keys(event) == Map.keys(%Event{})
  defp valid_event?(_other), do: false
end
